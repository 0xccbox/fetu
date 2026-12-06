package com.fetu.app.notification

import android.app.Notification
import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.util.Log
import java.util.Locale

/**
 * Ведёт постоянное уведомление VPN: что показывать и когда перерисовывать.
 *
 * Хранит данные узла ([session]), качество канала и короткое сообщение от
 * Flutter, гасит одинаковые кадры и обновления при выключенном экране
 * ([NotificationRefreshGate]). Сервис только сообщает состояние туннеля.
 *
 * [metrics] — последние метрики ядра, [connectedAt] — момент подъёма туннеля
 * (`elapsedRealtime`), [status] — статус сервиса (`connected`, `connecting`,
 * `disconnected`, `error`).
 */
class TunnelNotificationPresenter(
    private val context: Context,
    private val metrics: () -> Map<String, Any>,
    private val connectedAt: () -> Long,
    private val status: () -> String,
) {
    /** Данные узла и подписи для уведомления. */
    @Volatile
    var session: TunnelNotificationSession = TunnelNotificationSession.default

    private val gate = NotificationRefreshGate()
    private val handler = Handler(Looper.getMainLooper())
    private val expireNoticeTask = Runnable { refresh(force = true) }

    @Volatile
    private var liveInfo: TunnelLiveInfo = TunnelLiveInfo.empty

    /** Момент (`elapsedRealtime`), до которого показывается [TunnelLiveInfo.notice]. */
    @Volatile
    private var noticeUntil = 0L

    @Volatile
    private var lastPostAt = 0L

    /** Включение и выключение экрана: в фоне без экрана шторку не перерисовываем. */
    private val screenReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            when (intent.action) {
                Intent.ACTION_SCREEN_OFF -> gate.screenOn = false
                Intent.ACTION_SCREEN_ON -> {
                    gate.screenOn = true
                    if (status() != STATUS_DISCONNECTED) refresh(force = true)
                }
            }
        }
    }

    /** Начинает следить за состоянием экрана. */
    fun start() {
        val power = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
        gate.screenOn = power?.isInteractive ?: true
        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_ON)
            addAction(Intent.ACTION_SCREEN_OFF)
        }
        try {
            context.registerReceiver(screenReceiver, filter)
        } catch (e: Exception) {
            Log.w(TAG, "Screen receiver unavailable: ${e.javaClass.simpleName}")
        }
    }

    /** Прекращает следить за экраном и отменяет отложенные обновления. */
    fun stop() {
        try {
            context.unregisterReceiver(screenReceiver)
        } catch (_: Exception) {
            // Приёмник не был зарегистрирован.
        }
        handler.removeCallbacks(expireNoticeTask)
    }

    /**
     * Принимает JSON-снимок сессии (узел, подписи).
     *
     * Returns: `true`, если снимок разобран и применён.
     */
    fun applySession(raw: String?): Boolean {
        val parsed = TunnelNotificationSession.fromJson(raw) ?: return false
        session = parsed
        return true
    }

    /**
     * Принимает от Flutter качество канала, задержку и короткое сообщение.
     *
     * Сообщение показывается [NOTICE_VISIBLE_MS] и гаснет само: для этого
     * планируется отложенная перерисовка.
     */
    fun applyLive(raw: String?) {
        val info = TunnelLiveInfo.fromJson(raw) ?: return
        val isNewNotice = info.notice.isNotBlank() && info.notice != liveInfo.notice
        liveInfo = info
        if (isNewNotice) {
            noticeUntil = SystemClock.elapsedRealtime() + NOTICE_VISIBLE_MS
            handler.removeCallbacks(expireNoticeTask)
            handler.postDelayed(expireNoticeTask, NOTICE_VISIBLE_MS)
        }
    }

    /** Сбрасывает живые данные и память кадра (туннель остановлен или поднят заново). */
    fun reset() {
        liveInfo = TunnelLiveInfo.empty
        noticeUntil = 0L
        handler.removeCallbacks(expireNoticeTask)
        gate.reset()
    }

    /** Первое уведомление для `startForeground`: «Подключение…», без метрик. */
    fun initialNotification(): Notification = TunnelNotificationFactory.build(
        context,
        session,
        TunnelDisplayStatus.CONNECTING,
        TunnelLiveStats.empty,
    )

    /**
     * Перерисовывает уведомление под текущее состояние и метрики.
     *
     * [force] — обязательное обновление (смена статуса, сервера, качества,
     * включение экрана). Обычные обновления проходят через
     * [NotificationRefreshGate]: одинаковый кадр и кадр при выключенном
     * экране пропускаются.
     */
    @Synchronized
    fun refresh(force: Boolean = false) {
        if (!force && !gate.screenOn) return
        val now = SystemClock.elapsedRealtime()
        val stats = currentStats(now)
        val displayStatus = if (status() == STATUS_CONNECTED) {
            TunnelDisplayStatus.CONNECTED
        } else {
            TunnelDisplayStatus.CONNECTING
        }
        if (!gate.shouldPost(frameKey(displayStatus, stats), now, force)) return

        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return
        lastPostAt = now
        try {
            val notification = TunnelNotificationFactory.build(context, session, displayStatus, stats)
            manager.notify(TunnelNotificationFactory.NOTIFICATION_ID, notification)
        } catch (e: Exception) {
            Log.w(TAG, "Notification update skipped: ${e.javaClass.simpleName}")
        }
    }

    /** Обновляет скорости в шторке не чаще, чем раз в [REFRESH_INTERVAL_MS]. */
    fun refreshThrottled() {
        if (!gate.screenOn || status() != STATUS_CONNECTED) return
        if (SystemClock.elapsedRealtime() - lastPostAt < REFRESH_INTERVAL_MS) return
        refresh()
    }

    private fun currentStats(now: Long): TunnelLiveStats {
        val map = metrics()
        return TunnelLiveStats(
            downloadBps = (map["downloadSpeed"] as? Number)?.toLong() ?: 0L,
            uploadBps = (map["uploadSpeed"] as? Number)?.toLong() ?: 0L,
            downloadTotal = (map["downloadBytes"] as? Number)?.toLong() ?: 0L,
            uploadTotal = (map["uploadBytes"] as? Number)?.toLong() ?: 0L,
            connectedAtElapsed = connectedAt(),
            live = liveInfo,
            noticeActive = liveInfo.notice.isNotBlank() && now < noticeUntil,
        )
    }

    /**
     * Ключ кадра: всё, что видно на экране. Скорости и объёмы берутся в том
     * виде, в каком их увидит пользователь («8,4», «124 МБ»), поэтому
     * незаметные глазу колебания не вызывают перерисовку.
     */
    private fun frameKey(displayStatus: TunnelDisplayStatus, stats: TunnelLiveStats): String {
        val locale = Locale.ROOT
        val units = session.byteUnits
        return listOf(
            displayStatus.name,
            session.hashCode().toString(),
            TunnelNotificationFormatter.speedNumber(stats.downloadBps, locale),
            TunnelNotificationFormatter.speedNumber(stats.uploadBps, locale),
            TunnelNotificationFormatter.bytes(stats.downloadTotal, units, locale),
            TunnelNotificationFormatter.bytes(stats.uploadTotal, units, locale),
            stats.connectedAtElapsed.toString(),
            stats.live.quality.name,
            stats.live.pingMs.toString(),
            if (stats.noticeActive) stats.live.notice else "",
        ).joinToString("|")
    }

    private companion object {
        const val TAG = "TunnelNotification"
        const val STATUS_CONNECTED = "connected"
        const val STATUS_DISCONNECTED = "disconnected"
        const val REFRESH_INTERVAL_MS = 2_000L
        const val NOTICE_VISIBLE_MS = 6_000L
    }
}
