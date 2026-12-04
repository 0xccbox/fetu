package com.fetu.app.notification

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import com.fetu.app.FetuVpnService

/**
 * Действия уведомления: остановка туннеля и переход в приложение.
 *
 * Кнопки работают через PendingIntent прямо в сервис, поэтому «Стоп»
 * срабатывает даже при выгруженном Flutter.
 */
internal object TunnelNotificationActions {

    private const val REQUEST_STOP = 4102
    private const val REQUEST_OPEN = 4103

    /** Кнопка «Стоп» — полное завершение VPN. */
    fun stop(context: Context): PendingIntent {
        val intent = Intent(context, FetuVpnService::class.java).apply {
            action = FetuVpnService.ACTION_DISCONNECT
        }
        return PendingIntent.getService(context, REQUEST_STOP, intent, flags())
    }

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
