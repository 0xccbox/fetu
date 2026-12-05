package com.fetu.app.notification

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.os.Build
import com.fetu.app.QuickActions
import com.fetu.app.R

/**
 * Собирает постоянное уведомление foreground-сервиса VPN.
 *
 * Свёрнутый вид: значок страны, сервер, скорости и «Стоп». Развёрнутый:
 * статус с таймером, сервер с каналом («Авто · Hysteria 2»), плитки скорости
 * и объёма, кнопка «Стоп». Сами виды собирает [TunnelNotificationViews].
 *
 * На экране блокировки показывается обезличенная версия без имени узла
 * (правило 16: минимум данных о подключении).
 */
object TunnelNotificationFactory {

    const val CHANNEL_ID = "fetu_tunnel_channel"
    const val NOTIFICATION_ID = 1001

    private const val COLOR_BRAND = 0xFF1FCFA3.toInt()

    /** Создаёт канал уведомления (Android 8+). */
    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            context.getString(R.string.notification_channel_name),
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = context.getString(R.string.notification_channel_description)
            setShowBadge(false)
            setSound(null, null)
        }
        manager.createNotificationChannel(channel)
    }

    /**
     * Собирает уведомление для текущего состояния туннеля.
     *
     * [session] — данные узла и подписи из Flutter, [status] — состояние
     * туннеля, [stats] — скорости, объём и время подключения.
     */
    fun build(
        context: Context,
        session: TunnelNotificationSession,
        status: TunnelDisplayStatus,
        stats: TunnelLiveStats,
    ): Notification {
        val notification = compose(context, session, status, stats, false)
        notification.publicVersion = compose(context, session, status, TunnelLiveStats.empty, true)
        return notification
    }

    private fun compose(
        context: Context,
        session: TunnelNotificationSession,
        status: TunnelDisplayStatus,
        stats: TunnelLiveStats,
        public: Boolean,
    ): Notification {
        val openIntent = TunnelNotificationActions.openApp(context)
        val frame = TunnelNotificationViews.Frame(
            session = session,
            status = status,
            stats = stats,
            public = public,
            stopIntent = TunnelNotificationActions.stop(context),
            openIntent = openIntent,
            autoIntent = QuickActions.pending(context, QuickActions.ACTION_AUTO),
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }

        builder
            .setSmallIcon(R.drawable.ic_stat_vpn)
            .setColor(COLOR_BRAND)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setCategory(Notification.CATEGORY_SERVICE)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setContentTitle(frame.statusText)
            .setContentText(if (public) "" else session.nodeName)
            .setCustomContentView(TunnelNotificationViews.collapsed(context, frame))
            .setCustomBigContentView(TunnelNotificationViews.expanded(context, frame))

        if (openIntent != null) builder.setContentIntent(openIntent)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            builder.setForegroundServiceBehavior(
                Notification.FOREGROUND_SERVICE_IMMEDIATE,
            )
        }
        return builder.build()
    }
}
