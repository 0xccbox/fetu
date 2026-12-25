package com.fetu.app.tunnel.singbox

import android.net.VpnService
import android.util.Log
import com.fetu.app.tunnel.SingBoxEngine
import io.nekohasekai.libbox.CommandClient
import io.nekohasekai.libbox.CommandClientHandler
import io.nekohasekai.libbox.CommandClientOptions
import io.nekohasekai.libbox.CommandServer
import io.nekohasekai.libbox.CommandServerHandler
import io.nekohasekai.libbox.ConnectionEvents
import io.nekohasekai.libbox.DnsQuery
import io.nekohasekai.libbox.Libbox
import io.nekohasekai.libbox.LogIterator
import io.nekohasekai.libbox.OutboundGroupIterator
import io.nekohasekai.libbox.OutboundGroupItemIterator
import io.nekohasekai.libbox.OverrideOptions
import io.nekohasekai.libbox.StatusMessage
import io.nekohasekai.libbox.StringIterator
import io.nekohasekai.libbox.SystemProxyStatus

/**
 * Реализация [SingBoxEngine] поверх libbox 1.14.
 *
 * Жизненным циклом ядра управляет CommandServer: `startOrReloadService`
 * запускает конфиг или перезагружает его без отдельного объекта сервиса,
 * `closeService` останавливает ядро. TUN открывает ядро через мост платформы,
 * дескриптор сразу передаётся сервису.
 */
internal class LibboxSingBoxEngine(
    private val vpnService: VpnService,
    private val callbacks: SingBoxEngine.Callbacks,
    private val onPhysicalNetworkEvent: (action: String, snapshot: Map<String, Any>?) -> Unit =
        { _, _ -> },
    private val onMonitorStateChanged: (active: Boolean) -> Unit = {},
) : SingBoxEngine {

    @Volatile
    private var bridge: FetuPlatformBridge? = null

    @Volatile
    private var server: CommandServer? = null

    @Volatile
    private var client: CommandClient? = null

    private val engineLock = Any()

    override val isRunning: Boolean get() = server != null

    fun currentPhysicalSnapshot(): Map<String, Any>? = bridge?.currentPhysicalSnapshot()

    fun isPhysicalMonitorActive(): Boolean = bridge?.isPhysicalMonitorActive() == true

    override fun ensureStarted() {
        if (server != null) return

        val bridge = FetuPlatformBridge(
            vpnService = vpnService,
            onTunOpened = { pfd -> callbacks.onTunOpened(pfd) },
            onPhysicalNetworkEvent = { action, snapshot ->
                onPhysicalNetworkEvent(action, snapshot?.toMap())
            },
            coreResetNetwork = { safeWithServer { it.resetNetwork() } },
            coreWake = { safeWithServer { it.wake() } },
            coreRebindStaleEndpoints = { safeWithServer { it.rebindStaleEndpoints() } },
            onMonitorStateChanged = onMonitorStateChanged,
        )
        this.bridge = bridge

        val server = CommandServer(serverHandler, bridge)
        this.server = server
        try {
            server.start()
        } catch (e: Exception) {
            close()
            throw e
        }

        val options = CommandClientOptions().apply {
            addCommand(Libbox.CommandStatus)
            addCommand(Libbox.CommandLog)
            // В libbox (v1.14+) StatusInterval — Go time.Duration (наносекунды), не миллисекунды.
            statusInterval = STATUS_INTERVAL_NS
        }
        val client = Libbox.newCommandClient(clientHandler, options)
        try {
            client.connect()
            this.client = client
        } catch (e: Exception) {
            Log.w(TAG, "CommandClient metrics subscription unavailable: ${e.javaClass.simpleName}")
        }
    }

    override fun validate(config: String) {
        Libbox.checkConfig(config)
    }

    override fun startOrReload(config: String) {
        checkNotNull(server).startOrReloadService(config, OverrideOptions())
    }

    private fun safeWithServer(action: (CommandServer) -> Unit) {
        synchronized(engineLock) {
            val active = server ?: return
            try {
                action(active)
            } catch (_: Exception) {
                // Ядро могло закрыться параллельно на serviceExecutor.
            }
        }
    }

    override fun resetNetwork() = safeWithServer { it.resetNetwork() }

    override fun wake() = safeWithServer { it.wake() }

    override fun rebindStaleEndpoints() = safeWithServer { it.rebindStaleEndpoints() }

    override fun close() {
        // Первым делом гасим мост, чтобы он перестал порождать фоновые wake/reset
        // к закрываемому ниже CommandServer.
        bridge?.shutdown()
        bridge = null
        synchronized(engineLock) {
            try {
                client?.disconnect()
            } catch (_: Exception) {
            }
            client = null

            try {
                server?.closeService()
            } catch (_: Exception) {
            }
            try {
                server?.close()
            } catch (_: Exception) {
            }
            server = null
        }
    }

    /** Обработчик команд ядра: системный прокси не поддерживается, stop — полная остановка. */
    private val serverHandler = object : CommandServerHandler {
        override fun getSystemProxyStatus(): SystemProxyStatus = SystemProxyStatus()

        override fun serviceReload() {
            // Перегрузка конфига инициируется Flutter через ACTION_RELOAD.
        }

        override fun serviceStop() {
            callbacks.onCoreStopped()
        }

        override fun setSystemProxyEnabled(isEnabled: Boolean) {}

        override fun connectSSHAgent(): Int = -1

        override fun triggerNativeCrash() {}

        override fun writeDebugMessage(message: String) {
            // Правило 16: подробные отладочные строки ядра с IP/доменами в logcat не пишем.
        }
    }

    /** Подписка на метрики ядра через CommandClient (только Status). */
    private val clientHandler = object : CommandClientHandler {
        override fun clearLogs() {}

        override fun connected() {}

        override fun disconnected(message: String?) {}

        override fun initializeClashMode(modeList: StringIterator?, currentMode: String?) {}

        override fun setDefaultLogLevel(level: Int) {}

        override fun updateClashMode(newMode: String?) {}

        override fun writeConnectionEvents(message: ConnectionEvents?) {}

        override fun writeDNSQuery(query: DnsQuery?) {}

        override fun writeGroups(message: OutboundGroupIterator?) {}

        override fun writeLogs(messageList: LogIterator?) {
            if (messageList == null) return
            while (messageList.hasNext()) {
                val entry = messageList.next() ?: continue
                if (entry.level in 0..WARN_LOG_LEVEL) callbacks.onLogLine(entry.message)
            }
        }

        override fun writeOutbounds(message: OutboundGroupItemIterator?) {}

        override fun writeStatus(message: StatusMessage?) {
            if (message == null || !message.trafficAvailable) return
            callbacks.onTraffic(
                message.uplink,
                message.downlink,
                message.uplinkTotal,
                message.downlinkTotal,
            )
        }
    }

    internal companion object {
        private const val TAG = "LibboxSingBoxEngine"
        // sing-box log/level.go: Panic, Fatal, Error, Warn, Info, Debug, Trace.
        private const val WARN_LOG_LEVEL = 3
        internal const val STATUS_INTERVAL_NS = 1_000_000_000L
    }
}
