package com.fetu.app.notification

/**
 * Решает, нужно ли перерисовывать уведомление.
 *
 * Экономит батарею постоянного сервиса: одинаковый кадр не отправляется
 * повторно, а при выключенном экране периодические обновления (скорости)
 * пропускаются — шторку всё равно никто не видит. Принудительные обновления
 * (смена статуса, сервера, включение экрана) проходят всегда.
 */
class NotificationRefreshGate(
    private val minIntervalMs: Long = DEFAULT_MIN_INTERVAL_MS,
) {
    private var lastKey: String? = null
    private var lastAtMs = Long.MIN_VALUE

    /** Включён ли экран (при выключенном периодические обновления пропускаются). */
    @Volatile
    var screenOn: Boolean = true

    /**
     * Проверяет, нужно ли отправлять кадр с ключом [key] в момент [nowMs].
     *
     * [force] — обязательное обновление (игнорирует интервал и состояние
     * экрана, но не отправляет побайтно одинаковый кадр).
     *
     * Returns: `true`, если кадр нужно показать; ключ тогда запоминается.
     */
    @Synchronized
    fun shouldPost(key: String, nowMs: Long, force: Boolean): Boolean {
        if (key == lastKey) return false
        if (!force) {
            if (!screenOn) return false
            if (lastAtMs != Long.MIN_VALUE && nowMs - lastAtMs < minIntervalMs) return false
        }
        lastKey = key
        lastAtMs = nowMs
        return true
    }

    /** Сбрасывает память кадра (например, после перезапуска уведомления). */
    @Synchronized
    fun reset() {
        lastKey = null
        lastAtMs = Long.MIN_VALUE
    }

    companion object {
        /** Минимальный интервал между периодическими обновлениями, мс. */
        const val DEFAULT_MIN_INTERVAL_MS = 2_000L
    }
}
