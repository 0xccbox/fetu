package com.fetu.app.tunnel

import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.VpnService
import android.os.ParcelFileDescriptor
import android.os.SystemClock
import android.util.Log
import com.fetu.app.TunConfigurator
import com.shoesproxy.ShoesNative
import java.io.IOException
import java.net.InetSocketAddress

/** Адаптер JNI для shoes. Сервис управляет временем жизни TUN и вызывает адаптер последовательно. */
internal class ShoesTunnelEngine(
    private val vpnService: VpnService,
    private val addressResolver: ShoesAddressResolver = ShoesAddressResolver { host ->
        PhysicalNetworkDns.resolve(vpnService.applicationContext, host)
    },
) {
    private val socketProtect = SocketProtect(vpnService)
    private var started = false

    /**
     * Готовит конфиг до остановки текущего ядра. Исходный YAML остаётся в
     * хранилище без временных IP; фильтры приложений идут рядом с профилем —
     * TUN для них строит сервис (`VpnService.Builder`).
     */
    fun prepare(
        config: String,
        includePackages: List<String> = emptyList(),
        excludePackages: List<String> = emptyList(),
    ): Profile? {
        if (!DEVICE_FD_LINE.containsMatchIn(config)) {
            Log.w(TAG, "Missing TUN descriptor field")
            return null
        }
        val mtu = MTU_LINE.find(config)?.groupValues?.get(1)?.toIntOrNull()
            ?: TunConfigurator.DEFAULT_MTU
        val resolved = addressResolver.resolveConfigYaml(config)
        if (resolved == null) {
            Log.w(TAG, "Entry address preparation failed")
            return null
        }
        return Profile(resolved, mtu, includePackages, excludePackages)
    }

    /**
     * Проверяет конфиг в ядре до остановки работающей задачи: плохой YAML
     * отклоняется, и живой туннель остаётся нетронутым.
     */
    fun isConfigValid(configWithFd: String): Boolean =
        ShoesNative.validateConfigOrNull(configWithFd)

    /** Передаёт ядру заимствованный дескриптор. Rust дублирует его и закрывает свою копию. */
    fun start(profile: Profile, tun: ParcelFileDescriptor): Boolean {
        if (started || !ShoesNative.initialize()) return false
        started = ShoesNative.startOrNull(profile.withDeviceFd(tun.fd), socketProtect)
        if (!started) {
            Log.w(TAG, "Native start rejected")
        } else if (!awaitTunIngress()) {
            Log.w(TAG, "Local TUN did not become ready")
            stop()
        }
        return started
    }

    /**
     * JNI подтверждает создание задачи ещё до разбора YAML. TCP-рукопожатие
     * с локальным DNS-адресом подтверждает, что shoes уже читает TUN.
     * Сокет привязан к VPN Android. DNS-запросов и трафика наружу зонд не отправляет.
     */
    private fun awaitTunIngress(): Boolean {
        val manager = vpnService.getSystemService(ConnectivityManager::class.java) ?: return false
        val address = InetSocketAddress(TunConfigurator.FALLBACK_DNS_TUN, DNS_PORT)
        val deadline = SystemClock.elapsedRealtime() + TUN_READY_TIMEOUT_MS
        while (isRunning()) {
            val remaining = deadline - SystemClock.elapsedRealtime()
            if (remaining <= 0) return false
            @Suppress("DEPRECATION")
            val tunNetwork = manager.allNetworks.firstOrNull {
                manager.getNetworkCapabilities(it)?.hasTransport(NetworkCapabilities.TRANSPORT_VPN) == true &&
                    manager.getLinkProperties(it)?.dnsServers?.contains(address.address) == true
            }
            try {
                tunNetwork?.socketFactory?.createSocket()?.use { socket ->
                    socket.connect(address, minOf(remaining.toInt(), TUN_READY_POLL_MS))
                    return isRunning()
                }
            } catch (_: IOException) {
                // Android или Rust ещё публикует интерфейс. Повторяем до общего срока.
            } catch (_: SecurityException) {
                return false
            }
            SystemClock.sleep(minOf(remaining, TUN_READY_POLL_MS.toLong()))
        }
        return false
    }

    /** Останавливает только Rust-задачу. Маршрут Android действует, пока сервис держит TUN. */
    fun stop() {
        if (!started) return
        ShoesNative.stopOrNull()
        started = false
    }

    /** Проверяет нативную задачу. Доступность интернета проверяет HTTP-зонд в Dart. */
    fun isRunning(): Boolean = started && ShoesNative.isRunningOrNull()

    /** Конфиг с готовым адресом первого узла, пригодный для отката без повторного DNS. */
    class Profile(
        private val yaml: String,
        val mtu: Int,
        val includePackages: List<String> = emptyList(),
        val excludePackages: List<String> = emptyList(),
    ) {
        /** Заменяет только поле дескриптора. Такой же текст может встретиться в пароле или пути. */
        fun withDeviceFd(fd: Int): String = DEVICE_FD_LINE.replaceFirst(yaml, fd.toString())
    }

    /** Имя и сигнатуру метода использует Rust через JNI. R8 сохраняет метод. */
    private class SocketProtect(private val vpnService: VpnService) {
        fun protect(fd: Int): Boolean = vpnService.protect(fd)
    }

    companion object {
        private const val TAG = "ShoesTunnelEngine"
        private const val DNS_PORT = 53
        private const val TUN_READY_TIMEOUT_MS = 2_500L
        private const val TUN_READY_POLL_MS = 125
        private val DEVICE_FD_LINE = Regex("(?m)(?<=^- device_fd: )__FETU_DEVICE_FD__(?=\\r?$)")
        private val MTU_LINE = Regex("(?m)^  mtu: ([0-9]+)(?=\\r?$)")
    }
}
