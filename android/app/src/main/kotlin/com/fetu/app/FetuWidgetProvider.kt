package com.fetu.app

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.widget.RemoteViews

/**
 * Виджет рабочего стола: статус VPN и круглая кнопка включения.
 *
 * Выключено — «VPN выключен» и подсказка; включено — «VPN включён» и имя
 * сервера. Нажатие ведёт в [QuickActionActivity] (переключатель). Обновляется
 * по событиям туннеля (`QuickAccess`), а не по таймеру.
 */
class FetuWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val views = build(context)
        for (id in appWidgetIds) appWidgetManager.updateAppWidget(id, views)
    }

    companion object {

        /** Перерисовывает все размещённые виджеты. */
        fun refreshAll(context: Context, manager: AppWidgetManager) {
            val ids = manager.getAppWidgetIds(ComponentName(context, FetuWidgetProvider::class.java))
            if (ids.isEmpty()) return
            val views = build(context)
            for (id in ids) manager.updateAppWidget(id, views)
        }

        private fun build(context: Context): RemoteViews {
            val status = FetuVpnService.currentStatus
            val on = status == "connected"
            val connecting = status == "connecting" || QuickActions.isPendingConnect()
            val views = RemoteViews(context.packageName, R.layout.widget_vpn)

            val title = when {
                on -> R.string.widget_state_on
                connecting -> R.string.widget_state_connecting
                else -> R.string.widget_state_off
            }
            views.setTextViewText(R.id.widget_title, context.getString(title))
            views.setTextViewText(
                R.id.widget_subtitle,
                if (on) {
                    FetuVpnService.activeNodeName.ifBlank { context.getString(R.string.widget_hint_on) }
                } else if (connecting) {
                    ""
                } else {
                    context.getString(R.string.widget_hint_off)
                },
            )
            views.setInt(
                R.id.widget_button,
                "setBackgroundResource",
                if (on || connecting) R.drawable.bg_widget_button_on else R.drawable.bg_widget_button_off,
            )
            views.setContentDescription(
                R.id.widget_button,
                context.getString(if (on || connecting) R.string.widget_action_off else R.string.widget_action_on),
            )
            val toggle = QuickActions.pendingToggle(context)
            views.setOnClickPendingIntent(R.id.widget_button, toggle)
            views.setOnClickPendingIntent(R.id.widget_root, toggle)
            return views
        }
    }
}
