package com.fetu.app

import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor
import android.os.SystemClock
import android.util.Log
import com.fetu.app.notification.TunnelDisplayStatus
import com.fetu.app.notification.TunnelNotificationFactory
import com.fetu.app.notification.TunnelNotificationSession
import io.nekohasekai.libbox.BoxService
import io.nekohasekai.libbox.CommandClient
import io.nekohasekai.libbox.CommandClientHandler
import io.nekohasekai.libbox.CommandClientOptions
import io.nekohasekai.libbox.CommandServer
import io.nekohasekai.libbox.CommandServerHandler
import io.nekohasekai.libbox.Connections
import io.nekohasekai.libbox.Libbox
import io.nekohasekai.libbox.OutboundGroupIterator
import io.nekohasekai.libbox.SetupOptions
import io.nekohasekai.libbox.StatusMessage
import io.nekohasekai.libbox.StringIterator
import io.nekohasekai.libbox.SystemProxyStatus
import java.io.File
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicReference

/** Android VpnService с интегрированным нативным ядром sing-box (libbox). */
class FetuVpnService : VpnService() {

    private val serviceExecutor = Executors.newSingleThreadExecutor()
    private var platformBridge: FetuPlatformBridge? = null
    private var boxService: BoxService? = null
    private var commandServer: CommandServer? = null
    private var commandClient: CommandClient? = null
    private var tunPfd: ParcelFileDescriptor? = null

    /** Данные узла и подписи для системного уведомления. */
    private var notificationSession: TunnelNotificationSession =
        TunnelNotificationSession.default

    /** Время последней перерисовки уведомления (для троттлинга скоростей). */
    private var lastNotificationAt = 0L

    override fun onCreate() {
        super.onCreate()
        ensureLibboxSetup(applicationContext)
        TunnelNotificationFactory.ensureChannel(this)
        notificationSession =
            TunnelNotificationSession.fromJson(pendingSessionJson) ?: notificationSession
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val action = intent?.action
        val config = intent?.getStringExtra(EXTRA_CONFIG)
        applySessionFrom(intent)

        when (action) {
            ACTION_DISCONNECT -> {
                serviceExecutor.execute {
                    stopTunnelLocked(updateToDisconnected = true)
                    stopSelf()
                }
            }
            ACTION_UPDATE_SESSION -> {
                // Данные пришли от Flutter: перерисовываем существующее уведомление.
                if (currentStatus != "disconnected") refreshNotification()
            }
            ACTION_RELOAD -> {
                if (config.isNullOrBlank()) {
                    return START_NOT_STICKY
                }
                serviceExecutor.execute {
                    reloadTunnelLocked(config)
                }
            }
            ACTION_CONNECT, null -> {
                if (config.isNullOrBlank()) {
                    Log.w(TAG, "VPN start ignored: config missing")
                    stopSelf(startId)
                    return START_NOT_STICKY
                }
                promoteToForeground()
                updateStatus("connecting")
                serviceExecutor.execute {
                    startTunnelLocked(config)
                }
            }
            else -> {
                stopSelf(startId)
            }
        }
        return START_NOT_STICKY
    }

    private fun promoteToForeground() {
        val notification = TunnelNotificationFactory.build(
            this,
            notificationSession,
            TunnelDisplayStatus.CONNECTING,
            0L,
            0L,
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            try {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
                )
            } catch (e: Throwable) {
                Log.w(TAG, "startForeground with specialUse failed: ${e.message}, falling back to systemExempted")
                try {
                    startForeground(
                        NOTIFICATION_ID,
                        notification,
                        ServiceInfo.FOREGROUND_SERVICE_TYPE_SYSTEM_EXEMPTED,
                    )
                } catch (e2: Throwable) {
                    Log.w(TAG, "startForeground with systemExempted failed: ${e2.message}, falling back to default")
                    startForeground(NOTIFICATION_ID, notification)
                }
            }
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun ensureCommandServerLocked() {
        if (commandServer != null) return
        try {
            val server = Libbox.newCommandServer(
                object : CommandServerHandler {
                    override fun getSystemProxyStatus(): SystemProxyStatus = SystemProxyStatus()
                    override fun postServiceClose() {
                        serviceExecutor.execute {
                            stopTunnelLocked(updateToDisconnected = true)
                            stopSelf()
                        }
                    }
                    override fun serviceReload() {}
                    override fun setSystemProxyEnabled(isEnabled: Boolean) {}
                },
                100,
            )
            server.start()
            commandServer = server

            val options = CommandClientOptions().apply {
                command = Libbox.CommandStatus
                statusInterval = 1_000_000_000L // 1 секунда в наносекундах
            }
            val client = Libbox.newCommandClient(
                object : CommandClientHandler {
                    override fun clearLogs() {}
                    override fun connected() {}
                    override fun disconnected(message: String?) {}
                    override fun initializeClashMode(modeList: StringIterator?, currentMode: String?) {}
                    override fun updateClashMode(newMode: String?) {}
                    override fun writeConnections(message: Connections?) {}
                    override fun writeGroups(message: OutboundGroupIterator?) {}
                    override fun writeLogs(messageList: StringIterator?) {}
                    override fun writeStatus(message: StatusMessage?) {
                        if (message == null || !message.trafficAvailable) return
                        val map = mapOf<String, Any>(
                            "uploadBytes" to message.uplinkTotal,
                            "downloadBytes" to message.downlinkTotal,
                            "uploadSpeed" to message.uplink,
                            "downloadSpeed" to message.downlink,
                            "ping" to 0,
                        )
                        latestMetrics.set(map)
                        onMetricsUpdated?.invoke(map)
                        maybeRefreshNotification()
                    }
                },
                options,
            )
            try {
                client.connect()
                commandClient = client
            } catch (e: Exception) {
                Log.w(TAG, "CommandClient metrics subscription unavailable: ${e.javaClass.simpleName}")
            }
        } catch (e: Exception) {
            Log.w(TAG, "CommandServer metrics server unavailable: ${e.message}")
        }
    }

    private fun startTunnelLocked(configJson: String) {
        try {
            Libbox.checkConfig(configJson)
            // The new connection already promoted the service. Reset only tunnel resources.
            clearTunnelLocked()

            val bridge = FetuPlatformBridge(this) { newPfd ->
                val previous = tunPfd
                tunPfd = newPfd
                try {
                    previous?.close()
                } catch (_: Exception) {
                }
            }
            platformBridge = bridge

            ensureCommandServerLocked()
            val service = Libbox.newService(configJson, bridge)
            service.start()
            boxService = service
            try {
                commandServer?.setService(service)
            } catch (e: Exception) {
                Log.w(TAG, "Failed to attach service to CommandServer: ${e.message}")
            }

            updateStatus("connected")
            refreshNotification()
        } catch (e: Exception) {
            // Временный расширенный лог для отладки
            Log.e(TAG, "Failed to start sing-box tunnel: ${e.message}", e)
            stopTunnelLocked(updateToDisconnected = false)
            updateStatus("error")
            onError?.invoke(e.javaClass.simpleName)
            stopSelf()
        }
    }

    private fun reloadTunnelLocked(configJson: String) {
        try {
            Libbox.checkConfig(configJson)
            val bridge = platformBridge ?: run {
                startTunnelLocked(configJson)
                return
            }

            // Закрываем старый экземпляр sing-box и прежний TUN fd до открытия нового.
            val oldService = boxService
            boxService = null
            commandServer?.setService(null)
            try {
                oldService?.close()
            } catch (_: Exception) {
            }
            try {
                tunPfd?.close()
            } catch (_: Exception) {
            }
            tunPfd = null

            val newService = Libbox.newService(configJson, bridge)
            newService.start()
            boxService = newService
            commandServer?.setService(newService)
            updateStatus("connected")
        } catch (e: Exception) {
            Log.e(TAG, "Live reload failed: ${e.javaClass.simpleName}")
            stopTunnelLocked(updateToDisconnected = false)
            updateStatus("error")
            onError?.invoke(e.javaClass.simpleName)
            stopSelf()
        }
    }

    private fun clearTunnelLocked() {
        commandServer?.setService(null)
        try {
            boxService?.close()
        } catch (_: Exception) {
        }
        boxService = null

        try {
            commandClient?.disconnect()
        } catch (_: Exception) {
        }
        commandClient = null

        try {
            commandServer?.close()
        } catch (_: Exception) {
        }
        commandServer = null

        platformBridge?.shutdown()
        platformBridge = null

        try {
            tunPfd?.close()
        } catch (_: Exception) {
        }
        tunPfd = null

        latestMetrics.set(emptyMetrics())
    }

    private fun stopTunnelLocked(updateToDisconnected: Boolean) {
        clearTunnelLocked()
        if (updateToDisconnected) {
            updateStatus("disconnected")
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
    }

    override fun onRevoke() {
        // Инвариант #4: при отзыве VPN-разрешения останавливаем туннель.
        serviceExecutor.execute {
            stopTunnelLocked(updateToDisconnected = true)
            stopSelf()
        }
        super.onRevoke()
    }

    override fun onDestroy() {
        try {
            val future = serviceExecutor.submit {
                stopTunnelLocked(updateToDisconnected = true)
            }
            future.get(2, java.util.concurrent.TimeUnit.SECONDS)
        } catch (_: Exception) {
        } finally {
            serviceExecutor.shutdownNow()
        }
        super.onDestroy()
    }

    /** Забирает данные узла из интента или из общего «почтового ящика». */
    private fun applySessionFrom(intent: Intent?) {
        val raw = intent?.getStringExtra(EXTRA_SESSION) ?: pendingSessionJson
        if (raw.isNullOrBlank()) return
        TunnelNotificationSession.fromJson(raw)?.let { notificationSession = it }
        pendingSessionJson = null
    }

    /** Перерисовывает уведомление под текущее состояние и метрики. */
    private fun refreshNotification() {
        val metrics = latestMetrics.get()
        val download = (metrics["downloadSpeed"] as? Number)?.toLong() ?: 0L
        val upload = (metrics["uploadSpeed"] as? Number)?.toLong() ?: 0L
        val status = if (currentStatus == "connected") {
            TunnelDisplayStatus.CONNECTED
        } else {
            TunnelDisplayStatus.CONNECTING
        }
        val notification = TunnelNotificationFactory.build(
            this,
            notificationSession,
            status,
            download,
            upload,
        )
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return
        lastNotificationAt = SystemClock.elapsedRealtime()
        try {
            manager.notify(TunnelNotificationFactory.NOTIFICATION_ID, notification)
        } catch (e: Exception) {
            Log.w(TAG, "Notification update skipped: ${e.javaClass.simpleName}")
        }
    }

    /** Обновляет скорости в шторке не чаще, чем раз в [NOTIFICATION_REFRESH_MS]. */
    private fun maybeRefreshNotification() {
        if (currentStatus != "connected") return
        val now = SystemClock.elapsedRealtime()
        if (now - lastNotificationAt < NOTIFICATION_REFRESH_MS) return
        refreshNotification()
    }

    companion object {
        private const val TAG = "FetuVpnService"
        private const val NOTIFICATION_ID = TunnelNotificationFactory.NOTIFICATION_ID
        private const val NOTIFICATION_REFRESH_MS = 2_000L

        const val ACTION_CONNECT = "com.fetu.app.ACTION_CONNECT"
        const val ACTION_DISCONNECT = "com.fetu.app.ACTION_DISCONNECT"
        const val ACTION_RELOAD = "com.fetu.app.ACTION_RELOAD"
        const val ACTION_UPDATE_SESSION = "com.fetu.app.ACTION_UPDATE_SESSION"
        const val EXTRA_CONFIG = "config"
        const val EXTRA_SESSION = "session"

        /** Данные уведомления, присланные до старта сервиса. */
        @Volatile
        var pendingSessionJson: String? = null

        private val libboxInitialized = AtomicBoolean(false)
        private val statusRef = AtomicReference("disconnected")
        private val latestMetrics = AtomicReference(emptyMetrics())

        @Volatile
        var onStatusChanged: ((String) -> Unit)? = null

        @Volatile
        var onMetricsUpdated: ((Map<String, Any>) -> Unit)? = null

        @Volatile
        var onError: ((String) -> Unit)? = null

        val currentStatus: String
            get() = statusRef.get()

        fun currentMetricsMap(): Map<String, Any> = latestMetrics.get()

        private fun updateStatus(status: String) {
            statusRef.set(status)
            onStatusChanged?.invoke(status)
        }

        private fun emptyMetrics(): Map<String, Any> = mapOf(
            "uploadBytes" to 0L,
            "downloadBytes" to 0L,
            "uploadSpeed" to 0L,
            "downloadSpeed" to 0L,
            "ping" to 0,
        )

        fun ensureLibboxSetup(context: Context) {
            if (!libboxInitialized.compareAndSet(false, true)) return
            try {
                val baseDir = File(context.filesDir, "sing-box").apply { mkdirs() }
                val workDir = File(baseDir, "working").apply { mkdirs() }
                val tempDir = File(context.cacheDir, "sing-box-tmp").apply { mkdirs() }
                val options = SetupOptions().apply {
                    basePath = baseDir.absolutePath
                    workingPath = workDir.absolutePath
                    tempPath = tempDir.absolutePath
                    fixAndroidStack = true
                }
                Libbox.setup(options)
            } catch (e: Throwable) {
                libboxInitialized.set(false)
                Log.e(TAG, "Libbox setup failed: ${e.javaClass.simpleName}")
            }
        }
    }
}
