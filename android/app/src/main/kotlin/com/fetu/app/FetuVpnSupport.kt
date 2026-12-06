package com.fetu.app

import android.app.Notification
import android.app.Service
import android.content.Context
import android.content.pm.ServiceInfo
import android.os.Build
import android.util.Log
import io.nekohasekai.libbox.Libbox
import io.nekohasekai.libbox.SetupOptions
import java.io.File
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Чистые вспомогательные функции сервиса VPN: настройки Kill Switch,
 * обезличенный классификатор логов ядра, инициализация libbox и foreground.
 */
internal object FetuVpnSupport {
    private const val TAG = "FetuVpnService"
    private const val PREFS_NAME = "fetu_vpn_prefs"
    private const val KEY_KILL_SWITCH = "kill_switch_enabled"

    private val libboxInitialized = AtomicBoolean(false)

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
        runCatching {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putBoolean(KEY_KILL_SWITCH, enabled)
                .apply()
        }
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

    fun ensureLibboxSetup(context: Context) {
        if (!libboxInitialized.compareAndSet(false, true)) return
        try {
            val baseDir = File(context.filesDir, "sing-box").apply { mkdirs() }
            val workDir = File(baseDir, "working").apply { mkdirs() }
            val tempDir = File(context.cacheDir, "sing-box-tmp").apply { mkdirs() }
            val options = SetupOptions().apply {
                basePath = baseDir.absolutePath
                workingPath = workDir.absolutePath
                tempPath = tempDir.absolutePath
                fixAndroidStack = true
            }
            Libbox.setup(options)
        } catch (e: Throwable) {
            libboxInitialized.set(false)
            Log.e(TAG, "Libbox setup failed: ${e.javaClass.simpleName}")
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
    )
}
