package com.fetu.app.notification

/**
 * Качество канала для окраски таймера в шторке.
 *
 * Оценку считает Flutter (задержка Real-Delay, failover) и присылает
 * строкой `good` / `degraded` / `bad`.
 */
enum class TunnelQuality {
    /** Всё хорошо — зелёный. */
    GOOD,

    /** Канал нестабилен — янтарный. */
    DEGRADED,

    /** Трафик не идёт — красный. */
    BAD;

    companion object {
        /** Разбирает значение из Flutter; неизвестное считается хорошим (без ложных тревог). */
        fun parse(raw: String?): TunnelQuality = when (raw) {
            "degraded" -> DEGRADED
            "bad" -> BAD
            else -> GOOD
        }
    }
}

/**
 * Живая информация о канале от Flutter: качество, задержка и короткое
 * сообщение («Переключение на …»), которое показывается несколько секунд.
 */
data class TunnelLiveInfo(
    val quality: TunnelQuality = TunnelQuality.GOOD,
    /** Задержка в мс; `-1` — ещё не измерена. */
    val pingMs: Int = UNKNOWN_PING,
    val notice: String = "",
) {
    companion object {
        const val UNKNOWN_PING = -1

        /** Данные до первого сообщения от Flutter. */
        val empty = TunnelLiveInfo()

        /** Разбирает JSON `{quality, pingMs, notice}`; битые данные → `null`. */
        fun fromJson(raw: String?): TunnelLiveInfo? {
            if (raw.isNullOrBlank()) return null
            return try {
                val json = org.json.JSONObject(raw)
                TunnelLiveInfo(
                    quality = TunnelQuality.parse(json.optString("quality")),
                    pingMs = json.optInt("pingMs", UNKNOWN_PING),
                    notice = json.optString("notice"),
                )
            } catch (_: Exception) {
                null
            }
        }
    }
}

/**
 * Живые показатели туннеля для перерисовки уведомления.
 *
 * Скорости — байты в секунду, объёмы — байты за сессию,
 * [connectedAtElapsed] — `SystemClock.elapsedRealtime()` момента подключения
 * (0 — туннель ещё не поднят, таймер скрыт).
 */
data class TunnelLiveStats(
    val downloadBps: Long = 0L,
    val uploadBps: Long = 0L,
    val downloadTotal: Long = 0L,
    val uploadTotal: Long = 0L,
    val connectedAtElapsed: Long = 0L,
    val live: TunnelLiveInfo = TunnelLiveInfo.empty,
    /** Показывать ли сейчас короткое сообщение [TunnelLiveInfo.notice]. */
    val noticeActive: Boolean = false,
) {
    companion object {
        /** Пустые показатели: туннель поднимается или данных ещё нет. */
        val empty = TunnelLiveStats()
    }
}
