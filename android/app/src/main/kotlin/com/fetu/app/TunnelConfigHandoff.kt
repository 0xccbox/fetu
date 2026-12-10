package com.fetu.app

import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import java.util.UUID

/** In-memory handoff between the activity and VPN service in the same process. */
internal class TunnelConfigHandoff(private val now: () -> Long) {
    private data class Entry(val config: String, val expiresAt: Long)

    private val pending = mutableMapOf<String, Entry>()

    @Synchronized
    fun put(config: String): String? {
        val currentTime = now()
        pending.values.removeAll { it.expiresAt <= currentTime }
        if (config.length > MAX_CONFIG_CHARS || pending.size >= MAX_PENDING) return null
        val ticket = UUID.randomUUID().toString()
        pending[ticket] = Entry(config, currentTime + LIFETIME_MS)
        return ticket
    }

    @Synchronized
    fun take(ticket: String): String? =
        pending.remove(ticket)?.takeIf { it.expiresAt > now() }?.config

    @Synchronized
    fun discard(ticket: String) {
        pending.remove(ticket)
    }

    companion object {
        private const val MAX_CONFIG_CHARS = 8 * 1024 * 1024
        private const val MAX_PENDING = 4
        private const val LIFETIME_MS = 30_000L
        private val mailbox = TunnelConfigHandoff(SystemClock::elapsedRealtime)
        private val mainHandler by lazy { Handler(Looper.getMainLooper()) }

        fun stage(config: String): String? = mailbox.put(config)?.also { ticket ->
            mainHandler.postDelayed({ mailbox.discard(ticket) }, LIFETIME_MS)
        }

        fun consume(ticket: String): String? = mailbox.take(ticket)

        fun cancel(ticket: String) = mailbox.discard(ticket)
    }
}
