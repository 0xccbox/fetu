package com.fetu.app

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.os.Build
import android.os.SystemClock
import com.fetu.app.tunnel.PhysicalNetworkSupport
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.Socket
import java.security.cert.X509Certificate
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import javax.net.ssl.SSLContext
import javax.net.ssl.SSLSocket
import javax.net.ssl.TrustManager
import javax.net.ssl.X509TrustManager

/**
 * Зонды базовой физической сети в обход активного VPN TUN.
 *
 * Нужен [ProtocolHealthMonitor] для честной Canary TCP (без заворота сокета
 * обратно в туннель) и ранней детекции Captive Portal через ОС Android
 * (`NET_CAPABILITY_CAPTIVE_PORTAL`) прямо во время активного VPN.
 */
internal object PhysicalNetworkProbe {

    /**
     * DNS физической сети может молчать сколь угодно долго, а `cancel(true)`
     * зависший резолвер Android не прерывает. Поэтому каждая попытка идёт в
     * своём потоке с пределом времени и без очереди: зависший DNS не задерживает
     * остальные точки. IP-адреса сюда не попадают (см. [parseIpLiteral]).
     * Потоки демонские и переиспользуются; число одновременных попыток
     * ограничено вызывающим кодом (точки владельца подписки, канарейка узла).
     */
    private val dnsPool: ExecutorService = Executors.newCachedThreadPool { runnable ->
        Thread(runnable, "fetu-probe-dns").apply { isDaemon = true }
    }

    /**
     * Контекст для проверочного TLS-рукопожатия: сертификат узла не проверяется,
     * потому что зонд лишь отличает ответ TLS от сброса DPI и не передаёт данные.
     */
    private val probeTlsContext: SSLContext by lazy {
        SSLContext.getInstance("TLS").apply {
            init(
                null,
                arrayOf<TrustManager>(
                    object : X509TrustManager {
                        override fun checkClientTrusted(
                            chain: Array<out X509Certificate>?,
                            authType: String?,
                        ) = Unit

                        override fun checkServerTrusted(
                            chain: Array<out X509Certificate>?,
                            authType: String?,
                        ) = Unit

                        override fun getAcceptedIssuers(): Array<X509Certificate> = emptyArray()
                    },
                ),
                null,
            )
        }
    }

    /** Возвращает `true`, если активная не-VPN сеть требует авторизации на портале. */
    fun isCaptivePortal(context: Context): Boolean {
        val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            ?: return false
        return try {
            val network = findPhysicalNetwork(cm) ?: return false
            val caps = cm.getNetworkCapabilities(network) ?: return false
            caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_CAPTIVE_PORTAL)
        } catch (_: Exception) {
            false
        }
    }

    /**
     * Открывает TCP-соединение через физическую сеть в обход TUN.
     *
     * Имя хоста разрешается через DNS именно этой сети (`Network.getAllByName`):
     * при мёртвом туннеле обычный резолвер ушёл бы в TUN и молчал, хотя
     * интернет на физической сети есть. IP-адреса DNS не трогают и в пул
     * резолвера не попадают. На имя даётся не больше половины бюджета, остальное
     * — на перебор всех адресов хоста (IPv6 и IPv4): первый отказавший адрес не
     * должен давать ложный «не ответил».
     *
     * @return `true` — соединение установлено; `false` — ни один адрес не принял
     * соединение (точка не ответила); `null` — измерить не удалось: физической
     * сети нет, DNS не ответил или не разрешил имя, либо чтение сетей отказало.
     */
    fun probeTcp(
        context: Context,
        host: String,
        port: Int,
        timeoutMs: Int,
    ): Boolean? {
        val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            ?: return null
        val network = try {
            findPhysicalNetwork(cm)
        } catch (_: Exception) {
            null
        } ?: return null
        val boundedTimeout = timeoutMs.coerceIn(300, 10_000)
        val dnsBudget = (boundedTimeout / 2).coerceAtLeast(300)
        val startedAt = SystemClock.elapsedRealtime()
        val addresses = parseIpLiteral(host)
            ?: resolveBounded(network, host, dnsBudget)
            ?: return null
        return connectFirstAvailable(
            addresses = addresses,
            budgetMs = boundedTimeout,
            startedAtMs = startedAt,
        ) { address, remainingMs ->
            try {
                network.socketFactory.createSocket().use { socket ->
                    socket.soTimeout = remainingMs
                    socket.connect(InetSocketAddress(address, port), remainingMs)
                }
                true
            } catch (_: Exception) {
                false
            }
        }
    }

    /**
     * Выполняет TLS-рукопожатие через физическую сеть в обход TUN.
     *
     * TCP открывается сокетом выбранной физической сети, дальше поверх него
     * идёт TLS с SNI [sni] — так DPI-фильтрация по SNI отличается от
     * недоступности адреса. Возвращает `true`/`false` по итогу рукопожатия;
     * `null` — нет физической сети или DNS не успел разрешить имя.
     */
    fun probeTls(
        context: Context,
        host: String,
        port: Int,
        sni: String,
        timeoutMs: Int,
    ): Boolean? {
        val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            ?: return null
        val network = try {
            findPhysicalNetwork(cm)
        } catch (_: Exception) {
            null
        } ?: return null
        val boundedTimeout = timeoutMs.coerceIn(300, 10_000)
        val startedAt = SystemClock.elapsedRealtime()
        val dnsBudget = (boundedTimeout / 2).coerceAtLeast(300)
        val addresses = parseIpLiteral(host)
            ?: resolveBounded(network, host, dnsBudget)
            ?: return null
        return connectFirstAvailable(
            addresses = addresses,
            budgetMs = boundedTimeout,
            startedAtMs = startedAt,
        ) { address, remainingMs ->
            var raw: Socket? = null
            try {
                raw = network.socketFactory.createSocket()
                raw.soTimeout = remainingMs
                raw.connect(InetSocketAddress(address, port), remainingMs)
                val ssl = probeTlsContext.socketFactory.createSocket(
                    raw,
                    sni,
                    port,
                    true,
                ) as SSLSocket
                ssl.soTimeout = remainingMs
                ssl.startHandshake()
                ssl.close()
                true
            } catch (_: Exception) {
                try {
                    raw?.close()
                } catch (_: Exception) {
                }
                false
            }
        }
    }

    /**
     * Перебирает адреса хоста до первого успешного соединения в рамках бюджета.
     *
     * Бюджет общий на все адреса: иначе домен с десятком записей заставлял бы
     * ждать десятки секунд там, где у вызывающего кода предел на всю точку.
     */
    internal fun connectFirstAvailable(
        addresses: List<InetAddress>,
        budgetMs: Int,
        startedAtMs: Long,
        clock: () -> Long = SystemClock::elapsedRealtime,
        connect: (InetAddress, Int) -> Boolean,
    ): Boolean {
        for (address in addresses) {
            val remaining = budgetMs - (clock() - startedAtMs)
            if (remaining <= 0L) return false
            if (connect(address, remaining.coerceAtMost(Int.MAX_VALUE.toLong()).toInt())) return true
        }
        return false
    }

    /**
     * Разбирает IP-адрес из строки без обращения к DNS; `null` — это доменное имя.
     *
     * Точки «жив ли интернет» заданы IP-адресами и не должны зависеть от
     * резолвера: DNS может быть заблокирован или молчать, и тогда проверка
     * связи сама стала бы жертвой той же блокировки, которую выявляет.
     *
     * Адрес собирается в байты вручную и передаётся в `InetAddress.getByAddress` —
     * DNS при этом невозможен в принципе. `InetAddress.getByName` для строки с
     * двоеточием, которая не является корректным IPv6, ушёл бы в DNS (то есть
     * в мёртвый туннель) и завис без предела времени.
     */
    internal fun parseIpLiteral(host: String): List<InetAddress>? {
        val trimmed = host.trim().removeSurrounding("[", "]")
        if (trimmed.isEmpty()) return null
        val bytes = parseIpv4Bytes(trimmed) ?: parseIpv6Bytes(trimmed) ?: return null
        return try {
            listOf(InetAddress.getByAddress(bytes))
        } catch (_: Exception) {
            null
        }
    }

    /** Байты IPv4; `null` — строка не является корректной записью IPv4. */
    private fun parseIpv4Bytes(value: String): ByteArray? {
        val parts = value.split('.')
        if (parts.size != 4) return null
        val bytes = ByteArray(4)
        for (index in parts.indices) {
            val part = parts[index]
            if (part.isEmpty() || part.length > 3 || !part.all { it in '0'..'9' }) return null
            val octet = part.toIntOrNull() ?: return null
            if (octet !in 0..255) return null
            bytes[index] = octet.toByte()
        }
        return bytes
    }

    /**
     * Байты IPv6 (в т.ч. `::` и IPv4-суффикс); `null` — строка не является
     * корректной записью IPv6.
     *
     * IPv4-суффикс занимает две группы: `1:2:3:4:5:6:1.2.3.4` — восемь групп,
     * а `1:2:3:4:5:6:7::1.2.3.4` — девять и адресом не является.
     */
    private fun parseIpv6Bytes(value: String): ByteArray? {
        if (!value.contains(':')) return null
        val gap = value.indexOf("::")
        if (gap >= 0 && gap != value.lastIndexOf("::")) return null
        val head = if (gap >= 0) value.substring(0, gap) else ""
        val tail = if (gap >= 0) value.substring(gap + 2) else value
        val tailGroups = if (tail.isEmpty()) emptyList() else tail.split(':')
        val lastGroup = tailGroups.lastOrNull()
        val v4Suffix = if (lastGroup != null && lastGroup.contains('.')) {
            parseIpv4Bytes(lastGroup) ?: return null
        } else {
            null
        }
        val headBytes = hexGroupsToBytes(if (head.isEmpty()) emptyList() else head.split(':'))
            ?: return null
        val tailBytes = hexGroupsToBytes(if (v4Suffix != null) tailGroups.dropLast(1) else tailGroups)
            ?: return null
        val used = headBytes.size + tailBytes.size + (v4Suffix?.size ?: 0)
        // `::` заменяет хотя бы одну группу (два байта); без `::` байт ровно 16.
        if (if (gap >= 0) used > 14 else used != 16) return null
        val bytes = ByteArray(16)
        headBytes.copyInto(bytes)
        val tailOffset = 16 - tailBytes.size - (v4Suffix?.size ?: 0)
        tailBytes.copyInto(bytes, destinationOffset = tailOffset)
        v4Suffix?.copyInto(bytes, destinationOffset = 16 - v4Suffix.size)
        return bytes
    }

    /** Байты шестнадцатеричных групп IPv6; `null` — группа пустая или не hex. */
    private fun hexGroupsToBytes(groups: List<String>): ByteArray? {
        val bytes = ByteArray(groups.size * 2)
        for (index in groups.indices) {
            val group = groups[index]
            val isHex = group.all { it in '0'..'9' || it.lowercaseChar() in 'a'..'f' }
            if (group.isEmpty() || group.length > 4 || !isHex) return null
            val word = group.toInt(16)
            bytes[index * 2] = (word shr 8).toByte()
            bytes[index * 2 + 1] = word.toByte()
        }
        return bytes
    }

    /**
     * Адреса хоста через DNS этой сети; `null` — измерить не удалось: DNS не
     * успел ответить или не разрешил имя.
     *
     * «Не успел» — это «не знаю», а не «точка не ответила»: до TCP-соединения
     * дело не дошло, и считать это отсутствием интернета нельзя.
     */
    private fun resolveBounded(
        network: Network,
        host: String,
        timeoutMs: Int,
    ): List<InetAddress>? {
        val task = dnsPool.submit<Array<InetAddress>> { network.getAllByName(host) }
        return try {
            task.get(timeoutMs.toLong(), TimeUnit.MILLISECONDS).toList()
        } catch (interrupted: InterruptedException) {
            task.cancel(true)
            Thread.currentThread().interrupt()
            null
        } catch (_: Exception) {
            task.cancel(true)
            null
        }
    }

    /**
     * Состояние интернета на физической сети по данным ОС, без отправки пакетов.
     *
     * @return `true` — ОС подтвердила интернет на не-VPN сети, `false` — такой
     * сети нет вовсе, `null` — сеть есть, но выход не подтверждён, либо
     * прочитать не удалось (старое API, нет `ConnectivityManager`, отказ в
     * перечислении сетей).
     */
    @Suppress("DEPRECATION")
    fun systemInternetState(context: Context): Boolean? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return null
        val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            ?: return null
        return try {
            var physical = false
            var validated = false
            for (network in cm.allNetworks) {
                val caps = cm.getNetworkCapabilities(network) ?: continue
                val hasInternet = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
                val notVpn = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN)
                if (!PhysicalNetworkSupport.hasPhysicalInternetCapabilities(
                        hasInternet = hasInternet,
                        notVpn = notVpn,
                    )
                ) {
                    continue
                }
                physical = true
                if (caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)) {
                    validated = true
                    break
                }
            }
            PhysicalNetworkSupport.resolveSystemInternetState(
                anyPhysicalNetwork = physical,
                anyValidatedNetwork = validated,
            )
        } catch (_: Exception) {
            null
        }
    }

    @Suppress("DEPRECATION")
    private fun findPhysicalNetwork(cm: ConnectivityManager): Network? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return null
        val candidates = cm.allNetworks.mapNotNull { network ->
            val caps = cm.getNetworkCapabilities(network) ?: return@mapNotNull null
            val hasInternet = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
            val notVpn = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN)
            if (!PhysicalNetworkSupport.hasPhysicalInternetCapabilities(hasInternet = hasInternet, notVpn = notVpn)) {
                return@mapNotNull null
            }
            val validated = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)
            network to validated
        }
        return candidates.firstOrNull { it.second }?.first ?: candidates.firstOrNull()?.first
    }
}
