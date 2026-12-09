package com.fetu.app

import android.app.Notification
import android.app.Service
import android.content.Context
import android.content.pm.ServiceInfo
import android.os.Build
import android.util.Log
import java.io.File

/**
 * Чистые вспомогательные функции сервиса VPN: настройки Kill Switch,
 * обезличенный классификатор логов ядра и foreground.
 */
internal object FetuVpnSupport {
    private const val TAG = "FetuVpnService"
    private const val PREFS_NAME = "fetu_vpn_prefs"
    private const val KEY_KILL_SWITCH = "kill_switch_enabled"
    private const val PLAINTEXT_CONFIG_FILE = "configuration.json"

    /** Максимум символов конфига в Binder-extra (≈200 КБ в Parcel, запас до лимита 1 МБ). */
    const val BINDER_CONFIG_LIMIT_CHARS = 100_000

    @Volatile
    private var killSwitchCache: Boolean? = null

    fun isKillSwitchEnabled(context: Context): Boolean {
        killSwitchCache?.let { return it }
        val value = runCatching {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getBoolean(KEY_KILL_SWITCH, false)
        }.getOrDefault(false)
        killSwitchCache = value
        return value
    }

    fun setKillSwitchEnabled(context: Context, enabled: Boolean) {
        killSwitchCache = enabled
        // commit(), а не apply(): значение нужно прочитать после смерти процесса
        // (START_STICKY / Always-on / reboot), асинхронная запись могла не успеть.
        runCatching {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putBoolean(KEY_KILL_SWITCH, enabled)
                .commit()
        }
    }

    /**
     * Нужно ли передавать конфиг сервису через зашифрованное хранилище, а не через
     * Binder-extra: транзакция Binder ограничена ~1 МБ на процесс, строка в Parcel
     * занимает 2 байта на символ.
     */
    fun shouldStageConfig(config: String): Boolean = config.length > BINDER_CONFIG_LIMIT_CHARS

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
            KEY_SYSTEM_LOCKDOWN to serviceState.second,
        )
        settingsState != null -> mapOf(
            KEY_SYSTEM_ALWAYS_ON to (settingsState.first == ownPackage),
            KEY_SYSTEM_LOCKDOWN to settingsState.second,
        )
        else -> null
    }

    /** Правило 16: переводит строку лога ядра в обезличенный код без IP/доменов. */
    fun classifyCoreLogLine(raw: String?): String? {
        if (raw.isNullOrBlank()) return null
        val lower = raw.lowercase()
        val isWarnOrError = lower.contains("error") ||
            lower.contains("fatal") ||
            lower.contains("warn")
        if (!isWarnOrError) return null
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

    private val ansiRegex = Regex("""\x1B\[[0-9;]*[A-Za-z]""")
    private val urlRegex = Regex(
        """(?:https?|wss?|quic|h3|tls|vpn|vless|vmess|hysteria2|hy2|tuic|ss|ssr|anytls|trojan|wg|awg|socks5?)://[^\s"'<>\[\]\)]+""",
        RegexOption.IGNORE_CASE,
    )
    private val uuidRegex = Regex("""\b[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\b""")
    private val jsonSecretRegex = Regex(
        """"(password|passwd|pass|secret|token|auth|api_?key|private_?key|public_?key|short_?id|uuid|obfs-password|credential|authorization)"\s*:\s*"[^"]*"""",
        RegexOption.IGNORE_CASE,
    )
    private val bearerRegex = Regex(
        """(?:authorization\s*[:=]\s*)?(?:bearer|basic)\s+[^\s,;'"\)\[\]]+""",
        RegexOption.IGNORE_CASE,
    )
    private val secretRegex = Regex(
        """\b(password|passwd|pass|secret|token|key|uuid|private_?key|public_?key|short_?id)\b\s*[:=]\s*[^\s,;\[\]"']+""",
        RegexOption.IGNORE_CASE,
    )
    private val emailRegex = Regex("""[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+""")
    private val ipv6BracketRegex = Regex("""\[(?:[0-9a-fA-F:]*::[0-9a-fA-F:]*|(?:[0-9a-fA-F]{1,4}:){3,7}[0-9a-fA-F]{1,4})\](?::\d{1,5})?""")
    private val ipv4Regex = Regex("""\b(?:\d{1,3}\.){3}\d{1,3}(?::\d{1,5})?\b""")
    private val ipv6BareRegex = Regex(
        """(?<![\w:])(?:(?:[0-9a-fA-F]{1,4}:){3,7}[0-9a-fA-F]{1,4}|(?:[0-9a-fA-F]{1,4}:){1,7}:[0-9a-fA-F:]*|::[0-9a-fA-F:]*)(?::\d{1,5})?(?![\w:])""",
    )
    private val domainRegex = Regex("""\b(?:[a-zA-Z0-9-]+\.)+(?!exe\b|srs\b|dll\b|so\b|json\b)[a-zA-Z]{2,}(?::\d{1,5})?\b""")
    private val whitespaceRegex = Regex("""\s+""")

    /** Правило 16: очищает warn/error/fatal-строку ядра от IP, доменов, URL и секретов. */
    fun sanitizeCoreLogLine(raw: String?): String? {
        if (raw.isNullOrBlank()) return null
        val lower = raw.lowercase()
        val important = lower.contains("warn") ||
            lower.contains("error") ||
            lower.contains("fatal") ||
            lower.contains("panic") ||
            lower.contains("failed") ||
            lower.contains("core_stopped")
        if (!important) return null
        var clean = raw.replace(ansiRegex, " ")
        clean = clean.replace(urlRegex, "[url]")
        clean = clean.replace(uuidRegex, "[id]")
        clean = clean.replace(jsonSecretRegex) { m -> "\"${m.groupValues[1]}\":\"[redacted]\"" }
        clean = clean.replace(bearerRegex, "[redacted]")
        clean = clean.replace(secretRegex) { m -> "${m.groupValues[1]}=[redacted]" }
        clean = clean.replace(emailRegex, "[email]")
        clean = clean.replace(ipv6BracketRegex, "[ipv6]")
        clean = clean.replace(ipv4Regex, "[ip]")
        clean = clean.replace(ipv6BareRegex, "[ipv6]")
        clean = clean.replace(domainRegex, "[host]")
        clean = clean.replace(whitespaceRegex, " ").trim()
        if (clean.isEmpty()) return null
        return if (clean.length > 220) "${clean.take(219)}…" else clean
    }

    /**
     * Удаляет открытый `configuration.json`, который libbox пишет в `basePath`.
     *
     * Конфиг содержит креденшелы узлов и дублирует зашифрованный vault, поэтому
     * после передачи в ядро (оно держит его в памяти) файл с диска убирается
     * (правило 17). Вызывается только после успешного старта/перезагрузки ядра.
     */
    fun purgePlaintextConfig(context: Context) {
        runCatching {
            File(File(context.filesDir, "sing-box"), PLAINTEXT_CONFIG_FILE).delete()
        }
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
