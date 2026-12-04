package com.fetu.app.notification

/**
 * Снимок сессии для системного уведомления о работе VPN.
 *
 * Приходит из Flutter (`TunnelNotificationPayload`) при подключении и при
 * смене узла: имя выбранного сервера, подпись протокола и локализованные
 * строки. Уведомление рисуется нативно и живёт без запущенного Flutter,
 * поэтому все подписи хранятся здесь.
 */
data class TunnelNotificationSession(
    val nodeName: String,
    val protocolLabel: String,
    val statusConnected: String,
    val statusConnecting: String,
    val stopLabel: String,
    val speedUnit: String,
    val languageTag: String,
) {
    /** Подпись статуса для текущего состояния туннеля. */
    fun statusLabel(status: TunnelDisplayStatus): String = when (status) {
        TunnelDisplayStatus.CONNECTED -> statusConnected
        TunnelDisplayStatus.CONNECTING -> statusConnecting
    }

    companion object {
        private const val FALLBACK_NODE = "VPN"
        private const val FALLBACK_PROTOCOL = ""
        private const val FALLBACK_CONNECTED = "VPN is on"
        private const val FALLBACK_CONNECTING = "Connecting…"
        private const val FALLBACK_STOP = "Stop"
        private const val FALLBACK_UNIT = "Mbps"
        private const val FALLBACK_LANGUAGE = "ru"

        /** Данные до первого снимка из Flutter. */
        val default = TunnelNotificationSession(
            nodeName = FALLBACK_NODE,
            protocolLabel = FALLBACK_PROTOCOL,
            statusConnected = FALLBACK_CONNECTED,
            statusConnecting = FALLBACK_CONNECTING,
            stopLabel = FALLBACK_STOP,
            speedUnit = FALLBACK_UNIT,
            languageTag = FALLBACK_LANGUAGE,
        )

        /**
         * Разбирает JSON-снимок сессии.
         *
         * Returns: снимок или `null`, если данные битые/пустые.
         */
        fun fromJson(raw: String?): TunnelNotificationSession? {
            if (raw.isNullOrBlank()) return null
            return try {
                val json = org.json.JSONObject(raw)
                TunnelNotificationSession(
                    nodeName = json.optString("nodeName").ifBlank { FALLBACK_NODE },
                    protocolLabel = json.optString("protocolLabel"),
                    statusConnected = json.optString("statusConnected")
                        .ifBlank { FALLBACK_CONNECTED },
                    statusConnecting = json.optString("statusConnecting")
                        .ifBlank { FALLBACK_CONNECTING },
                    stopLabel = json.optString("stopLabel").ifBlank { FALLBACK_STOP },
                    speedUnit = json.optString("speedUnit").ifBlank { FALLBACK_UNIT },
                    languageTag = json.optString("languageTag").ifBlank { FALLBACK_LANGUAGE },
                )
            } catch (_: Exception) {
                null
            }
        }
    }
}

/** Состояние туннеля, отображаемое в уведомлении. */
enum class TunnelDisplayStatus {
    /** Туннель поднимается. */
    CONNECTING,

    /** Туннель работает. */
    CONNECTED,
}
