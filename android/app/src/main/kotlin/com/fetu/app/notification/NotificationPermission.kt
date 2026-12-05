package com.fetu.app.notification

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build

/**
 * Разрешение на показ уведомлений (Android 13+).
 *
 * Без `POST_NOTIFICATIONS` foreground-сервис VPN работает, но шторка пуста —
 * поэтому разрешение просим при первом подключении, сразу после согласия на
 * VPN. Системный диалог показывается не чаще раза: повторные отказы система
 * блокирует сама, а мы не раздражаем пользователя на каждом подключении.
 */
internal object NotificationPermission {

    private const val REQUEST_CODE = 4104
    private const val PREFS = "fetu_notification_permission"
    private const val KEY_ASKED = "asked"

    /** Выдано ли разрешение (до Android 13 оно не требуется). */
    fun isGranted(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return true
        return context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
    }

    /**
     * Показывает системный запрос, если разрешения нет и мы его ещё не просили.
     *
     * Returns: `true`, если диалог был запущен.
     */
    fun requestIfNeeded(activity: Activity): Boolean {
        if (isGranted(activity)) return false
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return false
        val prefs = activity.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (prefs.getBoolean(KEY_ASKED, false)) return false
        prefs.edit().putBoolean(KEY_ASKED, true).apply()
        activity.requestPermissions(
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            REQUEST_CODE,
        )
        return true
    }
}
