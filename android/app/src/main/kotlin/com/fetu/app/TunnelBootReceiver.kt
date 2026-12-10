package com.fetu.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log

/** Восстанавливает последнюю сессию после BOOT_COMPLETED, когда хранилище доступно. */
class TunnelBootReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        if (!shouldStartServiceOnBoot(intent.action) { TunnelConfigVault(context).isPresent() }) return
        val serviceIntent = Intent(context, FetuVpnService::class.java).apply {
            action = FetuVpnService.ACTION_RESTART
        }
        try {
            // AOSP 35/36 allows specialUse and systemExempted from BOOT_COMPLETED.
            // The service still checks actual foreground promotion before starting the tunnel.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(serviceIntent)
            } else {
                context.startService(serviceIntent)
            }
            Log.i(TAG, "Tunnel autostart after boot requested")
        } catch (e: Exception) {
            Log.w(TAG, "BOOT_VPN_START_DENIED ${e.javaClass.simpleName}")
        }
    }

    internal companion object {
        private const val TAG = "TunnelBootReceiver"

        internal fun shouldStartServiceOnBoot(action: String?, hasPersistedConfig: () -> Boolean): Boolean =
            action == Intent.ACTION_BOOT_COMPLETED && hasPersistedConfig()
    }
}
