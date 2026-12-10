package com.fetu.app

import java.util.UUID

/** Передаёт команду из закрытого компонента в открытое окно по одноразовому билету. */
internal class QuickActionHandoff(private val elapsedMillis: () -> Long) {
    private data class Pending(val action: String, val ticket: String, val issuedAt: Long)

    private var pending: Pending? = null

    @Synchronized
    fun issue(action: String): String {
        val ticket = UUID.randomUUID().toString()
        pending = Pending(action, ticket, elapsedMillis())
        return ticket
    }

    @Synchronized
    fun take(ticket: String?): String? {
        val entry = pending ?: return null
        if (elapsedMillis() - entry.issuedAt >= TICKET_LIFETIME_MS) {
            pending = null
            return null
        }
        if (entry.ticket != ticket) return null
        pending = null
        return entry.action
    }

    private companion object {
        const val TICKET_LIFETIME_MS = 30_000L
    }
}
