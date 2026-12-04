package com.fetu.app.notification

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.content.res.Configuration
import android.graphics.Color
import android.os.Build
import android.widget.RemoteViews
import com.fetu.app.R
import java.util.Locale

/**
 * Собирает постоянное уведомление foreground-сервиса VPN.
 *
 * Свёрнутый вид: точка статуса, имя выбранного узла, протокол со скоростями
 * и кнопка «Стоп». Развёрнутый: статус, узел крупно, протокол серым с
 * разрядкой, скорости по краям и «Стоп» посередине.
 *
 * На экране блокировки показывается обезличенная версия без имени узла
 * (правило 16: минимум данных о подключении).
 */
object TunnelNotificationFactory {

    const val CHANNEL_ID = "fetu_tunnel_channel"
    const val NOTIFICATION_ID = 1001

    private const val COLOR_BRAND = 0xFF1FCFA3.toInt()
    private const val TEXT_DARK = 0xFFF8FAFC.toInt()
    private const val TEXT_LIGHT = 0xFF0F172A.toInt()
    private const val MUTED_DARK = 0xFF94A3B8.toInt()
    private const val MUTED_LIGHT = 0xFF475569.toInt()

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
     * туннеля, [downloadBps]/[uploadBps] — скорости ядра в байтах в секунду.
     */
    fun build(
        context: Context,
        session: TunnelNotificationSession,
        status: TunnelDisplayStatus,
        downloadBps: Long,
        uploadBps: Long,
    ): Notification {
        val notification = compose(context, session, status, downloadBps, uploadBps, false)
        notification.publicVersion = compose(context, session, status, 0L, 0L, true)
        return notification
    }

    private fun compose(
        context: Context,
        session: TunnelNotificationSession,
        status: TunnelDisplayStatus,
        downloadBps: Long,
        uploadBps: Long,
        public: Boolean,
    ): Notification {
        val night = isNightMode(context)
        val locale = Locale.forLanguageTag(session.languageTag)
        val primary = if (night) TEXT_DARK else TEXT_LIGHT
        val muted = if (night) MUTED_DARK else MUTED_LIGHT

        val statusText = session.statusLabel(status)
        val protocol = session.protocolLabel.uppercase(locale)
        val download = TunnelNotificationFormatter.speed(downloadBps, session.speedUnit, locale)
        val upload = TunnelNotificationFormatter.speed(uploadBps, session.speedUnit, locale)

        val openIntent = TunnelNotificationActions.openApp(context)
        val stopIntent = TunnelNotificationActions.stop(context)

        val collapsed = RemoteViews(context.packageName, R.layout.notification_tunnel_collapsed).apply {
            setImageViewResource(R.id.tunnel_collapsed_dot, dotRes(status))
            setTextViewText(
                R.id.tunnel_collapsed_name,
                if (public) statusText else session.nodeName,
            )
            setTextViewText(
                R.id.tunnel_collapsed_details,
                if (public) "" else collapsedDetails(protocol, download, upload),
            )
            setTextColor(R.id.tunnel_collapsed_name, primary)
            setTextColor(R.id.tunnel_collapsed_details, muted)
            setContentDescription(R.id.tunnel_collapsed_stop, session.stopLabel)
            setOnClickPendingIntent(R.id.tunnel_collapsed_stop, stopIntent)
            if (openIntent != null) setOnClickPendingIntent(R.id.tunnel_collapsed_name, openIntent)
        }

        val expanded = RemoteViews(context.packageName, R.layout.notification_tunnel_expanded).apply {
            setImageViewResource(R.id.tunnel_expanded_dot, dotRes(status))
            setTextViewText(R.id.tunnel_expanded_status, statusText)
            setTextViewText(R.id.tunnel_expanded_name, if (public) "" else session.nodeName)
            setTextViewText(
                R.id.tunnel_expanded_protocol,
                if (public || protocol.isBlank()) "" else "· $protocol ·",
            )
            setTextViewText(R.id.tunnel_expanded_down, if (public) "" else "↓ $download")
            setTextViewText(R.id.tunnel_expanded_up, if (public) "" else "↑ $upload")
            setTextViewText(R.id.tunnel_expanded_stop_label, session.stopLabel)
            setTextColor(R.id.tunnel_expanded_status, muted)
            setTextColor(R.id.tunnel_expanded_name, primary)
            setTextColor(R.id.tunnel_expanded_protocol, withAlpha(muted, 0.75f))
            setTextColor(R.id.tunnel_expanded_down, muted)
            setTextColor(R.id.tunnel_expanded_up, muted)
            setContentDescription(R.id.tunnel_expanded_stop, session.stopLabel)
            setOnClickPendingIntent(R.id.tunnel_expanded_stop, stopIntent)
            if (openIntent != null) setOnClickPendingIntent(R.id.tunnel_expanded_name, openIntent)
        }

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
            .setContentTitle(statusText)
            .setContentText(if (public) "" else session.nodeName)
            .setCustomContentView(collapsed)
            .setCustomBigContentView(expanded)

        if (openIntent != null) builder.setContentIntent(openIntent)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            builder.setForegroundServiceBehavior(
                Notification.FOREGROUND_SERVICE_IMMEDIATE,
            )
        }
        return builder.build()
    }

    /** Строка под именем узла: `HYSTERIA 2 · ↓ 8,4 Мбит/с · ↑ 1,2 Мбит/с`. */
    private fun collapsedDetails(protocol: String, download: String, upload: String): String {
        val parts = ArrayList<String>(3)
        if (protocol.isNotBlank()) parts.add(protocol)
        parts.add("↓ $download")
        parts.add("↑ $upload")
        return parts.joinToString("  ·  ")
    }

    private fun dotRes(status: TunnelDisplayStatus): Int = when (status) {
        TunnelDisplayStatus.CONNECTED -> R.drawable.dot_connected
        TunnelDisplayStatus.CONNECTING -> R.drawable.dot_connecting
    }

    private fun isNightMode(context: Context): Boolean {
        val mode = context.resources.configuration.uiMode and
            Configuration.UI_MODE_NIGHT_MASK
        return mode == Configuration.UI_MODE_NIGHT_YES
    }

    /** Полупрозрачный оттенок для второстепенного текста. */
    private fun withAlpha(color: Int, factor: Float): Int {
        val alpha = (Color.alpha(color) * factor).toInt().coerceIn(0, 255)
        return Color.argb(alpha, Color.red(color), Color.green(color), Color.blue(color))
    }
}
