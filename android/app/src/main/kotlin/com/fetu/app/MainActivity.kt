package com.fetu.app

import android.app.Activity
import android.content.Intent
import android.net.VpnService
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.provider.Settings
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import com.fetu.app.notification.NotificationPermission
import com.fetu.app.tunnel.TunnelCores
import com.fetu.app.tunnel.TunnelEngine
import com.fetu.app.tunnel.singbox.SingBoxEngineFactory

/** Связывает Flutter Platform Channel с нативным VPN-сервисом и его ядрами. */
class MainActivity : FlutterActivity() {

    private var channel: MethodChannel? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingConnectConfig: String? = null
    /** Ядро, выбранное для отложенного connect (после диалога VPN-разрешения). */
    private var pendingConnectCore: String? = null
    /** Фильтры приложений отложенного connect (правила «по приложениям» shoes). */
    private var pendingConnectInclude: List<String> = emptyList()
    private var pendingConnectExclude: List<String> = emptyList()
    private var pendingConnectResult: MethodChannel.Result? = null

    /** Момент выдачи отложенных ответов (`elapsedRealtime`), для авто-очистки. */
    private var pendingPermissionAt = 0L
    private var pendingConnectAt = 0L
    private var pendingReloadAt = 0L

    /**
     * Отложенный ответ `reloadConfig`: закрывается только когда нативный слой
     * реально применил (или отверг) конфиг — Dart-откат срабатывает по факту.
     */
    private var pendingReloadResult: MethodChannel.Result? = null
    private var statusCallback: ((String) -> Unit)? = null
    private var metricsCallback: ((Map<String, Any>) -> Unit)? = null
    private var errorCallback: ((String) -> Unit)? = null
    private var reloadCallback: ((Boolean, String?) -> Unit)? = null

    /** Канал «оболочки»: быстрые действия, уведомления, плитка (Android-специфика). */
    private val shell = ShellChannelHandler(this) { live ->
        dispatchToService(FetuVpnService.ACTION_UPDATE_SESSION, null, null, live)
    }

    private var resumed = false
    private var lastMetricsPushAt = 0L
    private val promptQueue = SystemPromptQueue()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        FetuVpnService.appContext = applicationContext
        shell.handleIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        shell.handleIntent(intent)
    }

    override fun onResume() {
        super.onResume()
        resumed = true
        promptQueue.onResume()
    }

    override fun onPause() {
        resumed = false
        promptQueue.onPause()
        super.onPause()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        SingBoxEngineFactory.ensureSetup(applicationContext)
        FetuVpnService.clearStaleErrorIfIdle()

        val methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        channel = methodChannel

        val onStatus: (String) -> Unit = { status ->
            runOnUiThread {
                channel?.invokeMethod("onStatusChanged", status)
            }
        }
        val onMetrics: (Map<String, Any>) -> Unit = { metrics ->
            // В фоне метрики нужны Flutter редко: шторку рисует сервис сам.
            val now = SystemClock.elapsedRealtime()
            if (resumed || now - lastMetricsPushAt >= BACKGROUND_METRICS_MS) {
                lastMetricsPushAt = now
                runOnUiThread {
                    channel?.invokeMethod("onMetricsUpdated", metrics)
                }
            }
        }
        val onErr: (String) -> Unit = { error ->
            runOnUiThread {
                channel?.invokeMethod("onError", error)
            }
        }
        val onReload: (Boolean, String?) -> Unit = { success, error ->
            runOnUiThread { resolvePendingReload(success, error) }
        }
        statusCallback = onStatus
        metricsCallback = onMetrics
        errorCallback = onErr
        reloadCallback = onReload
        FetuVpnService.onStatusChanged = onStatus
        FetuVpnService.onMetricsUpdated = onMetrics
        FetuVpnService.onError = onErr
        FetuVpnService.onReloadResult = onReload

        shell.attach(flutterEngine)

        methodChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "isVpnAvailable" -> result.success(TunnelCores.anyAvailable())
                "isTunnelCoreAvailable" -> {
                    val core = (call.arguments as? Map<*, *>)?.get("core") as? String
                    result.success(core != null && isCoreAvailable(core))
                }
                "getActiveTunnelCore" -> result.success(FetuVpnService.currentTunnelCore)

                "requestVpnPermission" -> handleRequestPermission(result)

                "connect" -> {
                    val args = call.arguments as? Map<*, *>
                    val config = args?.get("config") as? String
                    val core = args?.get("core") as? String
                    val killSwitch = args?.get("killSwitch") as? Boolean
                    val includePackages = stringListArgument(args, "includePackages")
                    val excludePackages = stringListArgument(args, "excludePackages")
                    if (killSwitch != null) {
                        FetuVpnService.setKillSwitchEnabled(this, killSwitch)
                    }
                    if (config.isNullOrBlank()) {
                        result.error("INVALID_ARGUMENT", "VPN configuration is required", null)
                    } else if (!isCoreAvailable(core)) {
                        result.error("VPN_CORE_UNAVAILABLE", "selected tunnel core is unavailable", null)
                    } else {
                        Log.i(TAG, "connect: core=$core filters=${includePackages.size}+${excludePackages.size}")
                        pendingConnectCore = core
                        handleConnect(
                            config,
                            result,
                            includePackages = includePackages,
                            excludePackages = excludePackages,
                        )
                    }
                }

                "reloadConfig" -> {
                    val args = call.arguments as? Map<*, *>
                    val config = args?.get("config") as? String
                    val core = args?.get("core") as? String
                    val killSwitch = args?.get("killSwitch") as? Boolean
                    val includePackages = stringListArgument(args, "includePackages")
                    val excludePackages = stringListArgument(args, "excludePackages")
                    if (config.isNullOrBlank()) {
                        result.error("INVALID_ARGUMENT", "VPN configuration is required", null)
                    } else if (!isCoreAvailable(core)) {
                        result.error("VPN_CORE_UNAVAILABLE", "selected tunnel core is unavailable", null)
                    } else {
                        handleReload(
                            config,
                            core,
                            killSwitch,
                            includePackages,
                            excludePackages,
                            result,
                        )
                    }
                }

                "setKillSwitch" -> {
                    val enabled = (call.arguments as? Map<*, *>)?.get("enabled") as? Boolean ?: false
                    FetuVpnService.setKillSwitchEnabled(this, enabled)
                    if (FetuVpnService.currentStatus != "disconnected") {
                        val intent = Intent(this, FetuVpnService::class.java).apply {
                            action = FetuVpnService.ACTION_SET_KILL_SWITCH
                            putExtra(FetuVpnService.EXTRA_KILL_SWITCH, enabled)
                        }
                        runCatching {
                            if (enabled && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                startForegroundService(intent)
                            } else {
                                startService(intent)
                            }
                        }
                    }
                    result.success(true)
                }

                "enterKillSwitchHold" -> {
                    FetuVpnService.setKillSwitchEnabled(this, true)
                    val dispatched = dispatchToService(
                        FetuVpnService.ACTION_ENTER_KILL_SWITCH_HOLD,
                        null,
                    )
                    result.success(dispatched)
                }

                "getLastError" -> {
                    val err = if (FetuVpnService.isKillSwitchHolding) {
                        "kill_switch_active"
                    } else {
                        null
                    }
                    result.success(err)
                }

                "getCoreLogs" -> {
                    result.success(FetuVpnService.recentCoreLogs())
                }

                "getSystemVpnLockdown" -> {
                    result.success(FetuVpnService.currentSystemVpnLockdown(applicationContext))
                }

                "openVpnSettings" -> {
                    // Системный экран VPN: там пользователь сам включает
                    // «Постоянный VPN» и «Блокировку подключений без VPN» —
                    // программно эти настройки менять нельзя.
                    val opened = runCatching {
                        val intent = Intent(Settings.ACTION_VPN_SETTINGS)
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        true
                    }.getOrDefault(false)
                    if (!opened) {
                        Log.w("FetuMainActivity", "VPN settings screen unavailable")
                    }
                    result.success(opened)
                }

                "probeTcpBypass" -> {
                    val args = call.arguments as? Map<*, *>
                    val host = args?.get("host") as? String
                    val port = (args?.get("port") as? Number)?.toInt() ?: 0
                    val timeoutMs = (args?.get("timeoutMs") as? Number)?.toInt() ?: 2000
                    if (host.isNullOrBlank() || port <= 0) {
                        result.success(null)
                    } else {
                        Thread {
                            // Неперехваченная ошибка в этом потоке (в том числе
                            // `Error` вроде `NoClassDefFoundError`) убила бы
                            // процесс: зонд не должен ронять приложение.
                            val probeResult = try {
                                PhysicalNetworkProbe.probeTcp(
                                    applicationContext,
                                    host,
                                    port,
                                    timeoutMs,
                                )
                            } catch (_: Throwable) {
                                null
                            }
                            runOnUiThread { result.success(probeResult) }
                        }.start()
                    }
                }

                "isUnderlyingCaptivePortal" -> {
                    result.success(
                        try {
                            PhysicalNetworkProbe.isCaptivePortal(applicationContext)
                        } catch (_: Throwable) {
                            false
                        },
                    )
                }

                "getPhysicalInternetState" -> {
                    result.success(
                        try {
                            PhysicalNetworkProbe.systemInternetState(applicationContext)
                        } catch (_: Throwable) {
                            null
                        },
                    )
                }

                "disconnect" -> {
                    if (!FetuVpnService.isServiceOrTunnelActive()) {
                        FetuVpnService.notifyDisconnectedIfIdle()
                        result.success(null)
                    } else if (dispatchToService(FetuVpnService.ACTION_DISCONNECT, null)) {
                        result.success(null)
                    } else {
                        result.error("DISPATCH_FAILED", "VPN service is unreachable", null)
                    }
                }

                "getStatus" -> result.success(FetuVpnService.currentStatus)

                "getMetrics" -> result.success(FetuVpnService.currentMetricsMap())

                "updateNotificationSession" -> {
                    val session = (call.arguments as? Map<*, *>)?.get("session") as? String
                    if (session.isNullOrBlank()) {
                        result.error("INVALID_ARGUMENT", "Session payload is required", null)
                    } else {
                        FetuVpnService.pendingSessionJson = session
                        if (FetuVpnService.currentStatus != "disconnected") {
                            dispatchToService(FetuVpnService.ACTION_UPDATE_SESSION, null, session)
                        }
                        result.success(null)
                    }
                }

                // Фоновая живучесть (Xiaomi/Huawei/Samsung и энергосбережение).
                "requestIgnoreBatteryOptimizations" -> {
                    promptQueue.requestBatteryOptimization(
                        launch = {
                            if (isFinishing || isDestroyed) {
                                false
                            } else {
                                BackgroundSettingsHelper.requestIgnoreBatteryOptimizations(this)
                            }
                        },
                        deliver = { shown -> result.success(shown) },
                    )
                }

                "isIgnoringBatteryOptimizations" -> {
                    result.success(BackgroundSettingsHelper.isIgnoringBatteryOptimizations(this))
                }

                "openAppBatterySettings" -> {
                    result.success(BackgroundSettingsHelper.openAppBatterySettings(this))
                }

                "hasVendorAutostartSettings" -> {
                    result.success(BackgroundSettingsHelper.hasVendorAutostartSettings(this))
                }

                "openVendorAutostartSettings" -> {
                    BackgroundSettingsHelper.openVendorAutostartSettings(this)
                    result.success(null)
                }

                else -> result.notImplemented()
            }
        }
    }

    /**
     * Reload допустим, пока сервис жив (connected/connecting/error), в том
     * числе после сбоя ядра — сервис восстанавливается через ACTION_RELOAD.
     */
    private fun handleReload(
        config: String,
        core: String?,
        killSwitch: Boolean?,
        includePackages: List<String> = emptyList(),
        excludePackages: List<String> = emptyList(),
        result: MethodChannel.Result,
    ) {
        expireStalePendingResults()
        if (pendingReloadResult != null) {
            result.error("RELOAD_IN_PROGRESS", "Another reload is already running", null)
            return
        }
        if (!FetuVpnService.isServiceOrTunnelActive()) {
            result.error("NOT_RUNNING", "VPN service is not running", null)
            return
        }
        val dispatched = dispatchToService(
            action = FetuVpnService.ACTION_RELOAD,
            config = config,
            killSwitch = killSwitch,
            core = core,
            includePackages = includePackages,
            excludePackages = excludePackages,
        )
        if (dispatched) {
            pendingReloadResult = result
            pendingReloadAt = SystemClock.elapsedRealtime()
        } else {
            result.error("DISPATCH_FAILED", "VPN service is unreachable", null)
        }
    }

    private fun resolvePendingReload(success: Boolean, error: String?) {
        val pending = pendingReloadResult ?: return
        pendingReloadResult = null
        if (success) {
            pending.success(null)
        } else {
            pending.error("RELOAD_FAILED", error ?: "live reload failed", null)
        }
    }

    /**
     * Доступно ли выбранное ядро в этой сборке: sing-box — всегда (libbox.aar),
     * shoes — если `libshoes.so` есть под архитектуру устройства и загрузилась.
     */
    private fun isCoreAvailable(core: String?): Boolean = TunnelCores.isAvailable(core)

    private fun handleRequestPermission(result: MethodChannel.Result) {
        expireStalePendingResults()
        val prepareIntent = VpnService.prepare(this)
        if (prepareIntent == null) {
            result.success(true)
            return
        }
        if (pendingPermissionResult != null || pendingConnectResult != null) {
            result.error("PERMISSION_IN_PROGRESS", "VPN permission dialog already active", null)
            return
        }
        pendingPermissionResult = result
        pendingPermissionAt = SystemClock.elapsedRealtime()
        promptQueue.onVpnPromptChanged(true)
        @Suppress("DEPRECATION")
        startActivityForResult(prepareIntent, REQUEST_VPN_PERMISSION)
    }

    private fun handleConnect(
        config: String,
        result: MethodChannel.Result,
        includePackages: List<String> = emptyList(),
        excludePackages: List<String> = emptyList(),
    ) {
        val core = pendingConnectCore ?: TunnelEngine.CORE_SING_BOX
        if (!TunnelCores.isAvailable(core)) {
            result.error("VPN_CORE_UNAVAILABLE", "selected tunnel core is unavailable", null)
            return
        }
        expireStalePendingResults()
        val prepareIntent = VpnService.prepare(this)
        if (prepareIntent == null) {
            dispatchToService(
                FetuVpnService.ACTION_CONNECT,
                config,
                core = core,
                includePackages = includePackages,
                excludePackages = excludePackages,
            )
            pendingConnectCore = null
            result.success(null)
            return
        }
        if (pendingPermissionResult != null || pendingConnectResult != null) {
            result.error("PERMISSION_IN_PROGRESS", "VPN permission dialog already active", null)
            return
        }
        pendingConnectConfig = config
        pendingConnectInclude = includePackages
        pendingConnectExclude = excludePackages
        pendingConnectResult = result
        pendingConnectAt = SystemClock.elapsedRealtime()
        promptQueue.onVpnPromptChanged(true)
        @Suppress("DEPRECATION")
        startActivityForResult(prepareIntent, REQUEST_VPN_PERMISSION)
    }

    /**
     * Закрывает устаревшие отложенные ответы ошибкой.
     *
     * Если результат системного диалога VPN потерян (активити пересоздано,
     * диалог смыт системой), отложенные `Result` копились бы вечно и каждый
     * следующий connect падал бы с PERMISSION_IN_PROGRESS — VPN «не
     * запускается в любом режиме» до перезапуска приложения. Устаревшие
     * ответы (старше [PENDING_RESULT_TTL_MS]) получают честную ошибку.
     */
    private fun expireStalePendingResults() {
        val now = SystemClock.elapsedRealtime()
        if (pendingConnectResult != null && now - pendingConnectAt > PENDING_RESULT_TTL_MS) {
            pendingConnectResult?.error(
                "PERMISSION_TIMEOUT",
                "VPN permission dialog result was lost",
                null,
            )
            pendingConnectResult = null
            pendingConnectConfig = null
            pendingConnectInclude = emptyList()
            pendingConnectExclude = emptyList()
        }
        if (pendingPermissionResult != null && now - pendingPermissionAt > PENDING_RESULT_TTL_MS) {
            pendingPermissionResult?.error(
                "PERMISSION_TIMEOUT",
                "VPN permission dialog result was lost",
                null,
            )
            pendingPermissionResult = null
        }
        if (pendingReloadResult != null && now - pendingReloadAt > PENDING_RESULT_TTL_MS) {
            pendingReloadResult?.error(
                "RELOAD_TIMEOUT",
                "VPN live reload timed out",
                null,
            )
            pendingReloadResult = null
        }
        promptQueue.onVpnPromptChanged(pendingPermissionResult != null || pendingConnectResult != null)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == REQUEST_VPN_PERMISSION) {
            val granted = resultCode == Activity.RESULT_OK
            promptQueue.onVpnPromptChanged(false)

            pendingPermissionResult?.let { res ->
                pendingPermissionResult = null
                res.success(granted)
            }

            pendingConnectResult?.let { res ->
                val config = pendingConnectConfig
                val core = pendingConnectCore ?: TunnelEngine.CORE_SING_BOX
                val includePackages = pendingConnectInclude
                val excludePackages = pendingConnectExclude
                pendingConnectResult = null
                pendingConnectConfig = null
                pendingConnectCore = null
                pendingConnectInclude = emptyList()
                pendingConnectExclude = emptyList()
                if (granted && !config.isNullOrBlank()) {
                    dispatchToService(
                        FetuVpnService.ACTION_CONNECT,
                        config,
                        core = core,
                        includePackages = includePackages,
                        excludePackages = excludePackages,
                    )
                    res.success(null)
                } else {
                    res.error("VPN_PERMISSION_DENIED", "User denied VPN permission", null)
                }
            }
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (requestCode == NotificationPermission.REQUEST_CODE) {
            promptQueue.onNotificationPromptFinished()
        }
        if (shell.onRequestPermissionsResult(requestCode, grantResults)) return
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    /** Возвращает успех доставки интента сервису. */
    private fun dispatchToService(
        action: String,
        config: String?,
        session: String? = null,
        live: String? = null,
        killSwitch: Boolean? = null,
        core: String? = null,
        includePackages: List<String> = emptyList(),
        excludePackages: List<String> = emptyList(),
    ): Boolean {
        // Без разрешения на уведомления шторка VPN остаётся пустой (Android 13+).
        // Просим его после согласия на VPN, когда системный диалог уже закрыт,
        // и фиксируем окно в очереди, чтобы батарея не перекрыла запрос уведомлений.
        if (action == FetuVpnService.ACTION_CONNECT &&
            NotificationPermission.requestIfNeeded(this)
        ) {
            promptQueue.onNotificationPromptStarted()
        }
        return try {
            val intent = Intent(this, FetuVpnService::class.java).apply {
                this.action = action
                if (config != null) {
                    // L-2: большой конфиг не кладём в Binder-extra (TransactionTooLargeException),
                    // а передаём через зашифрованное staging-хранилище. Списки пакетов
                    // невелики — идут обычными extras.
                    if (FetuVpnSupport.shouldStageConfig(config) &&
                        TunnelConfigVault.staging(applicationContext).save(config, null)
                    ) {
                        putExtra(FetuVpnService.EXTRA_CONFIG_STAGED, true)
                    } else {
                        putExtra(FetuVpnService.EXTRA_CONFIG, config)
                    }
                }
                if (session != null) {
                    putExtra(FetuVpnService.EXTRA_SESSION, session)
                }
                if (live != null) {
                    putExtra(FetuVpnService.EXTRA_LIVE, live)
                }
                if (killSwitch != null) {
                    putExtra(FetuVpnService.EXTRA_KILL_SWITCH, killSwitch)
                }
                if (core != null) {
                    putExtra(FetuVpnService.EXTRA_CORE, core)
                }
                if (includePackages.isNotEmpty()) {
                    putStringArrayListExtra(FetuVpnService.EXTRA_TUN_INCLUDE, ArrayList(includePackages))
                }
                if (excludePackages.isNotEmpty()) {
                    putStringArrayListExtra(FetuVpnService.EXTRA_TUN_EXCLUDE, ArrayList(excludePackages))
                }
            }
            val needsForeground = (action == FetuVpnService.ACTION_CONNECT ||
                action == FetuVpnService.ACTION_ENTER_KILL_SWITCH_HOLD) &&
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.O
            if (needsForeground) {
                startForegroundService(intent)
            } else {
                startService(intent)
            }
            true
        } catch (e: Exception) {
            Log.e(TAG, "Failed to dispatch action $action to FetuVpnService: ${e.javaClass.simpleName}")
            false
        }
    }

    private fun clearPendingResults() {
        listOf(pendingPermissionResult, pendingConnectResult, pendingReloadResult)
            .filterNotNull()
            .forEach { pending ->
                runCatching {
                    pending.error("ACTIVITY_DESTROYED", "Activity destroyed before result", null)
                }
            }
        pendingPermissionResult = null
        pendingConnectResult = null
        pendingConnectConfig = null
        pendingConnectInclude = emptyList()
        pendingConnectExclude = emptyList()
        pendingReloadResult = null
        promptQueue.clear()
    }

    /** Читает аргумент метод-канала как список строк (битые значения отбрасываются). */
    private fun stringListArgument(args: Map<*, *>?, key: String): List<String> {
        val raw = args?.get(key) as? List<*> ?: return emptyList()
        return raw.mapNotNull { it as? String }.filter { it.isNotBlank() }
    }

    override fun onDestroy() {
        clearPendingResults()
        if (channel != null) {
            if (FetuVpnService.onStatusChanged === statusCallback) {
                FetuVpnService.onStatusChanged = null
            }
            if (FetuVpnService.onMetricsUpdated === metricsCallback) {
                FetuVpnService.onMetricsUpdated = null
            }
            if (FetuVpnService.onError === errorCallback) {
                FetuVpnService.onError = null
            }
            if (FetuVpnService.onReloadResult === reloadCallback) {
                FetuVpnService.onReloadResult = null
            }
            statusCallback = null
            metricsCallback = null
            errorCallback = null
            reloadCallback = null
            channel = null
            shell.detach()
            // Переключаем чипы протоколов в уведомлении на Activity-фолбэк,
            // так как живой движок Flutter больше не привязан.
            if (FetuVpnService.currentStatus == "connected" ||
                FetuVpnService.currentStatus == "connecting"
            ) {
                dispatchToService(FetuVpnService.ACTION_UPDATE_SESSION, null)
            }
        }
        super.onDestroy()
    }

    private companion object {
        const val TAG = "MainActivity"
        const val CHANNEL = "com.fetu.app/method_channel"
        const val BACKGROUND_METRICS_MS = 5_000L
        const val REQUEST_VPN_PERMISSION = 4101

        /** Отложенный ответ диалога VPN живёт не дольше минуты. */
        const val PENDING_RESULT_TTL_MS = 60_000L
    }
}
