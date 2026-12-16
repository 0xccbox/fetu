package com.fetu.app

import android.content.ComponentName
import android.content.Context
import android.os.Build
import android.service.quicksettings.TileService
import android.appwidget.AppWidgetManager

/**
 * Оповещает плитку быстрых настроек и виджет рабочего стола об изменении
 * состояния туннеля, чтобы они перерисовались без опроса.
 */
object QuickAccess {

    /** Состояние туннеля или данные сервера изменились. */
    fun onStateChanged(context: Context) {
        val app = context.applicationContext
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            try {
                FetuTileService.refreshActiveTile()
                TileService.requestListeningState(
                    app,
                    ComponentName(app, FetuTileService::class.java),
                )
            } catch (_: Exception) {
                // Плитка не добавлена пользователем — обновлять нечего.
            }
        }
        try {
            FetuWidgetProvider.refreshAll(app, AppWidgetManager.getInstance(app))
        } catch (_: Exception) {
            // Виджета на рабочем столе нет.
        }
    }
}
