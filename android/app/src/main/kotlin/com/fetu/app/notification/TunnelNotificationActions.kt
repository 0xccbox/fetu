package com.fetu.app.notification

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import com.fetu.app.QuickActions

/** Действия уведомления работают и после выгрузки Flutter. */
internal object TunnelNotificationActions {

    private const val REQUEST_STOP = 4102
    private const val REQUEST_OPEN = 4103

    /** Открывает системные настройки при блокировке или останавливает VPN. */
    fun stop(context: Context): PendingIntent = PendingIntent.getActivity(
        context,
        REQUEST_STOP,
        QuickActions.intent(context, QuickActions.ACTION_DISCONNECT),
        flags(),
    )

    /** Тап по уведомлению — открыть приложение. */
    fun openApp(context: Context): PendingIntent? {
        val intent = context.packageManager
            .getLaunchIntentForPackage(context.packageName)
            ?: return null
        intent.flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        return PendingIntent.getActivity(context, REQUEST_OPEN, intent, flags())
    }

    private fun flags(): Int = PendingIntent.FLAG_UPDATE_CURRENT or
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_IMMUTABLE
        } else {
            0
        }
}
