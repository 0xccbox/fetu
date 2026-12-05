package com.fetu.app.notification

import org.json.JSONArray
import org.json.JSONObject

/** Вариант переключения протокола в развёрнутом уведомлении. */
data class TunnelProtocolOption(
    val id: String,
    val label: String,
    val active: Boolean,
)

/**
 * Снимок сессии для системного уведомления о работе VPN.
 *
 * Приходит из Flutter (`TunnelNotificationPayload`) при подключении и при
 * смене узла: имя выбранного сервера, подпись протокола, доступные варианты
 * каналов и локализованные строки. Уведомление рисуется нативно и живёт без
 * запущенного Flutter, поэтому все подписи хранятся здесь.
 */
data class TunnelNotificationSession(
    val nodeName: String,
    val protocolLabel: String,
    val statusConnected: String,
    val statusConnecting: String,
    val stopLabel: String,
    val speedUnit: String,
    val languageTag: String,
    /** ISO-код страны узла (`DE`); пусто, если провайдер его не дал. */
    val countryCode: String = "",
    /** Подпись режима «Авто»; пусто, если канал закреплён вручную. */
    val autoLabel: String = "",
    /** Единицы объёма через запятую: `Б,КБ,МБ,ГБ`. */
    val byteUnits: String = FALLBACK_BYTE_UNITS,
    /** Единица задержки: `мс` / `ms`. */
    val pingUnit: String = "ms",
    /** Подпись состояния «Нестабильно». */
    val qualityDegraded: String = "",
    /** Подпись состояния «Нет связи». */
    val qualityBad: String = "",
    /** Подпись кнопки возврата в режим «Авто». */
    val autoButtonLabel: String = "",
    /** Подпись колонки таймера, пока не измерена задержка (`Время` / `Time`). */
    val timeLabel: String = "",
    /** Чипы переключения протокола в шторке («Авто» + каналы узла). */
    val protocolOptions: List<TunnelProtocolOption> = emptyList(),
) {
    /** Подпись статуса для текущего состояния туннеля. */
    fun statusLabel(status: TunnelDisplayStatus): String = when (status) {
        TunnelDisplayStatus.CONNECTED -> statusConnected
        TunnelDisplayStatus.CONNECTING -> statusConnecting
    }

    /** Сериализует снимок обратно в JSON (для зашифрованного хранилища конфига). */
    fun toJson(): String {
        val json = JSONObject()
        json.put("nodeName", nodeName)
        json.put("protocolLabel", protocolLabel)
        json.put("statusConnected", statusConnected)
        json.put("statusConnecting", statusConnecting)
        json.put("stopLabel", stopLabel)
        json.put("speedUnit", speedUnit)
        json.put("languageTag", languageTag)
        json.put("countryCode", countryCode)
        json.put("autoLabel", autoLabel)
        json.put("byteUnits", byteUnits)
        json.put("pingUnit", pingUnit)
        json.put("qualityDegraded", qualityDegraded)
        json.put("qualityBad", qualityBad)
        json.put("autoButtonLabel", autoButtonLabel)
        json.put("timeLabel", timeLabel)
        if (protocolOptions.isNotEmpty()) {
            val array = JSONArray()
            for (option in protocolOptions) {
                array.put(
                    JSONObject().apply {
                        put("id", option.id)
                        put("label", option.label)
                        put("active", option.active)
                    },
                )
            }
            json.put("protocolOptions", array)
        }
        return json.toString()
    }

    companion object {
        const val FALLBACK_BYTE_UNITS = "B,KB,MB,GB"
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
                val json = JSONObject(raw)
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
                    countryCode = json.optString("countryCode"),
                    autoLabel = json.optString("autoLabel"),
                    byteUnits = json.optString("byteUnits").ifBlank { FALLBACK_BYTE_UNITS },
                    pingUnit = json.optString("pingUnit").ifBlank { "ms" },
                    qualityDegraded = json.optString("qualityDegraded"),
                    qualityBad = json.optString("qualityBad"),
                    autoButtonLabel = json.optString("autoButtonLabel"),
                    timeLabel = json.optString("timeLabel"),
                    protocolOptions = parseProtocolOptions(json.optJSONArray("protocolOptions")),
                )
            } catch (_: Exception) {
                null
            }
        }

        private fun parseProtocolOptions(array: JSONArray?): List<TunnelProtocolOption> {
            if (array == null || array.length() == 0) return emptyList()
            val list = ArrayList<TunnelProtocolOption>(array.length())
            for (i in 0 until array.length()) {
                val item = array.optJSONObject(i) ?: continue
                val id = item.optString("id").trim()
                val label = item.optString("label").trim()
                if (id.isEmpty() || label.isEmpty()) continue
                list.add(TunnelProtocolOption(id = id, label = label, active = item.optBoolean("active")))
            }
            return list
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
