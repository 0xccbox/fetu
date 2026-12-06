package com.fetu.app.notification

/**
 * Копит объём трафика за сессию поверх счётчиков ядра.
 *
 * Счётчики sing-box считаются с запуска экземпляра ядра и обнуляются при
 * live-reload (смена канала, правила). Накопитель замечает «откат» счётчика
 * и прибавляет прежнее значение к базе, поэтому объём в шторке и в приложении
 * не падает до нуля при Zero-Drop переключениях.
 */
class TrafficAccumulator {

    private var uploadBase = 0L
    private var downloadBase = 0L
    private var lastRawUpload = 0L
    private var lastRawDownload = 0L

    /** Суммарно отправлено за сессию, байты. */
    val uploadTotal: Long
        @Synchronized get() = uploadBase + lastRawUpload

    /** Суммарно получено за сессию, байты. */
    val downloadTotal: Long
        @Synchronized get() = downloadBase + lastRawDownload

    /**
     * Учитывает очередной отсчёт ядра ([rawUpload], [rawDownload] — байты с
     * запуска текущего экземпляра ядра).
     */
    @Synchronized
    fun update(rawUpload: Long, rawDownload: Long) {
        if (rawUpload < lastRawUpload) uploadBase += lastRawUpload
        if (rawDownload < lastRawDownload) downloadBase += lastRawDownload
        lastRawUpload = rawUpload.coerceAtLeast(0L)
        lastRawDownload = rawDownload.coerceAtLeast(0L)
    }

    /** Начинает новую сессию: туннель остановлен или поднят заново. */
    @Synchronized
    fun reset() {
        uploadBase = 0L
        downloadBase = 0L
        lastRawUpload = 0L
        lastRawDownload = 0L
    }
}
