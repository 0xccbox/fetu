package com.fetu.app

import android.app.Activity
import android.content.ClipData
import android.content.ClipDescription
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.net.VpnService
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PersistableBundle
import android.os.SystemClock
import android.provider.Settings
import android.util.Log
import android.view.MotionEvent
import android.view.WindowManager
import java.security.KeyStore
import java.security.MessageDigest
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import com.fetu.app.notification.NotificationPermission
import com.fetu.app.tunnel.singbox.SingBoxCore
import com.fetu.app.tunnel.singbox.SingBoxEngineFactory

/** Связывает Flutter Platform Channel с нативным VPN-сервисом sing-box. */
open class MainActivity : FlutterFragmentActivity() {

    /** Скрытый хост быстрого действия: окно не показывается на экране. */
    internal open val silentQuickHost: Boolean get() = false

    private var channel: MethodChannel? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private data class ConnectRequest(
        val config: String,
        val killSwitch: Boolean?,
    )

    private var pendingConnect: ConnectRequest? = null
    private var pendingConnectResult: MethodChannel.Result? = null
    private var pendingFileResult: MethodChannel.Result? = null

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
    private var reloadCallback: ((Boolean, String?, String?, Boolean) -> Unit)? = null
    private var pendingReloadId: String? = null
    private var physicalNetworkCallback: ((String, Map<String, Any>) -> Unit)? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private val killSwitchTimeouts = mutableMapOf<String, Runnable>()

    /** Канал «оболочки»: быстрые действия, уведомления, плитка (Android-специфика). */
    private val shell = ShellChannelHandler(this) { live ->
        dispatchToService(FetuVpnService.ACTION_UPDATE_SESSION, null, null, live)
    }

    /** Системная проверка отпечатка и блокировки экрана устройства. */
    private val biometricAuth = BiometricAuthHelper(this) { silentQuickHost }

    private var resumed = false
    private var sensitiveContent = false
    private var suppressTouchGesture = false
    private var lastMetricsPushAt = 0L
    private val promptQueue = SystemPromptQueue()

    override fun onCreate(savedInstanceState: Bundle?) {
        val incoming = intent
        val quick = QuickActions.consumeFrom(incoming)
        setIntent(Intent(Intent.ACTION_MAIN))
        super.onCreate(savedInstanceState)
        if (silentQuickHost) hideSilentWindow()
        FetuVpnService.appContext = applicationContext
        deliverLaunch(incoming, quick)
    }

    override fun onNewIntent(intent: Intent) {
        val quick = QuickActions.consumeFrom(intent)
        // The exported activity accepts links, but Flutter must not interpret caller extras.
        super.onNewIntent(Intent(Intent.ACTION_MAIN))
        deliverLaunch(intent, quick)
    }

    /** Делает окно скрытого хоста невидимым и не перехватывающим касания. */
    private fun hideSilentWindow() {
        window.setBackgroundDrawable(android.graphics.drawable.ColorDrawable(android.graphics.Color.TRANSPARENT))
        val attrs = window.attributes
        attrs.alpha = 0f
        window.attributes = attrs
        window.addFlags(WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE)
    }

    private fun deliverLaunch(incoming: Intent?, quick: String?) {
        if (quick != null) {
            shell.handleQuickAction(quick)
        } else {
            shell.handleDeepLink(incoming)
        }
    }

    override fun dispatchTouchEvent(event: MotionEvent): Boolean {
        if (event.actionMasked == MotionEvent.ACTION_DOWN) suppressTouchGesture = false
        val obscuredFlags = MotionEvent.FLAG_WINDOW_IS_OBSCURED or
            (if (sensitiveContent) MotionEvent.FLAG_WINDOW_IS_PARTIALLY_OBSCURED else 0)
        if (event.flags and obscuredFlags != 0 && !suppressTouchGesture) {
            suppressTouchGesture = true
            if (event.actionMasked != MotionEvent.ACTION_DOWN) {
                val cancel = MotionEvent.obtain(event)
                try {
                    cancel.action = MotionEvent.ACTION_CANCEL
                    super.dispatchTouchEvent(cancel)
                } finally {
                    cancel.recycle()
                }
            }
        }
        return suppressTouchGesture || super.dispatchTouchEvent(event)
    }

    private fun setSensitiveContent(enabled: Boolean) {
        sensitiveContent = enabled
        val flag = WindowManager.LayoutParams.FLAG_SECURE
        if (enabled) window.addFlags(flag) else window.clearFlags(flag)
    }

    /** Читает выбранный пользователем файл подписки (не больше 512 КиБ). */
    private fun readPickedSubscriptionFile(uri: android.net.Uri): String? {
        return try {
            contentResolver.openInputStream(uri)?.use { input ->
                val out = java.io.ByteArrayOutputStream()
                val buffer = ByteArray(8192)
                var total = 0
                while (true) {
                    val read = input.read(buffer)
                    if (read < 0) break
                    total += read
                    if (total > 512 * 1024) return null
                    out.write(buffer, 0, read)
                }
                out.toString(Charsets.UTF_8.name()).removePrefix("\uFEFF")
            }
        } catch (_: Exception) {
            null
        }
    }

    /** SHA-256 отпечаток сертификата подписи установленного APK. */
    private fun signingCertificateSha256(): String? {
        return try {
            val pm = packageManager
            val signatures = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                pm.getPackageInfo(packageName, PackageManager.GET_SIGNING_CERTIFICATES)
                    .signingInfo?.apkContentsSigners
            } else {
                @Suppress("DEPRECATION")
                pm.getPackageInfo(packageName, PackageManager.GET_SIGNATURES).signatures
            }
            val signature = signatures?.firstOrNull() ?: return null
            MessageDigest.getInstance("SHA-256")
                .digest(signature.toByteArray())
                .joinToString(":") { byte ->
                    (byte.toInt() and 0xFF).toString(16).padStart(2, '0').uppercase()
                }
        } catch (_: Exception) {
            null
        }
    }

    private fun copySensitiveText(text: String) {
        val clip = ClipData.newPlainText(null, text)
        clip.description.extras = PersistableBundle().apply {
            putBoolean(ClipDescription.EXTRA_IS_SENSITIVE, true)
        }
        val clipboard = checkNotNull(getSystemService(ClipboardManager::class.java))
        clipboard.setPrimaryClip(clip)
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
        val onReload: (Boolean, String?, String?, Boolean) -> Unit = { success, error, id, restored ->
            runOnUiThread { resolvePendingReload(success, error, id, restored) }
        }
        val onPhysicalNet: (String, Map<String, Any>) -> Unit = { _, payload ->
            runOnUiThread {
                channel?.invokeMethod("onPhysicalNetworkChanged", payload)
            }
        }
        statusCallback = onStatus
        metricsCallback = onMetrics
        errorCallback = onErr
        reloadCallback = onReload
        physicalNetworkCallback = onPhysicalNet
        FetuVpnService.onStatusChanged = onStatus
        FetuVpnService.onMetricsUpdated = onMetrics
        FetuVpnService.onError = onErr
        FetuVpnService.onReloadResult = onReload
        FetuVpnService.onPhysicalNetworkChanged = onPhysicalNet
        FetuVpnService.publishCurrentPhysicalMonitorState()

        shell.attach(flutterEngine)
        biometricAuth.attach(flutterEngine)

        methodChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "isVpnAvailable" -> answerOffUiThread(result) { SingBoxCore.isLoaded() }

                "copySensitiveText" -> {
                    val text = call.arguments as? String
                    if (text == null) {
                        result.error("INVALID_ARGUMENT", "Text is required", null)
                    } else {
                        copySensitiveText(text)
                        result.success(null)
                    }
                }

                "setSensitiveContent" -> {
                    setSensitiveContent(call.arguments == true)
                    result.success(null)
                }

                "getSigningCertificateSha256" -> result.success(signingCertificateSha256())

                "pickSubscriptionFile" -> {
                    if (pendingFileResult != null) {
                        result.error("BUSY", "File picker is already open", null)
                    } else {
                        val picker = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                        }
                        pendingFileResult = result
                        try {
                            startActivityForResult(picker, REQUEST_PICK_SUBSCRIPTION)
                        } catch (_: Exception) {
                            pendingFileResult = null
                            result.error("PICK_FAILED", "Cannot open file picker", null)
                        }
                    }
                }

                "resetSecureStorage" -> answerOffUiThread(result) {
                    resetSecureStorage()
                }

                "requestVpnPermission" -> handleRequestPermission(result)

                "connect" -> {
                    val args = call.arguments as? Map<*, *>
                    val config = args?.get("config") as? String
                    val killSwitch = args?.get("killSwitch") as? Boolean
                    if (config.isNullOrBlank()) {
                        result.error("INVALID_ARGUMENT", "VPN configuration is required", null)
                    } else if (!SingBoxCore.isLoaded()) {
                        result.error("VPN_CORE_UNAVAILABLE", "sing-box library is unavailable", null)
                    } else {
                        handleConnect(
                            ConnectRequest(config, killSwitch),
                            result,
                        )
                    }
                }

                "reloadConfig" -> {
                    val args = call.arguments as? Map<*, *>
                    val config = args?.get("config") as? String
                    val killSwitch = args?.get("killSwitch") as? Boolean
                    if (config.isNullOrBlank()) {
                        result.error("INVALID_ARGUMENT", "VPN configuration is required", null)
                    } else if (!SingBoxCore.isLoaded()) {
                        result.error("VPN_CORE_UNAVAILABLE", "sing-box library is unavailable", null)
                    } else {
                        handleReload(config, killSwitch, result)
                    }
                }

                "setKillSwitch" -> {
                    val enabled = (call.arguments as? Map<*, *>)?.get("enabled") as? Boolean
                    when (enabled) {
                        true -> requestKillSwitch(KillSwitchRequests.Operation.ENABLE, result)
                        false -> requestKillSwitch(KillSwitchRequests.Operation.DISABLE, result)
                        null -> result.success(false)
                    }
                }

                "enterKillSwitchHold" -> requestKillSwitch(KillSwitchRequests.Operation.HOLD, result)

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

                "getNativeLibraryDir" -> {
                    result.success(applicationInfo.nativeLibraryDir)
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

                "probeTlsBypass" -> {
                    val args = call.arguments as? Map<*, *>
                    val host = args?.get("host") as? String
                    val port = (args?.get("port") as? Number)?.toInt() ?: 0
                    val sni = args?.get("sni") as? String
                    val timeoutMs = (args?.get("timeoutMs") as? Number)?.toInt() ?: 2000
                    if (host.isNullOrBlank() || port <= 0 || sni.isNullOrBlank()) {
                        result.success(null)
                    } else {
                        Thread {
                            val probeResult = try {
                                PhysicalNetworkProbe.probeTls(
                                    applicationContext,
                                    host,
                                    port,
                                    sni,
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

                "getPhysicalNetworkSnapshot" ->
                    result.success(FetuVpnService.physicalStateForChannel())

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

                // Flutter сам проверяет трафик после поднятия TUN. Пока проверка
                // идёт, системные поверхности показывают «Подключение…», а не
                // «VPN активен»: иначе шторка обещает защиту раньше приложения.
                "setTrafficVerificationPending" -> {
                    val pending =
                        (call.arguments as? Map<*, *>)?.get("pending") as? Boolean ?: false
                    FetuVpnService.setTrafficVerificationPending(pending)
                    result.success(null)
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
        killSwitch: Boolean?,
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
        val reloadId = java.util.UUID.randomUUID().toString()
        val dispatched = dispatchToService(
            action = FetuVpnService.ACTION_RELOAD,
            config = config,
            killSwitch = killSwitch,
            reloadId = reloadId,
        )
        if (dispatched) {
            pendingReloadResult = result
            pendingReloadAt = SystemClock.elapsedRealtime()
            pendingReloadId = reloadId
        } else {
            result.error("DISPATCH_FAILED", "VPN service is unreachable", null)
        }
    }

    private fun resolvePendingReload(
        success: Boolean,
        error: String?,
        reloadId: String?,
        restored: Boolean,
    ) {
        val pending = pendingReloadResult ?: return
        // Игнорируем запоздалый ответ от уже истёкшего по таймауту reload,
        // если он адресован другому поколению запроса.
        if (pendingReloadId != null && reloadId != pendingReloadId) return
        pendingReloadResult = null
        pendingReloadId = null
        if (success) {
            pending.success(null)
        } else {
            val code = if (restored) "RELOAD_RESTORED" else "RELOAD_FAILED"
            pending.error(code, error ?: "live reload failed", null)
        }
    }

    /**
     * Отвечает на запрос из фонового потока.
     *
     * Проверка ядра подгружает нативную библиотеку (десятки мегабайт), а делать
     * это на UI-потоке нельзя: холодный старт приложения встал бы на это время.
     */
    private fun answerOffUiThread(result: MethodChannel.Result, block: () -> Boolean) {
        Thread {
            val value = block()
            runOnUiThread { result.success(value) }
        }.start()
    }

    /**
     * Стирает файлы flutter_secure_storage и повреждённые ключи Keystore,
     * чтобы приложение могло заново создать защищённое хранилище.
     */
    private fun resetSecureStorage(): Boolean = runCatching {
        val cleared = getSharedPreferences(SECURE_STORAGE_PREFS, Context.MODE_PRIVATE)
            .edit().clear().commit()
        getSharedPreferences(SECURE_STORAGE_KEY_PREFS, Context.MODE_PRIVATE)
            .edit().clear().commit()
        val keyStore = KeyStore.getInstance(ANDROID_KEYSTORE).apply { load(null) }
        val aliases = listOf(
            SECURE_STORAGE_MASTER_KEY_ALIAS,
            packageName + ".FlutterSecureStoragePluginKey",
        )
        for (alias in aliases) {
            runCatching { if (keyStore.containsAlias(alias)) keyStore.deleteEntry(alias) }
        }
        cleared
    }.getOrDefault(false)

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

    private fun handleConnect(request: ConnectRequest, result: MethodChannel.Result) {
        expireStalePendingResults()
        if (pendingPermissionResult != null || pendingConnectResult != null) {
            result.error("PERMISSION_IN_PROGRESS", "VPN permission dialog already active", null)
            return
        }
        val prepareIntent = VpnService.prepare(this)
        if (prepareIntent == null) {
            dispatchConnect(request, result)
            return
        }
        pendingConnect = request
        pendingConnectResult = result
        pendingConnectAt = SystemClock.elapsedRealtime()
        promptQueue.onVpnPromptChanged(true)
        @Suppress("DEPRECATION")
        startActivityForResult(prepareIntent, REQUEST_VPN_PERMISSION)
    }

    private fun dispatchConnect(request: ConnectRequest, result: MethodChannel.Result) {
        val dispatched = dispatchToService(
            action = FetuVpnService.ACTION_CONNECT,
            config = request.config,
            killSwitch = request.killSwitch,
        )
        if (dispatched) {
            result.success(null)
        } else {
            result.error("DISPATCH_FAILED", "VPN service is unreachable", null)
        }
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
            pendingConnect = null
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
            pendingReloadId = null
        }
        promptQueue.onVpnPromptChanged(pendingPermissionResult != null || pendingConnectResult != null)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (biometricAuth.onActivityResult(requestCode, resultCode)) return
        if (requestCode == REQUEST_PICK_SUBSCRIPTION) {
            val pending = pendingFileResult
            if (pending == null) return
            val uri = data?.data
            if (resultCode != Activity.RESULT_OK || uri == null) {
                pendingFileResult = null
                pending.success(null)
                return
            }
            Thread {
                val text = readPickedSubscriptionFile(uri)
                runOnUiThread {
                    // onDestroy мог уже завершить запрос ошибкой ACTIVITY_DESTROYED;
                    // отвечаем только если это всё ещё тот же ожидающий запрос.
                    if (pendingFileResult === pending) {
                        pendingFileResult = null
                        pending.success(text)
                    }
                }
            }.start()
            return
        }
        if (requestCode == REQUEST_VPN_PERMISSION) {
            val granted = resultCode == Activity.RESULT_OK
            promptQueue.onVpnPromptChanged(false)

            pendingPermissionResult?.let { res ->
                pendingPermissionResult = null
                res.success(granted)
            }

            pendingConnectResult?.let { res ->
                val request = pendingConnect
                pendingConnectResult = null
                pendingConnect = null
                if (granted && request != null) {
                    dispatchConnect(request, res)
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

    private fun requestKillSwitch(operation: KillSwitchRequests.Operation, result: MethodChannel.Result) {
        val requests = FetuVpnService.killSwitchRequests
        val timeouts = killSwitchTimeouts
        val handler = mainHandler
        lateinit var id: String
        id = requests.register(operation) { success ->
            timeouts.remove(id)?.let(handler::removeCallbacks)
            result.success(success)
        }
        val timeout = Runnable { requests.expire(id) }
        timeouts[id] = timeout
        handler.postDelayed(timeout, KillSwitchRequests.TIMEOUT_MS)

        val dispatched = when {
            operation == KillSwitchRequests.Operation.HOLD -> dispatchToService(
                action = FetuVpnService.ACTION_ENTER_KILL_SWITCH_HOLD,
                config = null,
                killSwitchRequest = id,
            )
            !FetuVpnService.isServiceOrTunnelActive() ->
                FetuVpnService.setIdleKillSwitch(applicationContext, id, operation)
            else -> dispatchToService(
                action = FetuVpnService.ACTION_SET_KILL_SWITCH,
                config = null,
                killSwitch = operation == KillSwitchRequests.Operation.ENABLE,
                killSwitchRequest = id,
            )
        }
        if (!dispatched) requests.cancel(id)
    }

    /** Возвращает успех доставки интента сервису. */
    private fun dispatchToService(
        action: String,
        config: String?,
        session: String? = null,
        live: String? = null,
        killSwitch: Boolean? = null,
        killSwitchRequest: String? = null,
        reloadId: String? = null,
    ): Boolean {
        // Без разрешения на уведомления шторка VPN остаётся пустой (Android 13+).
        // Просим его после согласия на VPN, когда системный диалог уже закрыт,
        // и фиксируем окно в очереди, чтобы батарея не перекрыла запрос уведомлений.
        if (action == FetuVpnService.ACTION_CONNECT &&
            NotificationPermission.requestIfNeeded(this)
        ) {
            promptQueue.onNotificationPromptStarted()
        }
        val configTicket = if (config == null) null else TunnelConfigHandoff.stage(config) ?: return false
        return try {
            val intent = Intent(this, FetuVpnService::class.java).apply {
                this.action = action
                if (configTicket != null) {
                    putExtra(FetuVpnService.EXTRA_CONFIG_TICKET, configTicket)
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
                if (killSwitchRequest != null) {
                    putExtra(FetuVpnService.EXTRA_KILL_SWITCH_REQUEST, killSwitchRequest)
                }
                if (reloadId != null) {
                    putExtra(FetuVpnService.EXTRA_RELOAD_ID, reloadId)
                }
            }
            val needsForeground = (action == FetuVpnService.ACTION_CONNECT ||
                action == FetuVpnService.ACTION_ENTER_KILL_SWITCH_HOLD ||
                (action == FetuVpnService.ACTION_SET_KILL_SWITCH && killSwitch == true)) &&
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.O
            val component = if (needsForeground) startForegroundService(intent) else startService(intent)
            if (component == null && configTicket != null) TunnelConfigHandoff.cancel(configTicket)
            component != null
        } catch (e: Exception) {
            if (configTicket != null) TunnelConfigHandoff.cancel(configTicket)
            Log.e(TAG, "Failed to dispatch action $action to FetuVpnService: ${e.javaClass.simpleName}")
            false
        }
    }

    private fun clearPendingResults() {
        val killSwitchIds = killSwitchTimeouts.keys.toList()
        killSwitchTimeouts.values.forEach(mainHandler::removeCallbacks)
        killSwitchTimeouts.clear()
        killSwitchIds.forEach { id ->
            runCatching { FetuVpnService.killSwitchRequests.cancel(id) }
        }
        listOf(
            pendingPermissionResult,
            pendingConnectResult,
            pendingReloadResult,
            pendingFileResult,
        )
            .filterNotNull()
            .forEach { pending ->
                runCatching {
                    pending.error("ACTIVITY_DESTROYED", "Activity destroyed before result", null)
                }
            }
        pendingPermissionResult = null
        pendingConnectResult = null
        pendingConnect = null
        pendingReloadResult = null
        pendingReloadId = null
        pendingFileResult = null
        promptQueue.clear()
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
            if (FetuVpnService.onPhysicalNetworkChanged === physicalNetworkCallback) {
                FetuVpnService.onPhysicalNetworkChanged = null
            }
            statusCallback = null
            metricsCallback = null
            errorCallback = null
            reloadCallback = null
            physicalNetworkCallback = null
            channel = null
            shell.detach()
            biometricAuth.detach()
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
        const val REQUEST_PICK_SUBSCRIPTION = 4102
        const val SECURE_STORAGE_PREFS = "FlutterSecureStorage"
        const val SECURE_STORAGE_KEY_PREFS = "FlutterSecureKeyStorage"
        const val SECURE_STORAGE_MASTER_KEY_ALIAS = "_androidx_security_master_key_"
        const val ANDROID_KEYSTORE = "AndroidKeyStore"

        /** Отложенный ответ диалога VPN живёт не дольше минуты. */
        const val PENDING_RESULT_TTL_MS = 60_000L
    }
}
