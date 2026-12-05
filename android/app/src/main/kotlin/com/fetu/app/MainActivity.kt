package com.fetu.app

import android.app.Activity
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.VpnService
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import com.fetu.app.notification.NotificationPermission
import io.nekohasekai.libbox.Libbox

/** Связывает Flutter Platform Channel с нативным VPN-сервисом libbox. */
class MainActivity : FlutterActivity() {

    private var channel: MethodChannel? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingConnectConfig: String? = null
    private var pendingConnectResult: MethodChannel.Result? = null

    /** Момент выдачи отложенных ответов (`elapsedRealtime`), для авто-очистки. */
    private var pendingPermissionAt = 0L
    private var pendingConnectAt = 0L

    /**
     * Отложенный ответ `reloadConfig`: закрывается только когда нативный слой
     * реально применил (или отверг) конфиг — Dart-откат срабатывает по факту.
     */
    private var pendingReloadResult: MethodChannel.Result? = null

    /** Канал «оболочки»: быстрые действия, уведомления, плитка (Android-специфика). */
    private val shell = ShellChannelHandler(this) { live ->
        dispatchToService(FetuVpnService.ACTION_UPDATE_SESSION, null, null, live)
    }

    private var resumed = false
    private var lastMetricsPushAt = 0L

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        FetuVpnService.appContext = applicationContext
        shell.handleIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        shell.handleIntent(intent)
    }

    override fun onResume() {
        super.onResume()
        resumed = true
    }

    override fun onPause() {
        resumed = false
        super.onPause()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        FetuVpnService.ensureLibboxSetup(applicationContext)

        val methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        channel = methodChannel

        FetuVpnService.onStatusChanged = { status ->
            runOnUiThread {
                channel?.invokeMethod("onStatusChanged", status)
            }
        }
        FetuVpnService.onMetricsUpdated = { metrics ->
            // В фоне метрики нужны Flutter редко: шторку рисует сервис сам.
            val now = SystemClock.elapsedRealtime()
            if (resumed || now - lastMetricsPushAt >= BACKGROUND_METRICS_MS) {
                lastMetricsPushAt = now
                runOnUiThread {
                    channel?.invokeMethod("onMetricsUpdated", metrics)
                }
            }
        }
        FetuVpnService.onError = { error ->
            runOnUiThread {
                channel?.invokeMethod("onError", error)
            }
        }
        FetuVpnService.onReloadResult = { success, error ->
            runOnUiThread { resolvePendingReload(success, error) }
        }

        shell.attach(flutterEngine)

        methodChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "isVpnAvailable" -> result.success(isLibboxLoaded())

                "requestVpnPermission" -> handleRequestPermission(result)

                "connect" -> {
                    val config = (call.arguments as? Map<*, *>)?.get("config") as? String
                    if (config.isNullOrBlank()) {
                        result.error("INVALID_ARGUMENT", "VPN configuration is required", null)
                    } else {
                        handleConnect(config, result)
                    }
                }

                "reloadConfig" -> {
                    val config = (call.arguments as? Map<*, *>)?.get("config") as? String
                    if (config.isNullOrBlank()) {
                        result.error("INVALID_ARGUMENT", "VPN configuration is required", null)
                    } else {
                        handleReload(config, result)
                    }
                }

                "disconnect" -> {
                    dispatchToService(FetuVpnService.ACTION_DISCONNECT, null)
                    result.success(null)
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
                    result.success(requestIgnoreBatteryOptimizations())
                }

                "isIgnoringBatteryOptimizations" -> {
                    result.success(isIgnoringBatteryOptimizations())
                }

                "openVendorAutostartSettings" -> {
                    openVendorAutostartSettings()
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
    private fun handleReload(config: String, result: MethodChannel.Result) {
        if (pendingReloadResult != null) {
            result.error("RELOAD_IN_PROGRESS", "Another reload is already running", null)
            return
        }
        val status = FetuVpnService.currentStatus
        if (status == "disconnected") {
            result.error("NOT_RUNNING", "VPN service is not running", null)
            return
        }
        val dispatched = dispatchToService(FetuVpnService.ACTION_RELOAD, config)
        if (dispatched) {
            pendingReloadResult = result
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

    private fun isLibboxLoaded(): Boolean {
        return try {
            Libbox.touch()
            true
        } catch (_: Throwable) {
            false
        }
    }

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
        @Suppress("DEPRECATION")
        startActivityForResult(prepareIntent, REQUEST_VPN_PERMISSION)
    }

    private fun handleConnect(config: String, result: MethodChannel.Result) {
        if (!isLibboxLoaded()) {
            result.error("VPN_CORE_UNAVAILABLE", "libbox native library is unavailable", null)
            return
        }
        expireStalePendingResults()
        val prepareIntent = VpnService.prepare(this)
        if (prepareIntent == null) {
            dispatchToService(FetuVpnService.ACTION_CONNECT, config)
            result.success(null)
            return
        }
        if (pendingPermissionResult != null || pendingConnectResult != null) {
            result.error("PERMISSION_IN_PROGRESS", "VPN permission dialog already active", null)
            return
        }
        pendingConnectConfig = config
        pendingConnectResult = result
        pendingConnectAt = SystemClock.elapsedRealtime()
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
        }
        if (pendingPermissionResult != null && now - pendingPermissionAt > PENDING_RESULT_TTL_MS) {
            pendingPermissionResult?.error(
                "PERMISSION_TIMEOUT",
                "VPN permission dialog result was lost",
                null,
            )
            pendingPermissionResult = null
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == REQUEST_VPN_PERMISSION) {
            val granted = resultCode == Activity.RESULT_OK

            pendingPermissionResult?.let { res ->
                pendingPermissionResult = null
                res.success(granted)
            }

            pendingConnectResult?.let { res ->
                val config = pendingConnectConfig
                pendingConnectResult = null
                pendingConnectConfig = null
                if (granted && !config.isNullOrBlank()) {
                    dispatchToService(FetuVpnService.ACTION_CONNECT, config)
                    res.success(null)
                } else {
                    res.error("VPN_PERMISSION_DENIED", "User denied VPN permission", null)
                }
            }
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    /** Возвращает успех доставки интента сервису. */
    private fun dispatchToService(
        action: String,
        config: String?,
        session: String? = null,
        live: String? = null,
    ): Boolean {
        // Без разрешения на уведомления шторка VPN остаётся пустой (Android 13+).
        // Просим его после согласия на VPN, когда системный диалог уже закрыт.
        if (action == FetuVpnService.ACTION_CONNECT) {
            NotificationPermission.requestIfNeeded(this)
        }
        return try {
            val intent = Intent(this, FetuVpnService::class.java).apply {
                this.action = action
                if (config != null) {
                    putExtra(FetuVpnService.EXTRA_CONFIG, config)
                }
                if (session != null) {
                    putExtra(FetuVpnService.EXTRA_SESSION, session)
                }
                if (live != null) {
                    putExtra(FetuVpnService.EXTRA_LIVE, live)
                }
            }
            if (action == FetuVpnService.ACTION_CONNECT && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                startForegroundService(intent)
            } else {
                startService(intent)
            }
            true
        } catch (e: Exception) {
            Log.e(TAG, "Failed to dispatch action $action to FetuVpnService: ${e.message}", e)
            false
        }
    }

    /**
     * Просит систему исключить приложение из агрессивного энергосбережения —
     * иначе на Xiaomi/Huawei/Samsung фоновый VPN-сервис убивается «оптимизатором».
     *
     * Returns: true, если диалог показан или исключение уже выдано.
     */
    private fun requestIgnoreBatteryOptimizations(): Boolean {
        val powerManager = getSystemService(Context.POWER_SERVICE) as? PowerManager
        if (powerManager?.isIgnoringBatteryOptimizations(packageName) == true) {
            return true
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return false
        return try {
            val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
            intent.data = Uri.parse("package:$packageName")
            startActivity(intent)
            true
        } catch (e: Exception) {
            Log.w(TAG, "Battery optimization dialog unavailable: ${e.javaClass.simpleName}")
            openBatteryOptimizationSettings()
        }
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        val powerManager = getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return false
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            powerManager.isIgnoringBatteryOptimizations(packageName)
        } else {
            true
        }
    }

    /** Открывает общий список приложений с настройкой оптимизации батареи. */
    private fun openBatteryOptimizationSettings(): Boolean {
        return try {
            startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
            true
        } catch (e: Exception) {
            Log.w(TAG, "Battery settings unavailable: ${e.javaClass.simpleName}")
            false
        }
    }

    /**
     * Открывает вендорские настройки автозапуска (MIUI/Huawei/One UI),
     * чтобы пользователь вручную разрешил приложению жить в фоне.
     */
    private fun openVendorAutostartSettings() {
        val candidates = listOf(
            // Xiaomi MIUI: «Автозапуск».
            ComponentName(
                "com.miui.securitycenter",
                "com.miui.permcenter.autostart.AutoStartManagementActivity",
            ),
            // Huawei EMUI: «Protected apps».
            ComponentName(
                "com.huawei.systemmanager",
                "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity",
            ),
            // Samsung One UI: управление энергосбережением приложения.
            ComponentName(
                "com.samsung.android.lool",
                "com.samsung.android.sm.battery.ui.BatteryActivity",
            ),
        )
        for (component in candidates) {
            val intent = Intent().setComponent(component)
            try {
                startActivity(intent)
                return
            } catch (_: Exception) {
                // Вендорская активность не найдена — пробуем следующую.
            }
        }
        // Фолбэк: карточка приложения в системных настройках.
        try {
            startActivity(
                Intent(
                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    Uri.parse("package:$packageName"),
                ),
            )
        } catch (e: Exception) {
            Log.w(TAG, "Vendor autostart settings unavailable: ${e.javaClass.simpleName}")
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
        pendingReloadResult = null
    }

    override fun onDestroy() {
        clearPendingResults()
        if (channel != null) {
            FetuVpnService.onStatusChanged = null
            FetuVpnService.onMetricsUpdated = null
            FetuVpnService.onError = null
            FetuVpnService.onReloadResult = null
            channel = null
            shell.detach()
            // Переключаем чипы протоколов в уведомлении на Activity-фолбэк,
            // так как живой движок Flutter больше не привязан.
            if (FetuVpnService.currentStatus != "disconnected") {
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
