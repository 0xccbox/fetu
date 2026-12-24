package com.fetu.app

import android.app.Activity
import android.app.NotificationManager
import android.app.StatusBarManager
import android.app.UiModeManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.telephony.TelephonyManager
import android.util.Log
import com.fetu.app.notification.NotificationPermission
import com.fetu.app.notification.TunnelNotificationFactory
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Канал «оболочки» Android: быстрые действия, живые данные шторки,
 * состояние уведомлений и добавление плитки.
 *
 * Отделён от основного канала туннеля (`MainActivity`), чтобы активность
 * оставалась тонкой. [dispatchLive] отправляет качество канала в сервис,
 * [stepBackground] сворачивает приложение после быстрого действия.
 */
internal class ShellChannelHandler(
    private val activity: Activity,
    private val dispatchLive: (String) -> Unit,
) {
    private var channel: MethodChannel? = null
    private var deepLinkChannel: MethodChannel? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    /** Быстрое действие, ждущее Flutter (`connect` / `auto` / `protocol:<id>`). */
    private var pendingQuickAction: String? = null

    /** Входящий deep-link (`fetu://tv?...`), ждущий готовности Flutter. */
    private var pendingDeepLink: String? = null

    /** Flutter уже забрал отложенное действие и слушает `onQuickAction`. */
    private var dartReady = false

    /** Flutter уже забрал отложенный deep-link и слушает `onDeepLink`. */
    private var deepLinkReady = false

    /** Приложение разбужено быстрым действием: после выполнения свернуть его обратно. */
    private var launchedByQuickAction = false

    /** Ожидающий ответ на запрос POST_NOTIFICATIONS из экрана настроек. */
    private var pendingNotificationPermissionResult: MethodChannel.Result? = null

    /** Подключает обработчик к движку Flutter. */
    fun attach(engine: FlutterEngine) {
        activeHandler = this
        val shell = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
        channel = shell
        shell.setMethodCallHandler { call, result ->
            when (call.method) {
                "consumePendingQuickAction" -> {
                    dartReady = true
                    val action = pendingQuickAction
                    pendingQuickAction = null
                    result.success(action)
                }

                "finishQuickAction" -> {
                    val success = (call.arguments as? Map<*, *>)?.get("success") as? Boolean ?: true
                    val silent = (activity as? MainActivity)?.silentQuickHost == true
                    QuickActions.clearPendingConnect()
                    var minimize = false
                    var reveal = false
                    if (success) {
                        if (launchedByQuickAction) {
                            launchedByQuickAction = false
                            minimize = true
                        }
                    } else {
                        launchedByQuickAction = false
                        QuickAccess.onStateChanged(activity)
                        reveal = silent
                    }
                    result.success(null)
                    if (minimize) {
                        if (silent) activity.finishAndRemoveTask() else activity.moveTaskToBack(true)
                    }
                    if (reveal) revealMainUi()
                }

                "updateTunnelLive" -> {
                    val live = (call.arguments as? Map<*, *>)?.get("live") as? String
                    if (!live.isNullOrBlank() && FetuVpnService.currentStatus != "disconnected") {
                        dispatchLive(live)
                    }
                    result.success(null)
                }

                "areNotificationsEnabled" -> result.success(areNotificationsEnabled())

                "openNotificationSettings" -> result.success(openNotificationSettings())

                "requestOrOpenNotificationSettings" -> requestOrOpenNotificationSettings(result)

                "isQuickTileAdded" -> {
                    val added = Build.VERSION.SDK_INT >= Build.VERSION_CODES.N &&
                        FetuTileService.isTileAdded(activity)
                    result.success(added)
                }

                "requestAddQuickTile" -> requestAddQuickTile(result)

                "isTelevision" -> result.success(isTelevisionDevice())

                "getInstalledApps" -> {
                    val includeSystem =
                        (call.arguments as? Map<*, *>)?.get("includeSystem") as? Boolean ?: false
                    val appContext = activity.applicationContext
                    bgExecutor.execute {
                        val apps = InstalledAppsHelper.loadInstalledApps(appContext, includeSystem)
                        mainHandler.post { result.success(apps) }
                    }
                }

                "getAppIcon" -> {
                    val packageName =
                        (call.arguments as? Map<*, *>)?.get("packageName") as? String ?: ""
                    val appContext = activity.applicationContext
                    bgExecutor.execute {
                        val icon = InstalledAppsHelper.loadAppIconPng(appContext, packageName)
                        mainHandler.post { result.success(icon) }
                    }
                }

                "getNetworkIdentity" -> result.success(networkIdentity())

                else -> result.notImplemented()
            }
        }

        val deepLink = MethodChannel(engine.dartExecutor.binaryMessenger, DEEP_LINK_CHANNEL)
        deepLinkChannel = deepLink
        deepLink.setMethodCallHandler { call, result ->
            when (call.method) {
                "consumePendingDeepLink" -> {
                    deepLinkReady = true
                    val link = pendingDeepLink
                    pendingDeepLink = null
                    result.success(link)
                }

                else -> result.notImplemented()
            }
        }
    }

    /**
     * Оператор и MCC-MNC текущей сотовой сети без запроса опасных разрешений.
     * На части прошивок доступ закрыт — возвращаем пустые поля, а не падаем:
     * приложение откатывается на обезличенный отпечаток `cell:mobile`.
     */
    private fun networkIdentity(): Map<String, String?> {
        val identity = mutableMapOf<String, String?>()
        val telephony = activity.applicationContext
            .getSystemService(Context.TELEPHONY_SERVICE) as? TelephonyManager
            ?: return identity
        try {
            identity["carrier"] = telephony.networkOperatorName
                ?.trim()
                ?.takeIf { it.isNotEmpty() }
        } catch (_: SecurityException) {
        } catch (_: RuntimeException) {
        }
        try {
            val mccMnc = listOf(telephony.networkOperator, telephony.simOperator)
                .mapNotNull { it?.trim() }
                .firstOrNull { it.length >= 5 && it.all(Char::isDigit) }
            identity["mccMnc"] = mccMnc
        } catch (_: SecurityException) {
        } catch (_: RuntimeException) {
        }
        try {
            if (identity["carrier"] == null) {
                identity["carrier"] = telephony.simOperatorName
                    ?.trim()
                    ?.takeIf { it.isNotEmpty() }
            }
        } catch (_: SecurityException) {
        } catch (_: RuntimeException) {
        }
        return identity
    }

    /** При ошибке скрытого быстрого действия показывает обычный экран приложения. */
    private fun revealMainUi() {
        val intent = Intent(activity, MainActivity::class.java).apply {
            action = Intent.ACTION_MAIN
            addCategory(Intent.CATEGORY_LAUNCHER)
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP,
            )
        }
        try {
            activity.startActivity(intent)
        } catch (e: Exception) {
            Log.w(TAG, "Quick action reveal failed: ${e.javaClass.simpleName}")
        }
        activity.finishAndRemoveTask()
    }

    /** Отключает обработчик (активность уничтожена). */
    fun detach() {
        if (activeHandler === this) activeHandler = null
        pendingNotificationPermissionResult = null
        channel = null
        deepLinkChannel = null
        dartReady = false
        deepLinkReady = false
    }

    /** Обрабатывает результат системного запроса разрешения на уведомления. */
    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != NotificationPermission.REQUEST_CODE) return false
        val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        if (granted) {
            TunnelNotificationFactory.ensureChannel(activity)
        }
        val pending = pendingNotificationPermissionResult ?: return true
        pendingNotificationPermissionResult = null
        pending.success(granted)
        return true
    }

    /** Передаёт Flutter внешнюю ссылку для обработки в интерфейсе. */
    fun handleDeepLink(intent: Intent?) {
        if (intent?.action != Intent.ACTION_VIEW) return
        val uri = intent.data ?: return
        val raw = uri.toString()
        if (!isForwardableDeepLink(uri.scheme, uri.host, raw.length)) {
            Log.w(TAG, "Deep link rejected")
            return
        }
        if (deepLinkReady) {
            deepLinkChannel?.invokeMethod("onDeepLink", raw)
        } else {
            pendingDeepLink = raw
        }
    }

    /** Доставляет команду, подтверждённую закрытым компонентом Fetu. */
    fun handleQuickAction(quick: String) {
        launchedByQuickAction = true
        if (dartReady) {
            channel?.invokeMethod("onQuickAction", quick)
        } else {
            pendingQuickAction = quick
        }
    }

    /** Определяет, запущено ли приложение на Android TV / Leanback-приставке. */
    private fun isTelevisionDevice(): Boolean {
        val uiMode = activity.getSystemService(Context.UI_MODE_SERVICE) as? UiModeManager
        if (uiMode?.currentModeType == Configuration.UI_MODE_TYPE_TELEVISION) {
            return true
        }
        return activity.packageManager.hasSystemFeature(PackageManager.FEATURE_LEANBACK)
    }

    /** Выданы ли разрешение на уведомления и не отключён ли канал шторки VPN. */
    private fun areNotificationsEnabled(): Boolean {
        val manager = activity.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return true
        if (!manager.areNotificationsEnabled()) return false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = manager.getNotificationChannel(TunnelNotificationFactory.CHANNEL_ID)
            if (channel != null && channel.importance == NotificationManager.IMPORTANCE_NONE) {
                return false
            }
        }
        return true
    }

    /**
     * Запрашивает системное разрешение на уведомления в один тап (если ещё можно),
     * либо сразу открывает конкретный канал шторки VPN в настройках.
     */
    private fun requestOrOpenNotificationSettings(result: MethodChannel.Result) {
        if (NotificationPermission.canShowSystemPrompt(activity)) {
            if (pendingNotificationPermissionResult != null) {
                result.success(false)
                return
            }
            pendingNotificationPermissionResult = result
            if (!NotificationPermission.requestFromSettings(activity)) {
                pendingNotificationPermissionResult = null
                result.success(openNotificationSettings())
            }
            return
        }
        result.success(openNotificationSettings())
    }

    /**
     * Открывает настройки уведомлений: если глобальные уведомления выключены —
     * экран уведомлений приложения, иначе — сразу конкретный канал шторки VPN.
     */
    private fun openNotificationSettings(): Boolean {
        TunnelNotificationFactory.ensureChannel(activity)
        val manager = activity.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
        val appNotificationsOn = manager?.areNotificationsEnabled() ?: true
        if (appNotificationsOn && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channelIntent = Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName)
                .putExtra(Settings.EXTRA_CHANNEL_ID, TunnelNotificationFactory.CHANNEL_ID)
            if (tryStartActivity(channelIntent)) return true
        }
        val appIntent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
            .putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName)
        return tryStartActivity(appIntent)
    }

    private fun tryStartActivity(intent: Intent): Boolean {
        return try {
            activity.startActivity(intent)
            true
        } catch (e: Exception) {
            Log.w(TAG, "Notification settings unavailable: ${e.javaClass.simpleName}")
            false
        }
    }

    /**
     * Предлагает добавить плитку в быстрые настройки (Android 13+).
     *
     * Результат: `added`, `already`, `denied` или `unsupported` (на старых
     * версиях плитку пользователь добавляет вручную).
     */
    private fun requestAddQuickTile(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success("unsupported")
            return
        }
        val manager = activity.getSystemService(StatusBarManager::class.java)
        if (manager == null) {
            result.success("unsupported")
            return
        }
        try {
            manager.requestAddTileService(
                ComponentName(activity, FetuTileService::class.java),
                activity.getString(R.string.tile_label),
                Icon.createWithResource(activity, R.drawable.ic_stat_vpn),
                activity.mainExecutor,
            ) { code ->
                val answer = when (code) {
                    StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ADDED -> {
                        FetuTileService.markTileAdded(activity, true)
                        "added"
                    }
                    StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ALREADY_ADDED -> {
                        FetuTileService.markTileAdded(activity, true)
                        "already"
                    }
                    else -> "denied"
                }
                result.success(answer)
            }
        } catch (e: Exception) {
            Log.w(TAG, "Tile request unavailable: ${e.javaClass.simpleName}")
            result.success("unsupported")
        }
    }

    companion object {
        private const val TAG = "ShellChannel"
        private const val CHANNEL = "com.fetu.app/shell"
        private const val DEEP_LINK_CHANNEL = "com.fetu.app/deep_link"

        /** Максимальная длина deep-link, пересылаемого во Flutter. */
        internal const val MAX_DEEP_LINK_LENGTH = 4096

        /** Хосты `fetu://`, которые приложение умеет обрабатывать. */
        private val ALLOWED_DEEP_LINK_HOSTS = setOf("tv", "import")

        /**
         * Можно ли пересылать deep-link в Dart: схема `fetu`, хост из белого списка
         * (`tv`, `import`) и длина не больше [MAX_DEEP_LINK_LENGTH].
         */
        internal fun isForwardableDeepLink(scheme: String?, host: String?, length: Int): Boolean {
            if (!"fetu".equals(scheme, ignoreCase = true)) return false
            if (host == null || host.lowercase() !in ALLOWED_DEEP_LINK_HOSTS) return false
            return length in 1..MAX_DEEP_LINK_LENGTH
        }

        private val bgExecutor by lazy {
            Executors.newSingleThreadExecutor { runnable ->
                Thread(runnable, "FetuShellApps").apply { isDaemon = true }
            }
        }

        @Volatile
        private var activeHandler: ShellChannelHandler? = null

        /** Жив ли движок Flutter в памяти (можно переключать канал без вывода UI). */
        val isAttached: Boolean
            get() = activeHandler?.let { it.dartReady && it.channel != null } == true

        /**
         * Передаёт быстрое действие уже работающему Flutter-движку без открытия Activity.
         *
         * Returns: `true`, если действие доставлено в Dart.
         */
        fun dispatchAttachedQuickAction(quick: String): Boolean {
            val handler = activeHandler ?: return false
            if (!handler.dartReady || handler.channel == null) return false
            handler.mainHandler.post {
                handler.channel?.invokeMethod("onQuickAction", quick)
            }
            return true
        }
    }
}
