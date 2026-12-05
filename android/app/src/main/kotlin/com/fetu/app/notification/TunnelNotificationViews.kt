package com.fetu.app.notification

import android.app.PendingIntent
import android.content.Context
import android.view.View
import android.widget.RemoteViews
import com.fetu.app.R
import java.util.Locale

/**
 * Собирает свёрнутый и развёрнутый `RemoteViews` уведомления VPN.
 *
 * Свёрнутый вид — две строки: сервер по центру и «загрузка · время · отдача»,
 * справа «Стоп». Развёрнутый — название сервера и «Страна · Авто · Протокол»,
 * плитка «загрузка | время сессии | отдача» (время окрашено по качеству
 * канала, под ним — задержка), кнопки «Авто» (если канал закреплён) и «Стоп».
 * Цвета берутся из ресурсов (`values` / `values-night`).
 */
internal object TunnelNotificationViews {

    private const val ARROW_DOWN = "↓"
    private const val ARROW_UP = "↑"

    /** Всё, что нужно для отрисовки одного кадра уведомления. */
    class Frame(
        val session: TunnelNotificationSession,
        val status: TunnelDisplayStatus,
        val stats: TunnelLiveStats,
        /** Обезличенная версия для экрана блокировки (без сервера и метрик). */
        val public: Boolean,
        val stopIntent: PendingIntent,
        val openIntent: PendingIntent?,
        val autoIntent: PendingIntent?,
    ) {
        val locale: Locale = Locale.forLanguageTag(session.languageTag)
        val statusText: String = session.statusLabel(status)
        val live: Boolean = !public && status == TunnelDisplayStatus.CONNECTED
        val details: String = TunnelNotificationFormatter.serverDetails(
            session.nodeName,
            TunnelNotificationFormatter.countryName(session.countryCode, locale),
            session.autoLabel,
            session.protocolLabel,
        )

        /** Короткое сообщение (failover), пока оно актуально. */
        val notice: String =
            if (live && stats.noticeActive) stats.live.notice else ""

        /** Кнопка «Авто» нужна, когда канал закреплён вручную. */
        val showAuto: Boolean =
            live && session.autoLabel.isEmpty() &&
                session.autoButtonLabel.isNotBlank() && autoIntent != null
    }

    /** Свёрнутый вид уведомления. */
    fun collapsed(context: Context, frame: Frame): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.notification_tunnel_collapsed)
        val session = frame.session
        val stats = frame.stats

        views.setTextViewText(
            R.id.tunnel_collapsed_name,
            if (frame.public) frame.statusText else session.nodeName,
        )

        // Живая строка «↓ 8,4 · 12:34 · ↑ 1,2»: скорости по краям, время по центру.
        // Единицы измерения — только в развёрнутом виде, чтобы строка дышала.
        val showMetrics = frame.live && frame.notice.isEmpty()
        views.setViewVisibility(
            R.id.tunnel_collapsed_metrics,
            if (showMetrics) View.VISIBLE else View.GONE,
        )
        if (showMetrics) {
            val down = TunnelNotificationFormatter.speedNumber(stats.downloadBps, frame.locale)
            val up = TunnelNotificationFormatter.speedNumber(stats.uploadBps, frame.locale)
            views.setTextViewText(R.id.tunnel_collapsed_down, "$ARROW_DOWN $down")
            views.setTextViewText(R.id.tunnel_collapsed_up, "$ARROW_UP $up")
            val base = stats.connectedAtElapsed
            views.setChronometer(R.id.tunnel_collapsed_timer, base, null, base > 0L)
            views.setViewVisibility(
                R.id.tunnel_collapsed_timer,
                if (base > 0L) View.VISIBLE else View.INVISIBLE,
            )
            views.setTextColor(R.id.tunnel_collapsed_timer, qualityColor(context, stats.live.quality))
        }

        // Вместо живой строки: «Подключение…» либо короткое сообщение о failover.
        val line = when {
            frame.notice.isNotEmpty() -> frame.notice
            !frame.public && !frame.live -> frame.statusText
            else -> ""
        }
        views.setViewVisibility(
            R.id.tunnel_collapsed_status,
            if (line.isEmpty()) View.GONE else View.VISIBLE,
        )
        if (line.isNotEmpty()) views.setTextViewText(R.id.tunnel_collapsed_status, line)

        views.setContentDescription(R.id.tunnel_collapsed_stop, session.stopLabel)
        views.setOnClickPendingIntent(R.id.tunnel_collapsed_stop, frame.stopIntent)
        frame.openIntent?.let { views.setOnClickPendingIntent(R.id.tunnel_collapsed_body, it) }
        return views
    }

    /** Развёрнутый вид уведомления. */
    fun expanded(context: Context, frame: Frame): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.notification_tunnel_expanded)
        val session = frame.session

        // Заголовок: сервер; на экране блокировки — только статус.
        views.setTextViewText(
            R.id.tunnel_expanded_name,
            if (frame.public) frame.statusText else session.nodeName,
        )
        // Под названием: сообщение о failover → «Страна · Авто · Протокол» →
        // «Подключение…» (пока туннель поднимается).
        val subtitle = when {
            frame.public -> ""
            frame.notice.isNotEmpty() -> frame.notice
            !frame.live -> frame.statusText
            else -> frame.details
        }
        views.setTextViewText(R.id.tunnel_expanded_details, subtitle)
        views.setViewVisibility(
            R.id.tunnel_expanded_details,
            if (subtitle.isEmpty()) View.GONE else View.VISIBLE,
        )

        views.setViewVisibility(
            R.id.tunnel_expanded_metrics,
            if (frame.live) View.VISIBLE else View.GONE,
        )
        if (frame.live) {
            bindMetrics(context, views, frame)
            bindTimer(context, views, frame)
        }

        // «Авто»: вернуть автоматический выбор канала, если он закреплён вручную.
        views.setViewVisibility(
            R.id.tunnel_expanded_auto,
            if (frame.showAuto) View.VISIBLE else View.GONE,
        )
        if (frame.showAuto) {
            views.setTextViewText(R.id.tunnel_expanded_auto_label, session.autoButtonLabel)
            views.setContentDescription(R.id.tunnel_expanded_auto, session.autoButtonLabel)
            views.setOnClickPendingIntent(R.id.tunnel_expanded_auto, frame.autoIntent)
        }

        views.setTextViewText(R.id.tunnel_expanded_stop_label, session.stopLabel)
        views.setContentDescription(R.id.tunnel_expanded_stop, session.stopLabel)
        views.setOnClickPendingIntent(R.id.tunnel_expanded_stop, frame.stopIntent)
        frame.openIntent?.let { views.setOnClickPendingIntent(R.id.tunnel_expanded_server, it) }
        return views
    }

    /** Плитка: скорость сверху, под ней единица и объём за сессию. */
    private fun bindMetrics(context: Context, views: RemoteViews, frame: Frame) {
        val session = frame.session
        val stats = frame.stats
        val locale = frame.locale
        val unit = session.speedUnit

        val down = TunnelNotificationFormatter.speedNumber(stats.downloadBps, locale)
        val up = TunnelNotificationFormatter.speedNumber(stats.uploadBps, locale)
        val downTotal = TunnelNotificationFormatter.bytes(stats.downloadTotal, session.byteUnits, locale)
        val upTotal = TunnelNotificationFormatter.bytes(stats.uploadTotal, session.byteUnits, locale)

        views.setTextViewText(R.id.tunnel_expanded_down, "$ARROW_DOWN $down")
        views.setTextViewText(R.id.tunnel_expanded_up, "$ARROW_UP $up")
        views.setTextViewText(R.id.tunnel_expanded_down_total, "$unit · $downTotal")
        views.setTextViewText(R.id.tunnel_expanded_up_total, "$unit · $upTotal")

        // Под временем: тревожное состояние канала, иначе задержка, иначе статус.
        val quality = stats.live.quality
        val ping = stats.live.pingMs
        val caption = when {
            quality == TunnelQuality.BAD && session.qualityBad.isNotBlank() -> session.qualityBad
            quality == TunnelQuality.DEGRADED && session.qualityDegraded.isNotBlank() ->
                session.qualityDegraded
            ping >= 0 -> "$ping ${session.pingUnit}"
            else -> frame.statusText
        }
        views.setTextViewText(R.id.tunnel_expanded_status, caption)
        views.setTextColor(
            R.id.tunnel_expanded_status,
            if (quality == TunnelQuality.GOOD) {
                context.getColor(R.color.fetu_text_muted)
            } else {
                qualityColor(context, quality)
            },
        )
    }

    /** Таймер сессии тикает на стороне системы — уведомление не перерисовывается. */
    private fun bindTimer(context: Context, views: RemoteViews, frame: Frame) {
        val base = frame.stats.connectedAtElapsed
        views.setChronometer(R.id.tunnel_expanded_timer, base, null, base > 0L)
        views.setViewVisibility(
            R.id.tunnel_expanded_timer,
            if (base > 0L) View.VISIBLE else View.INVISIBLE,
        )
        views.setTextColor(R.id.tunnel_expanded_timer, qualityColor(context, frame.stats.live.quality))
    }

    /** Цвет таймера по качеству канала: зелёный, янтарный, красный. */
    private fun qualityColor(context: Context, quality: TunnelQuality): Int =
        context.getColor(
            when (quality) {
                TunnelQuality.GOOD -> R.color.fetu_brand
                TunnelQuality.DEGRADED -> R.color.fetu_connecting
                TunnelQuality.BAD -> R.color.fetu_danger
            },
        )
}
