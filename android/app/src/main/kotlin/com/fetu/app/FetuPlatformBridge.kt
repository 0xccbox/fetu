package com.fetu.app

import android.content.Context
import android.net.ConnectivityManager
import android.net.DnsResolver
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.net.VpnService
import android.os.Build
import android.os.CancellationSignal
import android.os.ParcelFileDescriptor
import android.system.OsConstants
import android.util.Log
import io.nekohasekai.libbox.BridgeOptions
import io.nekohasekai.libbox.BridgeSession
import io.nekohasekai.libbox.ConnectionOwner
import io.nekohasekai.libbox.ExchangeContext
import io.nekohasekai.libbox.InterfaceUpdateListener
import io.nekohasekai.libbox.Libbox
import io.nekohasekai.libbox.LocalDNSTransport
import io.nekohasekai.libbox.NeighborUpdateListener
import io.nekohasekai.libbox.NetworkInterface as LibboxNetworkInterface
import io.nekohasekai.libbox.NetworkInterfaceIterator
import io.nekohasekai.libbox.Notification
import io.nekohasekai.libbox.PlatformInterface
import io.nekohasekai.libbox.PlatformUser
import io.nekohasekai.libbox.ShellSession
import io.nekohasekai.libbox.StringIterator
import io.nekohasekai.libbox.TunOptions
import io.nekohasekai.libbox.WIFIState
import java.net.Inet4Address
import java.net.Inet6Address
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.NetworkInterface
import java.util.concurrent.CountDownLatch
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

/** Мост PlatformInterface для libbox (sing-box) на Android. */
class FetuPlatformBridge(
    private val vpnService: VpnService,
    private val onTunOpened: (ParcelFileDescriptor) -> Unit,
) : PlatformInterface {

    private val connectivityManager =
        vpnService.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
    private val dnsExecutor: ExecutorService = Executors.newCachedThreadPool()
    private val callbackLock = Any()

    @Volatile
    private var defaultNetworkCallback: ConnectivityManager.NetworkCallback? = null

    @Volatile
    private var underlyingNetwork: Network? = null

    @Volatile
    private var isShutdown = false

    override fun localDNSTransport(): LocalDNSTransport = AndroidLocalDnsTransport()

    override fun usePlatformAutoDetectInterfaceControl(): Boolean = true

    override fun autoDetectInterfaceControl(fd: Int) {
        try {
            if (!vpnService.protect(fd)) {
                Log.w(TAG, "Failed to protect outbound socket")
            }
        } catch (e: Exception) {
            Log.w(TAG, "Socket protect failed: ${e.javaClass.simpleName}")
        }
    }

    override fun openTun(options: TunOptions): Int {
        val snapshot = TunConfigurator.snapshot(options)
        val pfd = TunConfigurator.establishTun(
            vpnService = vpnService,
            snapshot = snapshot,
            logWarn = { message -> Log.w(TAG, message) },
            // Не передаём Throwable в Log.e: стектрейс печатает e.message с системными деталями.
            logError = { message, error -> Log.e(TAG, "$message: ${error.javaClass.simpleName}") },
        ) ?: throw IllegalStateException("VpnService.Builder.establish() returned null")
        onTunOpened(pfd)

        val currentNet = underlyingNetwork ?: findNonVpnNetwork()
        if (currentNet != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP_MR1) {
            try {
                vpnService.setUnderlyingNetworks(arrayOf(currentNet))
            } catch (_: Exception) {
            }
        }

        return pfd.fd
    }

    override fun findConnectionOwner(
        ipProtocol: Int,
        sourceAddress: String,
        sourcePort: Int,
        destinationAddress: String,
        destinationPort: Int,
    ): ConnectionOwner {
        val owner = ConnectionOwner()
        owner.userId = -1
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return owner
        return try {
            val uid = connectivityManager.getConnectionOwnerUid(
                ipProtocol,
                InetSocketAddress(sourceAddress, sourcePort),
                InetSocketAddress(destinationAddress, destinationPort),
            )
            owner.userId = uid
            if (uid >= 0) {
                val packages = vpnService.packageManager.getPackagesForUid(uid)
                owner.userName = packages?.firstOrNull() ?: ""
                owner.setAndroidPackageNames(
                    ListStringIterator(packages?.toList() ?: emptyList()),
                )
            }
            owner
        } catch (_: Exception) {
            owner.userId = -1
            owner
        }
    }

    override fun startDefaultInterfaceMonitor(listener: InterfaceUpdateListener) {
        if (isShutdown) return
        val callback = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) {
                if (isShutdown || defaultNetworkCallback !== this) return
                if (!isPhysicalInternetNetwork(network)) return
                val preferred = findNonVpnNetwork() ?: network
                underlyingNetwork = preferred
                notifyInterface(preferred, listener)
            }

            override fun onCapabilitiesChanged(
                network: Network,
                networkCapabilities: NetworkCapabilities,
            ) {
                if (isShutdown || defaultNetworkCallback !== this) return
                if (!hasPhysicalInternetCapabilities(networkCapabilities)) return
                val preferred = findNonVpnNetwork() ?: network
                underlyingNetwork = preferred
                notifyInterface(
                    preferred,
                    listener,
                    if (preferred == network) networkCapabilities else null,
                )
            }

            override fun onLost(network: Network) {
                if (isShutdown || defaultNetworkCallback !== this) return
                if (underlyingNetwork != null && underlyingNetwork != network) return
                val fallback = findNonVpnNetwork(excluding = network)
                underlyingNetwork = fallback
                if (fallback != null) {
                    notifyInterface(fallback, listener)
                } else {
                    safeUpdateDefaultInterface(listener, "", -1, false, false)
                }
            }
        }

        // L-8 (известное ограничение, не баг приложения): на Android 11+ SELinux запрещает
        // обычным приложениям netlink_route_socket bind, поэтому в logcat каждые ~3-6 с
        // появляется `avc: denied { bind } ... netlink_route_socket` от com.fetu.app.
        // Ядро sing-box пытается слушать netlink сам; мы подменяем это мониторингом
        // через ConnectivityManager (NetworkCallback ниже), так что функционал не страдает,
        // а шум AVC на нашей стороне не устраним.
        // Следим только за физическими сетями (NOT_VPN): registerDefaultNetworkCallback
        // при старте туннеля присылает сам VPN-интерфейс (tun0/tun1) и создаёт петлю.
        val request = NetworkRequest.Builder()
            .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
            .addCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN)
            .build()

        synchronized(callbackLock) {
            unregisterCallbackLocked()
            if (isShutdown) return
            try {
                connectivityManager.registerNetworkCallback(request, callback)
                defaultNetworkCallback = callback
            } catch (e: Exception) {
                // TooManyRequestsException / SecurityException не должны прорываться в Go JNI.
                Log.w(TAG, "Failed to register network callback: ${e.javaClass.simpleName}")
                defaultNetworkCallback = null
            }
        }

        val initialNetwork = findNonVpnNetwork()
        if (initialNetwork != null && !isShutdown) {
            underlyingNetwork = initialNetwork
            notifyInterface(initialNetwork, listener)
        }
    }

    private fun findNonVpnNetwork(excluding: Network? = null): Network? {
        val active = runCatching { connectivityManager.activeNetwork }.getOrNull()
        if (active != null && active != excluding && isPhysicalInternetNetwork(active)) {
            return active
        }
        @Suppress("DEPRECATION")
        val all = runCatching { connectivityManager.allNetworks }.getOrNull() ?: return null
        return all.firstOrNull { net ->
            net != excluding &&
                isPhysicalInternetNetwork(net, requireValidated = true, requireNotMetered = true)
        } ?: all.firstOrNull { net ->
            net != excluding && isPhysicalInternetNetwork(net, requireValidated = true)
        } ?: all.firstOrNull { net ->
            net != excluding && isPhysicalInternetNetwork(net, requireValidated = false)
        }
    }

    private fun isPhysicalInternetNetwork(
        network: Network,
        requireValidated: Boolean = false,
        requireNotMetered: Boolean = false,
    ): Boolean {
        val caps = runCatching { connectivityManager.getNetworkCapabilities(network) }.getOrNull()
            ?: return false
        return hasPhysicalInternetCapabilities(
            hasInternet = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET),
            notVpn = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN),
            validated = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED),
            notMetered = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED),
            requireValidated = requireValidated,
            requireNotMetered = requireNotMetered,
        )
    }

    private fun hasPhysicalInternetCapabilities(caps: NetworkCapabilities): Boolean =
        hasPhysicalInternetCapabilities(
            hasInternet = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET),
            notVpn = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN),
            validated = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED),
            notMetered = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED),
        )

    private fun notifyInterface(
        network: Network,
        listener: InterfaceUpdateListener,
        capsOverride: NetworkCapabilities? = null,
    ) {
        if (isShutdown) return
        val linkProps = runCatching { connectivityManager.getLinkProperties(network) }.getOrNull()
            ?: return
        val ifName = linkProps.interfaceName ?: return
        val ifIndex = try {
            NetworkInterface.getByName(ifName)?.index ?: -1
        } catch (_: Exception) {
            -1
        }
        if (ifIndex < 0) return

        val caps = capsOverride
            ?: runCatching { connectivityManager.getNetworkCapabilities(network) }.getOrNull()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP_MR1) {
            try {
                vpnService.setUnderlyingNetworks(arrayOf(network))
            } catch (_: Exception) {
            }
        }
        val isExpensive = caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED) == false
        val isConstrained = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_TEMPORARILY_NOT_METERED) == false && isExpensive
        } else {
            false
        }
        safeUpdateDefaultInterface(listener, ifName, ifIndex, isExpensive, isConstrained)
    }

    private fun safeUpdateDefaultInterface(
        listener: InterfaceUpdateListener,
        ifName: String,
        ifIndex: Int,
        isExpensive: Boolean,
        isConstrained: Boolean,
    ) {
        if (isShutdown) return
        try {
            listener.updateDefaultInterface(ifName, ifIndex, isExpensive, isConstrained)
        } catch (e: Exception) {
            Log.w(TAG, "Interface listener update skipped: ${e.javaClass.simpleName}")
        }
    }

    override fun closeDefaultInterfaceMonitor(listener: InterfaceUpdateListener) {
        synchronized(callbackLock) {
            unregisterCallbackLocked()
        }
    }

    private fun unregisterCallbackLocked() {
        val cb = defaultNetworkCallback ?: return
        defaultNetworkCallback = null
        try {
            connectivityManager.unregisterNetworkCallback(cb)
        } catch (_: Exception) {
        }
    }

    override fun getInterfaces(): NetworkInterfaceIterator {
        val list = safeCollectInterfaces { NetworkInterface.getNetworkInterfaces() }
        return object : NetworkInterfaceIterator {
            private var pos = 0
            override fun hasNext(): Boolean = pos < list.size
            override fun next(): LibboxNetworkInterface = list[pos++]
        }
    }

    private fun safeCollectInterfaces(
        provider: () -> java.util.Enumeration<NetworkInterface>?,
    ): List<LibboxNetworkInterface> = safeMapInterfaces(provider) { netIf ->
        if (!netIf.isUp) return@safeMapInterfaces null
        val addresses = mutableListOf<String>()
        for (ifa in netIf.interfaceAddresses) {
            val hostAddr = ifa.address?.hostAddress?.substringBefore('%') ?: continue
            addresses.add("$hostAddr/${ifa.networkPrefixLength}")
        }
        if (addresses.isEmpty()) return@safeMapInterfaces null

        LibboxNetworkInterface().apply {
            index = netIf.index
            mtu = netIf.mtu
            name = netIf.name
            this.addresses = ListStringIterator(addresses)
            flags = buildFlags(netIf)
            type = Libbox.InterfaceTypeOther
            dnsServer = ListStringIterator(emptyList())
            metered = false
        }
    }

    private fun buildFlags(netIf: NetworkInterface): Int {
        var flags = 0
        if (netIf.isUp) flags = flags or 1
        if (netIf.isLoopback) flags = flags or 8
        if (netIf.isPointToPoint) flags = flags or 16
        if (netIf.supportsMulticast()) flags = flags or 4096
        return flags
    }

    override fun underNetworkExtension(): Boolean = false

    override fun includeAllNetworks(): Boolean = false

    override fun readWIFIState(): WIFIState? = null

    override fun clearDNSCache() {}

    override fun sendNotification(notification: Notification) {}

    // --- libbox 1.14+: расширенный PlatformInterface (shell/bridge/NAT-функции не нужны). ---

    override fun cancelNotification(identifier: String, typeID: Int) {}

    override fun checkPlatformShell() {
        error("android shell is not supported")
    }

    override fun usePlatformShell(): Boolean = false

    override fun usePlatformBridge(): Boolean = false

    override fun createBridge(options: BridgeOptions?): BridgeSession {
        error("root bridge is not supported")
    }

    override fun openShellSession(
        user: PlatformUser?,
        command: String?,
        environ: StringIterator?,
        term: String?,
        rows: Int,
        cols: Int,
    ): ShellSession {
        error("shell session is not supported")
    }

    override fun lookupUser(username: String?): PlatformUser {
        error("user lookup is not supported")
    }

    override fun lookupSFTPServer(): String {
        error("SFTP server lookup is not supported")
    }

    override fun readSystemSSHHostKey(): String {
        error("SSH host key is not supported")
    }

    override fun registerMyInterface(name: String?) {}

    override fun startNeighborMonitor(listener: NeighborUpdateListener?) {}

    override fun closeNeighborMonitor(listener: NeighborUpdateListener?) {}

    override fun tailscaleHostname(): String = "${Build.MANUFACTURER} ${Build.MODEL}"

    fun shutdown() {
        synchronized(callbackLock) {
            isShutdown = true
            unregisterCallbackLocked()
        }
        underlyingNetwork = null
        dnsExecutor.shutdownNow()
    }

    private inner class AndroidLocalDnsTransport : LocalDNSTransport {
        override fun raw(): Boolean = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q

        override fun lookup(ctx: ExchangeContext, network: String, domain: String) {
            val cleanDomain = domain.trimEnd('.')
            val physicalNetwork = underlyingNetwork ?: findNonVpnNetwork()
            try {
                val addrs = if (physicalNetwork != null) {
                    physicalNetwork.getAllByName(cleanDomain)
                } else {
                    InetAddress.getAllByName(cleanDomain)
                }
                val filtered = addrs.filter { addr ->
                    when (network) {
                        "ip4" -> addr is Inet4Address
                        "ip6" -> addr is Inet6Address
                        else -> true
                    }
                }.mapNotNull { it.hostAddress }
                ctx.success(filtered.joinToString("\n"))
            } catch (_: Exception) {
                ctx.errnoCode(OsConstants.EAI_FAIL)
            }
        }

        override fun exchange(ctx: ExchangeContext, message: ByteArray) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
                ctx.errnoCode(OsConstants.ENOSYS)
                return
            }
            val physicalNetwork = underlyingNetwork ?: findNonVpnNetwork()
            if (physicalNetwork == null) {
                ctx.errnoCode(OsConstants.ENETUNREACH)
                return
            }
            val signal = CancellationSignal()
            val latch = CountDownLatch(1)
            val completed = AtomicBoolean(false)
            ctx.onCancel {
                signal.cancel()
                if (completed.compareAndSet(false, true)) {
                    ctx.errnoCode(OsConstants.ECANCELED)
                }
                latch.countDown()
            }
            try {
                DnsResolver.getInstance().rawQuery(
                    physicalNetwork,
                    message,
                    DnsResolver.FLAG_EMPTY,
                    dnsExecutor,
                    signal,
                    object : DnsResolver.Callback<ByteArray> {
                        override fun onAnswer(answer: ByteArray, rcode: Int) {
                            try {
                                if (completed.compareAndSet(false, true)) {
                                    if (rcode == 0) {
                                        ctx.rawSuccess(answer)
                                    } else {
                                        ctx.errorCode(rcode)
                                    }
                                }
                            } finally {
                                latch.countDown()
                            }
                        }

                        override fun onError(error: DnsResolver.DnsException) {
                            try {
                                if (completed.compareAndSet(false, true)) {
                                    ctx.errnoCode(OsConstants.EIO)
                                }
                            } finally {
                                latch.countDown()
                            }
                        }
                    },
                )
            } catch (_: Exception) {
                if (completed.compareAndSet(false, true)) {
                    ctx.errnoCode(OsConstants.EIO)
                }
                latch.countDown()
                return
            }
            try {
                if (!latch.await(10, TimeUnit.SECONDS)) {
                    signal.cancel()
                    if (completed.compareAndSet(false, true)) {
                        ctx.errnoCode(OsConstants.ETIMEDOUT)
                    }
                }
            } catch (_: InterruptedException) {
                signal.cancel()
                if (completed.compareAndSet(false, true)) {
                    ctx.errnoCode(OsConstants.EINTR)
                }
            }
        }
    }

    private class ListStringIterator(private val items: List<String>) : StringIterator {
        private var index = 0
        override fun hasNext(): Boolean = index < items.size
        override fun len(): Int = items.size
        override fun next(): String = items[index++]
    }

    internal companion object {
        const val TAG = "FetuPlatformBridge"

        internal fun <T, R> safeMapInterfaces(
            provider: () -> java.util.Enumeration<T>?,
            mapper: (T) -> R?,
        ): List<R> {
            val list = mutableListOf<R>()
            val interfaces = try {
                provider()
            } catch (_: Exception) {
                return emptyList()
            } ?: return emptyList()

            while (true) {
                val item = try {
                    if (!interfaces.hasMoreElements()) break
                    interfaces.nextElement()
                } catch (_: Exception) {
                    break
                }
                try {
                    mapper(item)?.let(list::add)
                } catch (_: Exception) {
                }
            }
            return list
        }

        internal fun hasPhysicalInternetCapabilities(
            hasInternet: Boolean,
            notVpn: Boolean,
            validated: Boolean = false,
            notMetered: Boolean = false,
            requireValidated: Boolean = false,
            requireNotMetered: Boolean = false,
        ): Boolean {
            if (!hasInternet || !notVpn) return false
            if (requireValidated && !validated) return false
            if (requireNotMetered && !notMetered) return false
            return true
        }
    }
}
