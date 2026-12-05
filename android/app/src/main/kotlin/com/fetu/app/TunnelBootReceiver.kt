package com.fetu.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log

/**
 * Автозапуск VPN после перезагрузки устройства.
 *
 * Поднимает туннель из зашифрованного [TunnelConfigVault], если на момент
 * перезагрузки VPN был активен (при явном отключении пользователя хранилище
 * очищается). FGS-старт обёрнут в try/catch: на Android 15+ запуск
 * foreground-сервиса из BOOT_COMPLETED ограничен, тогда пробуем обычный
 * startService — сервис сам переведёт себя в foreground.
 */
class TunnelBootReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_BOOT_COMPLETED) return
        if (!TunnelConfigVault(context).isPresent()) {
            Log.i(TAG, "No persisted tunnel config: skipping autostart")
            return
        }
        val serviceIntent = Intent(context, FetuVpnService::class.java).apply {
            action = FetuVpnService.ACTION_RESTART
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(serviceIntent)
            } else {
                context.startService(serviceIntent)
            }
            Log.i(TAG, "Tunnel autostart after boot requested")
        } catch (e: Exception) {
            Log.w(TAG, "Tunnel autostart FGS start denied: ${e.javaClass.simpleName}")
            try {
                context.startService(serviceIntent)
            } catch (e2: Exception) {
                Log.w(TAG, "Tunnel autostart failed: ${e2.javaClass.simpleName}")
            }
        }
    }

    private companion object {
        const val TAG = "TunnelBootReceiver"
    }
}
