package com.fetu.app

import android.app.Activity
import android.os.Bundle
import android.util.Log

/**
 * Прозрачная точка входа быстрых действий (плитка, ярлыки, виджет, протокол при холодном старте).
 *
 * Не рисует интерфейс: обрабатывает действие и сразу закрывается. Остановка
 * VPN выполняется напрямую в сервисе, подключение и переключение протокола
 * делегируются приложению (оно собирает конфиг туннеля).
 */
class QuickActionActivity : Activity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        try {
            handle(intent?.action)
        } catch (e: Exception) {
            Log.w(TAG, "Quick action failed: ${e.javaClass.simpleName}")
        }
        finish()
    }

    private fun handle(action: String?) {
        when (action) {
            QuickActions.ACTION_TOGGLE ->
                if (QuickActions.isTunnelOn()) {
                    QuickActions.stopTunnel(this)
                } else {
                    QuickActions.openApp(this, QuickActions.QUICK_CONNECT)
                }

            QuickActions.ACTION_CONNECT ->
                if (!QuickActions.isTunnelOn()) {
                    QuickActions.openApp(this, QuickActions.QUICK_CONNECT)
                }

            QuickActions.ACTION_DISCONNECT -> QuickActions.stopTunnel(this)

            QuickActions.ACTION_AUTO ->
                if (QuickActions.isTunnelOn()) {
                    QuickActions.openApp(this, QuickActions.QUICK_AUTO)
                }

            QuickActions.ACTION_PROTOCOL -> {
                val protocol = intent?.getStringExtra(QuickActions.EXTRA_PROTOCOL)?.trim()
                if (!protocol.isNullOrEmpty() && QuickActions.isTunnelOn()) {
                    val quick = QuickActions.QUICK_PROTOCOL_PREFIX + protocol
                    if (!ShellChannelHandler.dispatchAttachedQuickAction(quick)) {
                        QuickActions.openApp(this, quick)
                    }
                }
            }
        }
    }

    private companion object {
        const val TAG = "QuickActionActivity"
    }
}
