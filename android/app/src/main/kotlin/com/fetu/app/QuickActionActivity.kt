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
                } else if (QuickActions.beginPendingConnect(this)) {
                    quickConnect()
                }

            QuickActions.ACTION_CONNECT ->
                if (!QuickActions.isTunnelOn() && QuickActions.beginPendingConnect(this)) {
                    quickConnect()
                }

            QuickActions.ACTION_DISCONNECT -> QuickActions.stopTunnel(this)

            QuickActions.ACTION_AUTO ->
                if (QuickActions.isTunnelOn()) {
                    runQuick(QuickActions.QUICK_AUTO)
                }

            QuickActions.ACTION_PROTOCOL -> {
                val protocol = intent?.getStringExtra(QuickActions.EXTRA_PROTOCOL)?.trim()
                if (!protocol.isNullOrEmpty() && QuickActions.isTunnelOn()) {
                    runQuick(QuickActions.QUICK_PROTOCOL_PREFIX + protocol)
                }
            }
        }
    }

    private fun quickConnect() = runQuick(QuickActions.QUICK_CONNECT)

    /** Передаёт действие живому Flutter-движку, иначе поднимает скрытый хост. */
    private fun runQuick(quick: String) {
        if (!ShellChannelHandler.dispatchAttachedQuickAction(quick)) {
            QuickActions.openApp(this, quick)
        }
    }

    private companion object {
        const val TAG = "QuickActionActivity"
    }
}
