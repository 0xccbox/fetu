package com.fetu.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Тихий приёмник нажатий на чипы выбора протокола в шторке уведомлений.
 *
 * Работает, пока движок Flutter жив в памяти (`ShellChannelHandler.isAttached`),
 * поэтому переключение проходит через Zero-Drop Live Reload без закрытия шторки
 * и без всплытия окна приложения.
 */
class QuickActionReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != QuickActions.ACTION_PROTOCOL) return
        if (!QuickActions.isTunnelOn()) return
        val protocol = intent.getStringExtra(QuickActions.EXTRA_PROTOCOL)?.trim()
        if (protocol.isNullOrEmpty()) return
        ShellChannelHandler.dispatchAttachedQuickAction(
            QuickActions.QUICK_PROTOCOL_PREFIX + protocol,
        )
    }
}
