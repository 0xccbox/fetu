package com.fetu.app.tunnel.singbox

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor
import android.util.Log
import com.fetu.app.TunConfigurator
import com.fetu.app.tunnel.DefaultInterfaceState
import com.fetu.app.tunnel.DefaultInterfaceTracker
import com.fetu.app.tunnel.PhysicalNetworkSupport
import com.fetu.app.tunnel.PhysicalNetworkSnapshotData
import com.fetu.app.tunnel.PhysicalNetworkSwitchPolicy
import com.fetu.app.tunnel.PhysicalRecoveryKind
import io.nekohasekai.libbox.BridgeOptions
import io.nekohasekai.libbox.BridgeSession
import io.nekohasekai.libbox.ConnectionOwner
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
import java.net.InetSocketAddress
import java.net.NetworkInterface
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.ScheduledExecutorService
import java.util.concurrent.ScheduledFuture
import java.util.concurrent.TimeUnit

/** Мост PlatformInterface для libbox (sing-box) на Android. */
class FetuPlatformBridge(
    private val vpnService: VpnService,
    private val onTunOpened: (ParcelFileDescriptor) -> Unit,
    /**
     * События физической сети и лёгкое восстановление соединений ядра.
     * Возвращает управление мгновенно; тяжёлые операции сам мост делает отложенно.
     */
    private val onPhysicalNetworkEvent: (action: String, snapshot: PhysicalNetworkSnapshotData?) -> Unit =
        { _, _ -> },
    private val onMonitorStateChanged: (active: Boolean) -> Unit = {},
    private val coreResetNetwork: () -> Unit = {},
    private val coreWake: () -> Unit = {},
    private val coreRebindStaleEndpoints: () -> Unit = {},
) : PlatformInterface {

    private val connectivityManager =
        vpnService.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
    private val dnsExecutor: ExecutorService = Executors.newCachedThreadPool { runnable ->
        Thread(runnable, "FetuLocalDns").apply { isDaemon = true }
    }
    private val monitorExecutor: ExecutorService = Executors.newSingleThreadExecutor { runnable ->
        Thread(runnable, "FetuNetMonitor").apply { isDaemon = true }
    }
    private val healExecutor: ScheduledExecutorService = Executors.newSingleThreadScheduledExecutor { runnable ->
        Thread(runnable, "FetuNetHeal").apply { isDaemon = true }
    }
    private val healLock = Any()
    private var pendingReset: ScheduledFuture<*>? = null
    private val switchPolicy = PhysicalNetworkSwitchPolicy()
    private val callbackLock = Any()
    private val underlyingLock = Any()
    private val interfaceTracker = DefaultInterfaceTracker<Network>()

    @Volatile
    private var defaultNetworkCallback: ConnectivityManager.NetworkCallback? = null

    @Volatile
    private var underlyingNetwork: Network? = null

    @Volatile
    private var lastReportedPhysicalSnapshot: PhysicalNetworkSnapshotData? = null

    @Volatile
    private var physicalNetworkLost = false

    /** Активна ли сейчас регистрация `NOT_VPN` NetworkCallback (для честного режима в Dart). */
    @Volatile
    private var physicalMonitorActive = false

    @Volatile
    private var isShutdown = false

    /** Текущий обезличенный снимок физической сети (для сверки после старта Dart). */
    fun currentPhysicalSnapshot(): Map<String, Any>? =
        if (physicalNetworkLost) null else lastReportedPhysicalSnapshot?.toMap()

    fun isPhysicalMonitorActive(): Boolean = physicalMonitorActive && !isShutdown

    override fun localDNSTransport(): LocalDNSTransport =
        AndroidLocalDnsTransport(::currentPhysicalNetwork, dnsExecutor)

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
        currentPhysicalNetwork()?.let { net ->
            TunConfigurator.onPhysicalNetworkKeyChanged("net_${net.hashCode()}")
        }
        val snapshot = LibboxTunConfigurator.snapshot(options)
        val pfd = LibboxTunConfigurator.establishTun(
            vpnService = vpnService,
            snapshot = snapshot,
            logWarn = { message -> Log.w(TAG, message) },
            // Не передаём Throwable в Log.e: стектрейс печатает e.message с системными деталями.
            logError = { message, error -> Log.e(TAG, "$message: ${error.javaClass.simpleName}") },
        ) ?: throw IllegalStateException("VpnService.Builder.establish() returned null")
        onTunOpened(pfd)

        synchronized(underlyingLock) {
            interfaceTracker.onTunEstablished()
            val currentNet = currentPhysicalNetwork()
            if (currentNet != null) {
                applyUnderlyingNetworkLocked(currentNet)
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

        // Следим только за физическими сетями (NOT_VPN): registerDefaultNetworkCallback
        // при старте туннеля присылает сам VPN-интерфейс (tun0/tun1) и создаёт петлю.
        // Все коллбэки и стартовый снимок выполняются последовательно в monitorExecutor
        // под токеном сессии, а повторные onCapabilitiesChanged (RSSI, оценка скорости)
        // отсекает interfaceTracker — иначе setUnderlyingNetworks и updateDefaultInterface
        // дёргаются каждые ~3-6 с и провоцируют лишние netlink-опросы ядра (L-8).
        val request = NetworkRequest.Builder()
            .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
            .addCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN)
            .build()

        var monitorToken = 0L
        synchronized(callbackLock) {
            unregisterCallbackLocked()
            if (isShutdown) return
            monitorToken = interfaceTracker.onMonitorStarted()
            if (monitorToken == 0L) return
            synchronized(healLock) {
                switchPolicy.onSessionReset(preserveLostState = physicalNetworkLost)
                pendingReset?.cancel(false)
                pendingReset = null
            }

            val callback = object : ConnectivityManager.NetworkCallback() {
                override fun onAvailable(network: Network) {
                    enqueueMonitorWork(monitorToken) {
                        if (defaultNetworkCallback !== this) return@enqueueMonitorWork
                        if (!isPhysicalInternetNetwork(network)) return@enqueueMonitorWork
                        val preferred = findNonVpnNetwork() ?: network
                        notifyInterface(preferred, listener, monitorToken, allowRecover = true)
                    }
                }

                override fun onCapabilitiesChanged(
                    network: Network,
                    networkCapabilities: NetworkCapabilities,
                ) {
                    enqueueMonitorWork(monitorToken) {
                        if (defaultNetworkCallback !== this) return@enqueueMonitorWork
                        if (!hasPhysicalInternetCapabilities(networkCapabilities)) {
                            return@enqueueMonitorWork
                        }
                        val preferred = findNonVpnNetwork() ?: network
                        notifyInterface(
                            preferred,
                            listener,
                            monitorToken,
                            if (preferred == network) networkCapabilities else null,
                            allowRecover = true,
                        )
                    }
                }

                override fun onLost(network: Network) {
                    enqueueMonitorWork(monitorToken) {
                        if (defaultNetworkCallback !== this) return@enqueueMonitorWork
                        handleNetworkLost(network, listener, monitorToken)
                    }
                }
            }

            defaultNetworkCallback = callback
            try {
                connectivityManager.registerNetworkCallback(request, callback)
            } catch (e: Exception) {
                // TooManyRequestsException / SecurityException не должны прорываться в Go JNI.
                Log.w(TAG, "Failed to register network callback: ${e.javaClass.simpleName}")
                defaultNetworkCallback = null
                interfaceTracker.onMonitorClosed()
                physicalMonitorActive = false
                return
            }
            physicalMonitorActive = true
            runCatching { onMonitorStateChanged(true) }
        }

        enqueueMonitorWork(monitorToken) {
            val initialNetwork = findNonVpnNetwork() ?: return@enqueueMonitorWork
            notifyInterface(initialNetwork, listener, monitorToken, allowRecover = true)
        }
    }

    private fun enqueueMonitorWork(monitorToken: Long, task: () -> Unit) {
        if (isShutdown || !interfaceTracker.isMonitorActive(monitorToken)) return
        try {
            monitorExecutor.execute {
                if (isShutdown || !interfaceTracker.isMonitorActive(monitorToken)) return@execute
                task()
            }
        } catch (_: RejectedExecutionException) {
        }
    }

    private fun handleNetworkLost(
        network: Network,
        listener: InterfaceUpdateListener,
        monitorToken: Long,
    ) {
        if (!interfaceTracker.isMonitorActive(monitorToken)) return
        var fallback: Network? = null
        var lostToken: Long? = null
        synchronized(underlyingLock) {
            if (!interfaceTracker.isMonitorActive(monitorToken)) return
            val current = underlyingNetwork
            if (current != null && current != network) return
            fallback = findNonVpnNetwork(excluding = network)
            underlyingNetwork = fallback
            if (fallback == null) {
                lostToken = interfaceTracker.beginNetworkLost(monitorToken)
            }
        }
        val next = fallback
        if (next != null) {
            notifyInterface(next, listener, monitorToken, allowRecover = true)
        } else if (lostToken != null &&
            safeUpdateDefaultInterface(monitorToken, listener, "", -1, false, false)
        ) {
            interfaceTracker.commitInterfaceUpdate(DefaultInterfaceState.LOST, lostToken!!)
        }
        if (fallback == null && lostToken != null) {
            physicalNetworkLost = true
            synchronized(healLock) {
                pendingReset?.cancel(false)
                pendingReset = null
                switchPolicy.onNetworkLost()
            }
            lastReportedPhysicalSnapshot = null
            safeNotifyPhysicalEvent("lost", null)
        }
    }

    private fun currentPhysicalNetwork(): Network? =
        underlyingNetwork?.takeIf(::isPhysicalInternetNetwork) ?: findNonVpnNetwork()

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
        return PhysicalNetworkSupport.hasPhysicalInternetCapabilities(
            hasInternet = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET),
            notVpn = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN),
            validated = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED),
            notMetered = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED),
            requireValidated = requireValidated,
            requireNotMetered = requireNotMetered,
        )
    }

    private fun hasPhysicalInternetCapabilities(caps: NetworkCapabilities): Boolean =
        PhysicalNetworkSupport.hasPhysicalInternetCapabilities(
            hasInternet = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET),
            notVpn = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN),
            validated = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED),
            notMetered = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED),
        )

    private fun notifyInterface(
        network: Network,
        listener: InterfaceUpdateListener,
        monitorToken: Long,
        capsOverride: NetworkCapabilities? = null,
        allowRecover: Boolean = false,
    ) {
        if (isShutdown || !interfaceTracker.isMonitorActive(monitorToken)) return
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
            ?: return

        synchronized(underlyingLock) {
            if (!interfaceTracker.isMonitorActive(monitorToken)) return
            underlyingNetwork = network
            applyUnderlyingNetworkLocked(network, monitorToken)
        }

        val isExpensive = !caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED)
        val isConstrained = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            !caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_TEMPORARILY_NOT_METERED) &&
                isExpensive
        } else {
            false
        }
        val nextState = DefaultInterfaceState(
            ifName = ifName,
            ifIndex = ifIndex,
            isExpensive = isExpensive,
            isConstrained = isConstrained,
        )
        val transport = transportKindOf(caps)
        // networkHandle/netId стабилен для сети, в отличие от identityHashCode
        // Java-обёртки, которая при распаковке из Parcel создаётся заново.
        val networkKey = "net_${network.hashCode()}"
        TunConfigurator.onPhysicalNetworkKeyChanged(networkKey)
        val recovery: PhysicalRecoveryKind
        val snapshot: PhysicalNetworkSnapshotData
        synchronized(healLock) {
            recovery = switchPolicy.onInterfaceApplied(networkKey, ifName, transport)
            snapshot = switchPolicy.currentSnapshot() ?: return
        }
        val token = interfaceTracker.beginInterfaceUpdate(monitorToken, nextState)
        if (token != null) {
            if (safeUpdateDefaultInterface(monitorToken, listener, ifName, ifIndex, isExpensive, isConstrained)) {
                interfaceTracker.commitInterfaceUpdate(nextState, token)
            }
        }
        if (allowRecover) {
            physicalNetworkLost = false
            lastReportedPhysicalSnapshot = snapshot
            val isRestore = recovery == PhysicalRecoveryKind.WAKE_REBIND_AND_RESET
            // Событие смены/восстановления физической сети шлём ТОЛЬКО при реальном
            // событии пути (REBIND / WAKE), но не при перезапуске монитора (INITIAL_APPLY):
            // иначе каждый reloadConfig вызывал бы повторную «смену сети» в Dart.
            when (recovery) {
                PhysicalRecoveryKind.REBIND_AND_RESET ->
                    safeNotifyPhysicalEvent("changed", snapshot)
                PhysicalRecoveryKind.WAKE_REBIND_AND_RESET ->
                    safeNotifyPhysicalEvent("restored", snapshot)
                PhysicalRecoveryKind.INITIAL_APPLY ->
                    safeNotifyPhysicalEvent("initial", snapshot)
                PhysicalRecoveryKind.NONE -> Unit
            }
            if (recovery == PhysicalRecoveryKind.NONE && token != null) {
                safeNotifyMonitorReady()
            }
            scheduleCoreRecovery(recovery, monitorToken)
        }
    }

    private fun safeNotifyMonitorReady() {
        if (!physicalMonitorActive) return
        try {
            onMonitorStateChanged(true)
        } catch (_: Exception) {
        }
    }

    private fun scheduleCoreRecovery(kind: PhysicalRecoveryKind, monitorToken: Long) {
        if (kind == PhysicalRecoveryKind.NONE || kind == PhysicalRecoveryKind.INITIAL_APPLY || isShutdown) return
        synchronized(healLock) {
            if (isShutdown) return
            if (kind == PhysicalRecoveryKind.WAKE_REBIND_AND_RESET) {
                runCatching { coreWake() }
            }
            runCatching { coreRebindStaleEndpoints() }
            pendingReset?.cancel(false)
            val delayMs = if (kind == PhysicalRecoveryKind.WAKE_REBIND_AND_RESET) {
                WAKE_RESET_DEBOUNCE_MS
            } else {
                SWITCH_RESET_DEBOUNCE_MS
            }
            pendingReset = try {
                healExecutor.schedule({
                    if (isShutdown || !interfaceTracker.isMonitorActive(monitorToken)) return@schedule
                    runCatching { coreResetNetwork() }
                }, delayMs, TimeUnit.MILLISECONDS)
            } catch (_: RejectedExecutionException) {
                null
            }
        }
    }

    private fun transportKindOf(caps: NetworkCapabilities): String = when {
        caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> "wifi"
        caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> "cellular"
        caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> "ethernet"
        else -> "other"
    }

    private fun safeNotifyPhysicalEvent(action: String, snapshot: PhysicalNetworkSnapshotData?) {
        try {
            onPhysicalNetworkEvent(action, snapshot)
        } catch (_: Exception) {
            // Сетевой колбэк никогда не должен падать из-за слушателя событий.
        }
    }

    private fun applyUnderlyingNetworkLocked(
        network: Network,
        expectedMonitorToken: Long? = null,
    ) {
        if (isShutdown || Build.VERSION.SDK_INT < Build.VERSION_CODES.LOLLIPOP_MR1) return
        val gen = interfaceTracker.beginUnderlyingUpdate(network, expectedMonitorToken) ?: return
        try {
            vpnService.setUnderlyingNetworks(arrayOf(network))
            interfaceTracker.commitUnderlyingUpdate(network, gen, expectedMonitorToken)
        } catch (_: Exception) {
        }
    }

    private fun safeUpdateDefaultInterface(
        monitorToken: Long,
        listener: InterfaceUpdateListener,
        ifName: String,
        ifIndex: Int,
        isExpensive: Boolean,
        isConstrained: Boolean,
    ): Boolean {
        if (isShutdown || !interfaceTracker.isMonitorActive(monitorToken)) return false
        return try {
            listener.updateDefaultInterface(ifName, ifIndex, isExpensive, isConstrained)
            true
        } catch (e: Exception) {
            Log.w(TAG, "Interface listener update skipped: ${e.javaClass.simpleName}")
            false
        }
    }

    override fun closeDefaultInterfaceMonitor(listener: InterfaceUpdateListener) {
        synchronized(callbackLock) {
            unregisterCallbackLocked()
            interfaceTracker.onMonitorClosed()
            physicalMonitorActive = false
        }
        runCatching { onMonitorStateChanged(false) }
        synchronized(healLock) {
            pendingReset?.cancel(false)
            pendingReset = null
        }
        physicalNetworkLost = false
        lastReportedPhysicalSnapshot = null
        synchronized(underlyingLock) {
            underlyingNetwork = null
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
    ): List<LibboxNetworkInterface> = PhysicalNetworkSupport.safeMapInterfaces(provider) iface@{ netIf ->
        if (!netIf.isUp) return@iface null
        val addresses = mutableListOf<String>()
        for (ifa in netIf.interfaceAddresses) {
            val hostAddr = ifa.address?.hostAddress?.substringBefore('%') ?: continue
            addresses.add("$hostAddr/${ifa.networkPrefixLength}")
        }
        if (addresses.isEmpty()) return@iface null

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

    override fun underAppStore(): Boolean = false

    fun shutdown() {
        synchronized(callbackLock) {
            isShutdown = true
            unregisterCallbackLocked()
            interfaceTracker.onShutdown()
            physicalMonitorActive = false
            monitorExecutor.shutdownNow()
            dnsExecutor.shutdownNow()
        }
        synchronized(healLock) {
            pendingReset?.cancel(false)
            pendingReset = null
            healExecutor.shutdownNow()
        }
        synchronized(underlyingLock) {
            underlyingNetwork = null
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
        internal const val SWITCH_RESET_DEBOUNCE_MS = 1_500L
        internal const val WAKE_RESET_DEBOUNCE_MS = 1_200L
    }
}
