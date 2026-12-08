package com.fetu.app.tunnel

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import java.net.InetAddress
import java.net.UnknownHostException
import java.util.concurrent.ArrayBlockingQueue
import java.util.concurrent.FutureTask
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit

/** Разрешает имя первого звена до запуска shoes, чтобы туннельный DNS мог подключиться. */
class ShoesAddressResolver(private val resolveHost: (String) -> List<InetAddress>) {

    /**
     * Подставляет IP непосредственно набираемого узла в YAML, сгенерированный Fetu.
     * Имена следующих звеньев передаются предыдущему прокси. TLS-имена остаются прежними.
     * При недоступности первого адреса возвращает null до изменения TUN.
     */
    fun resolveConfigYaml(sourceYaml: String): String? {
        val match = FIRST_HOP_ADDRESS.find(sourceYaml) ?: return null
        val value = match.groups[VALUE_GROUP] ?: return null
        val (host, port) = splitHostPort(value.value) ?: return null
        if (isIpLiteral(host)) return sourceYaml
        val ip = resolveOne(host) ?: return null
        val literal = if (ip.contains(':')) "[$ip]" else ip
        return sourceYaml.replaceRange(value.range, "$literal:$port")
    }

    private fun resolveOne(host: String): String? = try {
        // Системный резолвер упорядочивает ответы для выбранной сети, в том числе IPv6/NAT64.
        resolveHost(host).firstNotNullOfOrNull { address ->
            address.hostAddress?.takeUnless { '%' in it }
        }
    } catch (_: Exception) {
        null
    }

    /** `"host:port"` / `"[v6]:port"` → пара (host, port) или null. */
    internal fun splitHostPort(value: String): Pair<String, Int>? {
        val bracketed = value.startsWith('[')
        val separator = if (bracketed) value.indexOf("]:") + 1 else value.lastIndexOf(':')
        if (separator <= 0) return null
        val host = if (bracketed) value.substring(1, separator - 1) else value.substring(0, separator)
        val port = value.substring(separator + 1).toIntOrNull() ?: return null
        if (host.isEmpty() || port !in 1..65535) return null
        return host to port
    }

    private fun isIpLiteral(host: String): Boolean = host.contains(':') || IPV4.matches(host)

    private companion object {
        // ShoesConfigGenerator emits one tunnel chain and puts address first in each hop.
        private val FIRST_HOP_ADDRESS = Regex(
            """(?m)^- client_group: tunnel[ \t]*\r?\n[ \t]+client_chains:[ \t]*\r?\n[ \t]+- chain:[ \t]*\r?\n[ \t]+- address:[ \t]*("?)([^"\s]+)\1[ \t]*\r?$""",
        )
        private val IPV4 = Regex("""^\d{1,3}(\.\d{1,3}){3}$""")
        private const val VALUE_GROUP = 2
    }
}

/** Разрешает только имя входного узла через DNS выбранной физической сети. */
object PhysicalNetworkDns {
    private const val LOOKUP_TIMEOUT_MS = 4_000L
    private const val IDLE_THREAD_TIMEOUT_SECONDS = 30L

    // getAllByName может ждать систему после отмены. Один поток и одна ячейка
    // не дают просроченным запросам накапливаться при повторных попытках.
    private val executor = ThreadPoolExecutor(
        0,
        1,
        IDLE_THREAD_TIMEOUT_SECONDS,
        TimeUnit.SECONDS,
        ArrayBlockingQueue(1),
    ) { runnable -> Thread(runnable, "FetuShoesBootstrapDns").apply { isDaemon = true } }

    /** Ждёт ответ выбранной сети в пределах общего таймаута запуска. */
    fun resolve(context: Context, host: String): List<InetAddress> = lookupWithinDeadline {
        val cm = context.getSystemService(ConnectivityManager::class.java)
            ?: throw UnknownHostException()
        val network = findPhysicalNetwork(cm) ?: throw UnknownHostException()
        if (Thread.currentThread().isInterrupted) throw InterruptedException()
        network.getAllByName(host).toList()
    }

    internal fun lookupWithinDeadline(
        timeoutMs: Long = LOOKUP_TIMEOUT_MS,
        lookup: () -> List<InetAddress>,
    ): List<InetAddress> {
        val task = FutureTask<List<InetAddress>> { lookup() }
        executor.execute(task)
        return try {
            task.get(timeoutMs, TimeUnit.MILLISECONDS)
        } catch (error: InterruptedException) {
            Thread.currentThread().interrupt()
            throw error
        } finally {
            if (task.cancel(true)) executor.remove(task)
        }
    }

    private fun findPhysicalNetwork(manager: ConnectivityManager): Network? {
        val active = manager.activeNetwork
        if (active != null && isPhysical(manager.getNetworkCapabilities(active))) return active
        @Suppress("DEPRECATION")
        val candidates = manager.allNetworks.mapNotNull { network ->
            val caps = manager.getNetworkCapabilities(network) ?: return@mapNotNull null
            if (isPhysical(caps)) network to caps else null
        }
        return candidates.firstOrNull { (_, caps) ->
            caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)
        }?.first ?: candidates.firstOrNull()?.first
    }

    private fun isPhysical(caps: NetworkCapabilities?): Boolean =
        caps != null && caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) &&
            caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN)
}
