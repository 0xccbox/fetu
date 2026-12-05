package com.fetu.app

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build

/**
 * Быстрые действия вне приложения: плитка шторки, ярлыки иконки, виджет
 * рабочего стола и чипы выбора протокола в уведомлении.
 *
 * Остановка VPN работает напрямую в сервисе, переключение протокола при
 * живом движке Flutter идёт через [QuickActionReceiver] без всплытия UI,
 * а при холодном старте — через прозрачную [QuickActionActivity].
 */
object QuickActions {

    /** Переключить: включено → выключить, выключено → подключить. */
    const val ACTION_TOGGLE = "com.fetu.app.quick.TOGGLE"

    /** Подключиться к последнему выбранному серверу. */
    const val ACTION_CONNECT = "com.fetu.app.quick.CONNECT"

    /** Отключить VPN. */
    const val ACTION_DISCONNECT = "com.fetu.app.quick.DISCONNECT"

    /** Вернуть автоматический выбор канала у активного сервера. */
    const val ACTION_AUTO = "com.fetu.app.quick.AUTO"

    /** Переключить протокол активного сервера на указанный в [EXTRA_PROTOCOL]. */
    const val ACTION_PROTOCOL = "com.fetu.app.quick.PROTOCOL"

    /** Действие, с которым приложение будится быстрым действием. */
    const val ACTION_OPEN_QUICK = "com.fetu.app.quick.OPEN"

    /** Имя быстрого действия для Flutter в extra [ACTION_OPEN_QUICK]. */
    const val EXTRA_QUICK = "quick_action"

    /** Идентификатор протокола (`auto`, `hysteria2`, `anytls`, …). */
    const val EXTRA_PROTOCOL = "protocol"

    const val QUICK_CONNECT = "connect"
    const val QUICK_AUTO = "auto"
    const val QUICK_PROTOCOL_PREFIX = "protocol:"

    private const val REQUEST_BASE = 4200
    private const val REQUEST_PROTOCOL_BASE = 4300

    /** Интент в [QuickActionActivity] для действия [action]. */
    fun intent(context: Context, action: String): Intent =
        Intent(context, QuickActionActivity::class.java).apply {
            this.action = action
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_NO_ANIMATION)
        }

    /** PendingIntent на быстрое действие [action] (для виджета и плитки). */
    fun pending(context: Context, action: String): PendingIntent {
        return PendingIntent.getActivity(
            context,
            REQUEST_BASE + action.hashCode().and(0xFF),
            intent(context, action),
            immutableFlags(),
        )
    }

    /**
     * PendingIntent для чипа протокола в уведомлении.
     *
     * Когда Flutter-движок жив в памяти (`ShellChannelHandler.isAttached`),
     * используем BroadcastReceiver, чтобы шторка не закрывалась и UI не мигал;
     * иначе — прозрачную [QuickActionActivity] как фолбэк.
     */
    fun pendingProtocol(context: Context, slot: Int, protocolId: String): PendingIntent {
        val requestCode = REQUEST_PROTOCOL_BASE + slot
        if (ShellChannelHandler.isAttached) {
            val broadcastIntent = Intent(context, QuickActionReceiver::class.java).apply {
                action = ACTION_PROTOCOL
                putExtra(EXTRA_PROTOCOL, protocolId)
            }
            return PendingIntent.getBroadcast(context, requestCode, broadcastIntent, immutableFlags())
        }
        val activityIntent = intent(context, ACTION_PROTOCOL).apply {
            putExtra(EXTRA_PROTOCOL, protocolId)
        }
        return PendingIntent.getActivity(context, requestCode, activityIntent, immutableFlags())
    }

    /** Активен ли туннель (подключён или подключается). */
    fun isTunnelOn(): Boolean {
        val status = FetuVpnService.currentStatus
        return status == "connected" || status == "connecting"
    }

    /** Останавливает VPN прямо в сервисе, без запуска Flutter. */
    fun stopTunnel(context: Context) {
        val intent = Intent(context, FetuVpnService::class.java).apply {
            action = FetuVpnService.ACTION_DISCONNECT
        }
        try {
            context.startService(intent)
        } catch (_: Exception) {
            // Сервис уже остановлен — делать нечего.
        }
    }

    /** Будит приложение для [quick] (`connect` / `auto` / `protocol:<id>`). */
    fun openApp(context: Context, quick: String) {
        val intent = Intent(context, MainActivity::class.java).apply {
            action = ACTION_OPEN_QUICK
            putExtra(EXTRA_QUICK, quick)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        context.startActivity(intent)
    }

    private fun immutableFlags(): Int = PendingIntent.FLAG_UPDATE_CURRENT or
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
}
