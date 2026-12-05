package com.fetu.app

import android.app.Activity
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.util.Log

/**
 * Помощник фоновой защиты Android: исключение из энергосбережения
 * и прямой переход к вендорскому автозапуску.
 *
 * Вынесен из `MainActivity`, чтобы активность оставалась тонкой, а
 * список вендорских активностей проверялся на реальное наличие на устройстве.
 */
internal object BackgroundSettingsHelper {

    private const val TAG = "BackgroundSettings"

    /** Исключено ли приложение из системной оптимизации батареи. */
    fun isIgnoringBatteryOptimizations(context: Context): Boolean {
        val powerManager = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
            ?: return false
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            powerManager.isIgnoringBatteryOptimizations(context.packageName)
        } else {
            true
        }
    }

    /**
     * Показывает системный диалог исключения из оптимизации батареи в один тап.
     *
     * Returns: `true`, если исключение уже выдано или системный запрос открыт.
     */
    fun requestIgnoreBatteryOptimizations(activity: Activity): Boolean {
        if (isIgnoringBatteryOptimizations(activity)) return true
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return false
        return try {
            val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                data = Uri.parse("package:${activity.packageName}")
            }
            activity.startActivity(intent)
            true
        } catch (e: Exception) {
            Log.w(TAG, "Battery optimization dialog unavailable: ${e.javaClass.simpleName}")
            openAppBatterySettings(activity)
        }
    }

    /**
     * Открывает настройки батареи максимально близко к приложению Fetu.
     */
    fun openAppBatterySettings(activity: Activity): Boolean {
        val pkg = activity.packageName
        val appLabel = activity.applicationInfo.loadLabel(activity.packageManager).toString()
        val directBattery = Intent().apply {
            setClassName("com.miui.powerkeeper", "com.miui.powerkeeper.ui.HiddenAppsConfigActivity")
            putExtra("package_name", pkg)
            putExtra("package_label", appLabel)
        }
        val candidates = listOf(
            directBattery,
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$pkg")),
            Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS),
        )
        for (intent in candidates) {
            if (tryStart(activity, intent)) return true
        }
        return false
    }

    /**
     * Есть ли на устройстве экспортированный вендорский экран автозапуска.
     *
     * На чистом Android (Pixel/AOSP) возвращает `false`, чтобы не вести
     * пользователя в общий экран «О приложении» без нужного пункта.
     */
    fun hasVendorAutostartSettings(context: Context): Boolean {
        val pm = context.packageManager
        return autostartCandidates(context).any { intent ->
            val resolved = pm.resolveActivity(intent, PackageManager.MATCH_DEFAULT_ONLY)
            resolved?.activityInfo?.exported == true
        }
    }

    /**
     * Открывает максимально прямой экран автозапуска производителя для Fetu.
     */
    fun openVendorAutostartSettings(activity: Activity) {
        for (intent in autostartCandidates(activity)) {
            if (tryStart(activity, intent)) return
        }
        tryStart(
            activity,
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.parse("package:${activity.packageName}"),
            ),
        )
    }

    private fun tryStart(activity: Activity, intent: Intent): Boolean {
        return try {
            activity.startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun autostartCandidates(context: Context): List<Intent> {
        val pkg = context.packageName
        return listOf(
            // Xiaomi MIUI / HyperOS: сначала экран разрешений именно этого приложения.
            Intent("miui.intent.action.APP_PERM_EDITOR").apply {
                setClassName(
                    "com.miui.securitycenter",
                    "com.miui.permcenter.permissions.PermissionsEditorActivity",
                )
                putExtra("extra_pkgname", pkg)
            },
            Intent().setComponent(
                ComponentName(
                    "com.miui.securitycenter",
                    "com.miui.permcenter.autostart.AutoStartManagementActivity",
                ),
            ),
            // Huawei EMUI.
            Intent().setComponent(
                ComponentName(
                    "com.huawei.systemmanager",
                    "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity",
                ),
            ),
            Intent().setComponent(
                ComponentName(
                    "com.huawei.systemmanager",
                    "com.huawei.systemmanager.optimize.process.ProtectActivity",
                ),
            ),
            // Honor MagicOS.
            Intent().setComponent(
                ComponentName(
                    "com.hihonor.systemmanager",
                    "com.hihonor.systemmanager.startupmgr.ui.StartupNormalAppListActivity",
                ),
            ),
            // Oppo / Realme / OnePlus (ColorOS / RealmeUI / OxygenOS).
            Intent().setComponent(
                ComponentName(
                    "com.coloros.safecenter",
                    "com.coloros.safecenter.permission.startup.StartupAppListActivity",
                ),
            ),
            Intent().setComponent(
                ComponentName(
                    "com.oplus.safecenter",
                    "com.coloros.safecenter.startupapp.StartupAppListActivity",
                ),
            ),
            // Vivo / iQOO.
            Intent().setComponent(
                ComponentName(
                    "com.iqoo.secure",
                    "com.iqoo.secure.ui.phoneoptimize.BgStartUpManager",
                ),
            ),
            Intent().setComponent(
                ComponentName(
                    "com.vivo.permissionmanager",
                    "com.vivo.permissionmanager.activity.BgStartUpManagerActivity",
                ),
            ),
            // Samsung One UI.
            Intent().setComponent(
                ComponentName(
                    "com.samsung.android.lool",
                    "com.samsung.android.sm.battery.ui.BatteryActivity",
                ),
            ),
            // Tecno / Infinix / Itel.
            Intent().setComponent(
                ComponentName(
                    "com.transsion.phonemaster",
                    "com.cyin.himgr.autostart.AutoStartManagementActivity",
                ),
            ),
            // Asus.
            Intent().setComponent(
                ComponentName(
                    "com.asus.mobilemanager",
                    "com.asus.mobilemanager.autostart.AutoStartActivity",
                ),
            ),
        )
    }
}
