package com.fetu.app

import android.os.Handler
import android.os.Looper
import android.os.SystemClock

/**
 * Сериализует системные окна разрешений Android (`VpnService.prepare`,
 * `POST_NOTIFICATIONS` и запрос исключения из оптимизации батареи), чтобы
 * при первом подключении одно системное окно никогда не открывалось поверх другого.
 *
 * После закрытия диалога уведомлений и возврата активности в `onResume`
 * выдерживает короткую паузу [resumeSettleDelayMs], чтобы анимация закрытия
 * предыдущего системного окна гарантированно завершилась до старта следующего.
 */
internal class SystemPromptQueue(
    private val nowMs: () -> Long = { SystemClock.elapsedRealtime() },
    private val postDelayed: (Long, () -> Unit) -> Any = { delayMs, action ->
        val runnable = Runnable { action() }
        mainHandler.postDelayed(runnable, delayMs)
        runnable
    },
    private val cancelDelayed: (Any) -> Unit = { token ->
        (token as? Runnable)?.let { mainHandler.removeCallbacks(it) }
    },
    private val ttlMs: Long = DEFAULT_TTL_MS,
    private val resumeSettleDelayMs: Long = RESUME_SETTLE_DELAY_MS,
) {
    private data class PendingBatteryPrompt(
        val createdAtMs: Long,
        val launch: () -> Boolean,
        val deliver: (Boolean) -> Unit,
    )

    private var isResumed = false
    private var isVpnPromptOpen = false
    private var notificationPromptOpenedAtMs: Long? = null
    private var pendingBatteryPrompt: PendingBatteryPrompt? = null
    private var scheduledFlushToken: Any? = null

    /** Активность вернулась на передний план — можно запланировать отложенный запрос. */
    fun onResume() {
        isResumed = true
        scheduleFlushIfReady()
    }

    /** Активность ушла на паузу — отменяем отложенный старт, чтобы не звать окно в фоне. */
    fun onPause() {
        isResumed = false
        cancelScheduledFlush()
    }

    /** Состояние системного диалога VPN (`VpnService.prepare`). */
    fun onVpnPromptChanged(open: Boolean) {
        isVpnPromptOpen = open
        if (open) {
            cancelScheduledFlush()
        } else {
            scheduleFlushIfReady()
        }
    }

    /** Вызывается при открытии системного диалога `POST_NOTIFICATIONS`. */
    fun onNotificationPromptStarted() {
        notificationPromptOpenedAtMs = nowMs()
        cancelScheduledFlush()
    }

    /** Вызывается при получении ответа в `onRequestPermissionsResult`. */
    fun onNotificationPromptFinished() {
        notificationPromptOpenedAtMs = null
        scheduleFlushIfReady()
    }

    /**
     * Запускает запрос исключения из оптимизации батареи сразу, если активность
     * на экране и других системных окон нет, иначе ставит его в очередь до `onResume`.
     */
    fun requestBatteryOptimization(
        launch: () -> Boolean,
        deliver: (Boolean) -> Unit,
    ) {
        expireStale()
        if (canLaunchNow()) {
            cancelScheduledFlush()
            val shown = runCatching { launch() }.getOrDefault(false)
            deliver(shown)
            return
        }
        pendingBatteryPrompt?.deliver?.invoke(false)
        pendingBatteryPrompt = PendingBatteryPrompt(
            createdAtMs = nowMs(),
            launch = launch,
            deliver = deliver,
        )
    }

    /** Сбрасывает все отложенные запросы при уничтожении активности. */
    fun clear() {
        cancelScheduledFlush()
        notificationPromptOpenedAtMs = null
        isVpnPromptOpen = false
        val pending = pendingBatteryPrompt
        pendingBatteryPrompt = null
        pending?.deliver?.invoke(false)
    }

    private fun canLaunchNow(): Boolean =
        isResumed && !isVpnPromptOpen && notificationPromptOpenedAtMs == null

    private fun expireStale() {
        val now = nowMs()
        val notifAt = notificationPromptOpenedAtMs
        if (notifAt != null && now - notifAt > ttlMs) {
            notificationPromptOpenedAtMs = null
        }
        val pending = pendingBatteryPrompt
        if (pending != null && now - pending.createdAtMs > ttlMs) {
            pendingBatteryPrompt = null
            pending.deliver(false)
        }
    }

    private fun scheduleFlushIfReady() {
        expireStale()
        if (pendingBatteryPrompt == null || !canLaunchNow()) return
        if (scheduledFlushToken != null) return
        scheduledFlushToken = postDelayed(resumeSettleDelayMs) {
            scheduledFlushToken = null
            flushPendingIfReady()
        }
    }

    private fun flushPendingIfReady() {
        expireStale()
        val pending = pendingBatteryPrompt ?: return
        if (!canLaunchNow()) return
        pendingBatteryPrompt = null
        val shown = runCatching { pending.launch() }.getOrDefault(false)
        pending.deliver(shown)
    }

    private fun cancelScheduledFlush() {
        val token = scheduledFlushToken ?: return
        scheduledFlushToken = null
        cancelDelayed(token)
    }

    companion object {
        const val DEFAULT_TTL_MS = 120_000L
        const val RESUME_SETTLE_DELAY_MS = 250L

        private val mainHandler by lazy { Handler(Looper.getMainLooper()) }
    }
}
