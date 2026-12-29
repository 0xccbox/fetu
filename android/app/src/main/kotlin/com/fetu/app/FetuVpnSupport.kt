package com.fetu.app

import android.app.Notification
import android.app.Service
import android.content.Context
import android.content.pm.ServiceInfo
import android.os.Build
import android.util.Log
import java.util.concurrent.atomic.AtomicReference

/**
 * Чистые вспомогательные функции сервиса VPN: настройки Kill Switch,
 * обезличенный классификатор логов ядра и foreground.
 */
internal object FetuVpnSupport {
    private const val TAG = "FetuVpnService"
    private const val PREFS_NAME = "fetu_vpn_prefs"
    private const val KEY_KILL_SWITCH = "kill_switch_enabled"

    private val killSwitchCache = AtomicReference<Boolean?>(null)

    fun isKillSwitchEnabled(context: Context): Boolean {
        killSwitchCache.get()?.let { return it }
        val value = runCatching {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getBoolean(KEY_KILL_SWITCH, false)
        }.getOrDefault(false)
        killSwitchCache.compareAndSet(null, value)
        return killSwitchCache.get() ?: value
    }

    /** Call on the service executor so disk writes stay ordered with tunnel operations. */
    fun setKillSwitchEnabled(context: Context, enabled: Boolean): Boolean {
        // SharedPreferences changes its in-memory value even if the disk write fails.
        // Keep the last confirmed value in our own cache until commit succeeds.
        isKillSwitchEnabled(context)
        val saved = runCatching {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putBoolean(KEY_KILL_SWITCH, enabled)
                .commit()
        }.getOrDefault(false)
        if (saved) {
            killSwitchCache.set(enabled)
        } else {
            Log.w(TAG, "KILL_SWITCH_SAVE_FAILED")
        }
        return saved
    }

    /** Ключ ответа каналу Flutter: включён ли «Постоянный VPN». */
    const val KEY_SYSTEM_ALWAYS_ON = "alwaysOn"

    /** Ключ ответа каналу Flutter: включена ли блокировка без VPN. */
    const val KEY_SYSTEM_LOCKDOWN = "lockdown"

    /**
     * Статус системного Always-on VPN («Постоянный VPN» / «Блокировка без VPN»).
     *
     * Приоритет у живого VPN-сервиса (API 29+): он читает состояние напрямую
     * у системы. Резерв — настройки `Settings.Secure`, когда сервис не запущен.
     * `null` — статус неизвестен, UI его не показывает (честное «не знаем»).
     */
    fun systemVpnLockdownState(
        ownPackage: String,
        serviceState: Pair<Boolean, Boolean>?,
        settingsState: Pair<String?, Boolean>?,
    ): Map<String, Boolean>? = when {
        serviceState != null -> mapOf(
            KEY_SYSTEM_ALWAYS_ON to serviceState.first,
            KEY_SYSTEM_LOCKDOWN to (serviceState.first && serviceState.second),
        )
        settingsState != null -> mapOf(
            KEY_SYSTEM_ALWAYS_ON to (settingsState.first == ownPackage),
            KEY_SYSTEM_LOCKDOWN to (settingsState.first == ownPackage && settingsState.second),
        )
        else -> null
    }

    /** Конфиг сохранён с внешним модулем: без Flutter-супервизора его нельзя поднять. */
    const val RESTORE_MODULE_REQUIRED = "VPN_RESTORE_MODULE_REQUIRED"

    /** Стабильный код причины, по которой Android не смог восстановить туннель. */
    fun vaultBootFailureCode(result: VaultLoad): String = when (result) {
        VaultLoad.Missing -> "VPN_RESTORE_CONFIG_MISSING"
        VaultLoad.Unavailable -> "VPN_RESTORE_CONFIG_UNAVAILABLE"
        VaultLoad.Corrupt -> "VPN_RESTORE_CONFIG_CORRUPT"
        VaultLoad.KeyLost -> "VPN_RESTORE_KEY_LOST"
        is VaultLoad.Ready -> error("VPN configuration is available")
    }

    /** Классифицирует сообщение, уже отобранное ядром по уровню предупреждения или ошибки. */
    fun classifyCoreLogLine(raw: String?): String? {
        if (raw.isNullOrBlank()) return null
        val lower = raw.lowercase()
        return when {
            lower.contains("i/o timeout") ||
                lower.contains("handshake timeout") ||
                lower.contains("context deadline exceeded") ||
                lower.contains("timeout") -> "core_warn:handshake_timeout"
            lower.contains("tls") ||
                lower.contains("certificate") ||
                lower.contains("x509") ||
                lower.contains("reality") -> "core_warn:tls_error"
            lower.contains("authentication") ||
                lower.contains("unauthorized") ||
                lower.contains("bad password") ||
                lower.contains("invalid uuid") -> "core_warn:auth_failed"
            lower.contains("connection reset") ||
                lower.contains("broken pipe") ||
                lower.contains("eof") ||
                lower.contains("connection refused") -> "core_warn:connection_reset"
            lower.contains("network is unreachable") ||
                lower.contains("no route to host") ||
                lower.contains("unreachable") -> "core_warn:network_unreachable"
            lower.contains("route") || lower.contains("tun") -> "core_warn:route_failed"
            else -> null
        }
    }

    /**
     * Обезличенное описание ошибки ядра для локального диагностического logcat:
     * вырезает IP, домены, URL, UUID и секреты (инвариант приватности §4).
     */
    fun sanitizeCoreErrorDetail(raw: String?): String {
        if (raw.isNullOrBlank()) return "no_message"
        var s = raw.replace('\n', ' ').replace('\r', ' ')
        s = s.replace(
            Regex("""(https?|tls|wss?|quic|vless|hysteria2?|hy2|ss|trojan|anytls)://\S+""", RegexOption.IGNORE_CASE),
            "[url]",
        )
        s = s.replace(
            Regex("""\b[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\b"""),
            "[uuid]",
        )
        s = s.replace(Regex("""\b(?:\d{1,3}\.){3}\d{1,3}\b"""), "[ip]")
        s = s.replace(Regex("""(?:[0-9a-fA-F]{0,4}:){2,}[0-9a-fA-F:]+"""), "[ipv6]")
        s = s.replace(
            Regex("""\b(?:[a-zA-Z0-9-]+\.)+(?:com|net|org|ru|icu|cfd|xyz|me|io|link|dev|app|site|online|top|info|su|cc|co|uk|de|nl|lt|lv|us|eu)\b(?::\d+)?""", RegexOption.IGNORE_CASE),
            "[host]",
        )
        s = s.replace(Regex("""\s+"""), " ").trim()
        return if (s.length > 200) s.substring(0, 200) else s
    }

    fun promoteToForeground(
        service: Service,
        notificationId: Int,
        notification: Notification,
    ): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            return runCatching {
                service.startForeground(
                    notificationId,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
                )
            }.recoverCatching {
                service.startForeground(
                    notificationId,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_SYSTEM_EXEMPTED,
                )
            }.recoverCatching {
                service.startForeground(notificationId, notification)
            }.onFailure { err ->
                Log.w(TAG, "Foreground promotion denied: ${err.javaClass.simpleName}")
            }.isSuccess
        }
        return runCatching {
            service.startForeground(notificationId, notification)
        }.onFailure { err ->
            Log.w(TAG, "Foreground promotion failed: ${err.javaClass.simpleName}")
        }.isSuccess
    }

    fun emptyMetrics(): Map<String, Any> = mapOf(
        "uploadBytes" to 0L,
        "downloadBytes" to 0L,
        "uploadSpeed" to 0L,
        "downloadSpeed" to 0L,
        "ping" to 0,
        "durationSeconds" to 0L,
    )

    /** Вычисляет длительность подключения в секундах по монотонным часам `elapsedRealtime`. */
    fun durationSecondsSince(startedAtElapsed: Long, nowElapsed: Long): Long {
        if (startedAtElapsed <= 0L) return 0L
        return ((nowElapsed - startedAtElapsed) / 1000L).coerceAtLeast(0L)
    }
}
