package com.fetu.app

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.os.Build
import com.fetu.app.tunnel.PhysicalNetworkSupport
import java.net.InetSocketAddress

/**
 * Зонды базовой физической сети в обход активного VPN TUN.
 *
 * Нужен [ProtocolHealthMonitor] для честного Canary TCP (без заворота сокета
 * обратно в туннель) и ранней детекции Captive Portal через ОС Android
 * (`NET_CAPABILITY_CAPTIVE_PORTAL`) прямо во время активного VPN.
 */
internal object PhysicalNetworkProbe {

    /** Возвращает `true`, если активная не-VPN сеть требует авторизации на портале. */
    fun isCaptivePortal(context: Context): Boolean {
        val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            ?: return false
        val network = findPhysicalNetwork(cm) ?: return false
        val caps = cm.getNetworkCapabilities(network) ?: return false
        return caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_CAPTIVE_PORTAL)
    }

    /**
     * Открывает TCP-соединение через физическую сеть в обход TUN.
     *
     * @return `true`/`false` если физическая сеть доступна, либо `null`, если сети нет.
     */
    fun probeTcp(
        context: Context,
        host: String,
        port: Int,
        timeoutMs: Int,
    ): Boolean? {
        val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            ?: return null
        val network = findPhysicalNetwork(cm) ?: return null
        val boundedTimeout = timeoutMs.coerceIn(300, 10_000)
        return try {
            network.socketFactory.createSocket().use { socket ->
                socket.soTimeout = boundedTimeout
                socket.connect(InetSocketAddress(host, port), boundedTimeout)
                true
            }
        } catch (_: Exception) {
            false
        }
    }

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
