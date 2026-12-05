package com.fetu.app

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build

/**
 * Быстрые действия вне приложения: плитка шторки, ярлыки иконки, виджет
 * рабочего стола и кнопка «Авто» в уведомлении.
 *
 * Все они ведут в прозрачную [QuickActionActivity]: она останавливает VPN
 * напрямую (без Flutter), а для подключения и «Авто» будит приложение —
 * конфиг туннеля собирает только Dart.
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

    /** Действие, с которым приложение будится быстрым действием. */
    const val ACTION_OPEN_QUICK = "com.fetu.app.quick.OPEN"

    /** Имя быстрого действия для Flutter в extra [ACTION_OPEN_QUICK]. */
    const val EXTRA_QUICK = "quick_action"

    const val QUICK_CONNECT = "connect"
    const val QUICK_AUTO = "auto"

    private const val REQUEST_BASE = 4200

    /** Интент в [QuickActionActivity] для действия [action]. */
    fun intent(context: Context, action: String): Intent =
        Intent(context, QuickActionActivity::class.java).apply {
            this.action = action
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_NO_ANIMATION)
        }

    /** PendingIntent на быстрое действие [action] (для виджета и уведомления). */
    fun pending(context: Context, action: String): PendingIntent {
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        return PendingIntent.getActivity(
            context,
            REQUEST_BASE + action.hashCode().and(0xFF),
            intent(context, action),
            flags,
        )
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

    /** Будит приложение для [quick] (`connect` / `auto`). */
    fun openApp(context: Context, quick: String) {
        val intent = Intent(context, MainActivity::class.java).apply {
            action = ACTION_OPEN_QUICK
            putExtra(EXTRA_QUICK, quick)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        context.startActivity(intent)
    }
}
