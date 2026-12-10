package com.fetu.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class QuickActionHandoffTest {
    private var now = 0L
    private val handoff = QuickActionHandoff { now }

    @Test
    fun onlyTheIssuedTicketCanDeliverTheActionOnce() {
        val ticket = handoff.issue("connect")

        assertNull(handoff.take(null))
        assertNull(handoff.take("connect"))
        assertEquals("connect", handoff.take(ticket))
        assertNull(handoff.take(ticket))
    }

    @Test
    fun expiredOrSupersededTicketsCannotDeliverAnAction() {
        val previous = handoff.issue("connect")
        val current = handoff.issue("auto")

        assertNull(handoff.take(previous))
        now += 30_000
        assertNull(handoff.take(current))
    }
}
