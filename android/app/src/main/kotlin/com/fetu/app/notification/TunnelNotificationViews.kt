package com.fetu.app.notification

import android.app.PendingIntent
import android.content.Context
import android.view.View
import android.widget.RemoteViews
import com.fetu.app.QuickActions
import com.fetu.app.R
import java.util.Locale

/**
 * Собирает свёрнутый и развёрнутый `RemoteViews` уведомления VPN.
 *
 * Свёрнутый вид: статус-точка + сервер · время, ниже `↑ отдача · ↓ загрузка`,
 * справа кнопка «Стоп». Развёрнутый вид: сервер + статус-бейдж справа,
 * дашборд `отдача | время | загрузка`, фиксированные чипы выбора протокола
 * и яркая кнопка «Стоп» по ширине блока (без дублирования протокола в шапке).
 */
internal object TunnelNotificationViews {

    private const val ARROW_DOWN = "↓"
    private const val ARROW_UP = "↑"

    private val CHIP_IDS = intArrayOf(
        R.id.tunnel_proto_0,
        R.id.tunnel_proto_1,
        R.id.tunnel_proto_2,
        R.id.tunnel_proto_3,
    )

    private val GAP_IDS = intArrayOf(
        R.id.tunnel_proto_gap_0,
        R.id.tunnel_proto_gap_1,
        R.id.tunnel_proto_gap_2,
    )

    /** Всё, что нужно для отрисовки одного кадра уведомления. */
    class Frame(
        val session: TunnelNotificationSession,
        val status: TunnelDisplayStatus,
        val stats: TunnelLiveStats,
        /** Обезличенная версия для экрана блокировки (без сервера и метрик). */
        val public: Boolean,
        val stopIntent: PendingIntent,
        val openIntent: PendingIntent?,
    ) {
        val locale: Locale = Locale.forLanguageTag(session.languageTag)
        val statusText: String = session.statusLabel(status)
        val live: Boolean = !public && status == TunnelDisplayStatus.CONNECTED
        val country: String = TunnelNotificationFormatter.countryName(session.countryCode, locale)
        val hasProtocolChips: Boolean = live && session.protocolOptions.size >= 2

        /** Короткое сообщение (failover), пока оно актуально. */
        val notice: String =
            if (live && stats.noticeActive) stats.live.notice else ""
    }

    /** Свёрнутый вид уведомления. */
    fun collapsed(context: Context, frame: Frame): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.notification_tunnel_collapsed)
        val session = frame.session
        val stats = frame.stats

        val dotColor = indicatorColor(context, frame)
        views.setInt(R.id.tunnel_collapsed_dot, "setColorFilter", dotColor)
        views.setTextViewText(
            R.id.tunnel_collapsed_name,
            if (frame.public) frame.statusText else session.nodeName,
        )

        val showMetrics = frame.live && frame.notice.isEmpty()
        views.setViewVisibility(
            R.id.tunnel_collapsed_metrics,
            if (showMetrics) View.VISIBLE else View.GONE,
        )
        if (showMetrics) {
            val up = TunnelNotificationFormatter.speedNumber(stats.uploadBps, frame.locale)
            val down = TunnelNotificationFormatter.speedNumber(stats.downloadBps, frame.locale)
            views.setTextViewText(R.id.tunnel_collapsed_up, "$ARROW_UP $up")
            views.setTextViewText(R.id.tunnel_collapsed_down, "$ARROW_DOWN $down")
            val base = stats.connectedAtElapsed
            views.setChronometer(R.id.tunnel_collapsed_timer, base, null, base > 0L)
            views.setViewVisibility(
                R.id.tunnel_collapsed_timer,
                if (base > 0L) View.VISIBLE else View.INVISIBLE,
            )
            views.setTextColor(R.id.tunnel_collapsed_timer, qualityColor(context, stats.live.quality))
        }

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

        views.setViewVisibility(
            R.id.tunnel_collapsed_stop,
            if (frame.public) View.GONE else View.VISIBLE,
        )
        if (!frame.public) {
            views.setContentDescription(R.id.tunnel_collapsed_stop, session.stopLabel)
            views.setOnClickPendingIntent(R.id.tunnel_collapsed_stop, frame.stopIntent)
        }
        frame.openIntent?.let { views.setOnClickPendingIntent(R.id.tunnel_collapsed_body, it) }
        return views
    }

    /** Развёрнутый вид уведомления. */
    fun expanded(context: Context, frame: Frame): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.notification_tunnel_expanded)
        val session = frame.session

        views.setTextViewText(
            R.id.tunnel_expanded_name,
            if (frame.public) frame.statusText else session.nodeName,
        )

        val subtitle = expandedSubtitle(frame)
        views.setTextViewText(R.id.tunnel_expanded_details, subtitle)
        views.setViewVisibility(
            R.id.tunnel_expanded_details,
            if (subtitle.isEmpty()) View.GONE else View.VISIBLE,
        )

        bindBadge(context, views, frame)

        views.setViewVisibility(
            R.id.tunnel_expanded_metrics,
            if (frame.live) View.VISIBLE else View.GONE,
        )
        if (frame.live) {
            bindMetrics(context, views, frame)
            bindTimer(context, views, frame)
        }

        bindProtocolChips(context, views, frame)

        views.setViewVisibility(
            R.id.tunnel_expanded_stop,
            if (frame.public) View.GONE else View.VISIBLE,
        )
        if (!frame.public) {
            views.setTextViewText(R.id.tunnel_expanded_stop_label, session.stopLabel)
            views.setContentDescription(R.id.tunnel_expanded_stop, session.stopLabel)
            views.setOnClickPendingIntent(R.id.tunnel_expanded_stop, frame.stopIntent)
        }

        frame.openIntent?.let { views.setOnClickPendingIntent(R.id.tunnel_expanded_server, it) }
        return views
    }

    /**
     * Подзаголовок в развёрнутом виде: сообщение о failover, «Подключение…»
     * либо только страна, если её нет в названии узла (без «Авто» и протокола).
     */
    private fun expandedSubtitle(frame: Frame): String {
        if (frame.public) return ""
        if (frame.notice.isNotEmpty()) return frame.notice
        if (!frame.live) return frame.statusText
        return if (frame.country.isNotBlank() &&
            !frame.session.nodeName.contains(frame.country, ignoreCase = true)
        ) {
            frame.country
        } else {
            ""
        }
    }

    private fun bindBadge(context: Context, views: RemoteViews, frame: Frame) {
        if (frame.public) {
            views.setViewVisibility(R.id.tunnel_expanded_badge, View.GONE)
            return
        }
        views.setViewVisibility(R.id.tunnel_expanded_badge, View.VISIBLE)
        val quality = frame.stats.live.quality
        val session = frame.session
        val (bgRes, color, label) = when {
            !frame.live -> Triple(
                R.drawable.bg_status_pill_warn,
                context.getColor(R.color.fetu_connecting),
                frame.statusText,
            )
            quality == TunnelQuality.BAD -> Triple(
                R.drawable.bg_status_pill_bad,
                context.getColor(R.color.fetu_danger),
                session.qualityBad.ifBlank { frame.statusText },
            )
            quality == TunnelQuality.DEGRADED -> Triple(
                R.drawable.bg_status_pill_warn,
                context.getColor(R.color.fetu_connecting),
                session.qualityDegraded.ifBlank { frame.statusText },
            )
            else -> Triple(
                R.drawable.bg_status_pill_good,
                context.getColor(R.color.fetu_brand),
                frame.statusText,
            )
        }
        views.setInt(R.id.tunnel_expanded_badge, "setBackgroundResource", bgRes)
        views.setInt(R.id.tunnel_expanded_badge_dot, "setColorFilter", color)
        views.setTextViewText(R.id.tunnel_expanded_badge_text, label)
        views.setTextColor(R.id.tunnel_expanded_badge_text, color)
    }

    /** Плитка: отдача слева | время по центру | загрузка справа (как в приложении). */
    private fun bindMetrics(context: Context, views: RemoteViews, frame: Frame) {
        val session = frame.session
        val stats = frame.stats
        val locale = frame.locale
        val unit = session.speedUnit

        val up = TunnelNotificationFormatter.speedNumber(stats.uploadBps, locale)
        val down = TunnelNotificationFormatter.speedNumber(stats.downloadBps, locale)
        val upTotal = TunnelNotificationFormatter.bytes(stats.uploadTotal, session.byteUnits, locale)
        val downTotal = TunnelNotificationFormatter.bytes(stats.downloadTotal, session.byteUnits, locale)

        views.setTextViewText(R.id.tunnel_expanded_up, "$ARROW_UP $up")
        views.setTextViewText(R.id.tunnel_expanded_down, "$ARROW_DOWN $down")
        views.setTextViewText(R.id.tunnel_expanded_up_total, "$unit · $upTotal")
        views.setTextViewText(R.id.tunnel_expanded_down_total, "$unit · $downTotal")

        val quality = stats.live.quality
        val ping = stats.live.pingMs
        val caption = when {
            quality == TunnelQuality.BAD && session.qualityBad.isNotBlank() -> session.qualityBad
            quality == TunnelQuality.DEGRADED && session.qualityDegraded.isNotBlank() ->
                session.qualityDegraded
            ping >= 0 -> "$ping ${session.pingUnit}"
            session.timeLabel.isNotBlank() -> session.timeLabel
            else -> ""
        }
        views.setTextViewText(R.id.tunnel_expanded_status, caption)
        views.setViewVisibility(
            R.id.tunnel_expanded_status,
            if (caption.isEmpty()) View.GONE else View.VISIBLE,
        )
        if (caption.isNotEmpty()) {
            views.setTextColor(
                R.id.tunnel_expanded_status,
                if (quality == TunnelQuality.GOOD) {
                    context.getColor(R.color.fetu_text_muted)
                } else {
                    qualityColor(context, quality)
                },
            )
        }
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

    /** Строка чипов быстрого выбора протокола («Авто» + доступные каналы узла). */
    private fun bindProtocolChips(context: Context, views: RemoteViews, frame: Frame) {
        val options = frame.session.protocolOptions
        val visible = frame.hasProtocolChips
        views.setViewVisibility(
            R.id.tunnel_expanded_protocols,
            if (visible) View.VISIBLE else View.GONE,
        )
        if (!visible) return

        val count = options.size.coerceAtMost(CHIP_IDS.size)
        val activeColor = context.getColor(R.color.fetu_brand)
        val idleColor = context.getColor(R.color.fetu_text_muted)
        for (i in CHIP_IDS.indices) {
            val chipId = CHIP_IDS[i]
            if (i < count) {
                val option = options[i]
                views.setViewVisibility(chipId, View.VISIBLE)
                views.setTextViewText(chipId, option.label)
                views.setTextColor(chipId, if (option.active) activeColor else idleColor)
                views.setInt(
                    chipId,
                    "setBackgroundResource",
                    if (option.active) R.drawable.bg_chip_active else R.drawable.bg_chip_idle,
                )
                views.setOnClickPendingIntent(
                    chipId,
                    QuickActions.pendingProtocol(context, i, option.id),
                )
            } else {
                views.setViewVisibility(chipId, View.GONE)
            }
            if (i > 0) {
                views.setViewVisibility(
                    GAP_IDS[i - 1],
                    if (i < count) View.VISIBLE else View.GONE,
                )
            }
        }
    }

    private fun indicatorColor(context: Context, frame: Frame): Int =
        if (frame.status == TunnelDisplayStatus.CONNECTING) {
            context.getColor(R.color.fetu_connecting)
        } else {
            qualityColor(context, frame.stats.live.quality)
        }

    /** Цвет индикатора по качеству канала: зелёный, янтарный, красный. */
    private fun qualityColor(context: Context, quality: TunnelQuality): Int =
        context.getColor(
            when (quality) {
                TunnelQuality.GOOD -> R.color.fetu_brand
                TunnelQuality.DEGRADED -> R.color.fetu_connecting
                TunnelQuality.BAD -> R.color.fetu_danger
            },
        )
}
