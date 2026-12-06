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
 * очищается).
 *
 * На Android 15+ (API 35+, targetSdk 36) запуск foreground-сервиса типа
 * `specialUse` из `BOOT_COMPLETED` запрещён системой и падает с
 * `ForegroundServiceStartNotAllowedException`, поэтому автоподнятие после
 * перезагрузки работает только через системный Always-On VPN
 * (`VpnService.SERVICE_INTERFACE` + `SUPPORTS_ALWAYS_ON`).
 */
class TunnelBootReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_BOOT_COMPLETED) return
        val hasConfig = TunnelConfigVault(context).isPresent()
        if (!shouldStartServiceOnBoot(Build.VERSION.SDK_INT, hasConfig)) {
            val reason = if (!hasConfig) {
                "no persisted tunnel config"
            } else {
                "Android 15+ requires system Always-On VPN for post-boot autostart"
            }
            Log.i(TAG, "Skipping boot receiver autostart: $reason")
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
        }
    }

    internal companion object {
        const val TAG = "TunnelBootReceiver"

        /**
         * Разрешён ли явный запуск FGS из `BOOT_COMPLETED` на данной версии ОС.
         *
         * С Android 15 (API 35) запуск `specialUse` FGS из `BOOT_COMPLETED`
         * запрещён — система сама поднимает службу через Always-On VPN.
         */
        internal fun shouldStartServiceOnBoot(
            sdkInt: Int,
            hasPersistedConfig: Boolean,
        ): Boolean = hasPersistedConfig && sdkInt < Build.VERSION_CODES.VANILLA_ICE_CREAM
    }
}
