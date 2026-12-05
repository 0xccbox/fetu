package com.fetu.app.notification

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class NotificationRefreshGateTest {

    @Test
    fun firstFrame_isPosted() {
        assertTrue(NotificationRefreshGate().shouldPost("a", 0, force = false))
    }

    @Test
    fun identicalFrame_isSkipped_evenWhenForced() {
        val gate = NotificationRefreshGate()
        assertTrue(gate.shouldPost("a", 0, force = false))
        assertFalse(gate.shouldPost("a", 10_000, force = false))
        assertFalse(gate.shouldPost("a", 20_000, force = true))
    }

    @Test
    fun periodicFrames_respectMinInterval() {
        val gate = NotificationRefreshGate(minIntervalMs = 2_000)
        assertTrue(gate.shouldPost("a", 1_000, force = false))
        assertFalse(gate.shouldPost("b", 2_500, force = false))
        assertTrue(gate.shouldPost("b", 3_000, force = false))
    }

    @Test
    fun forcedFrame_ignoresInterval() {
        val gate = NotificationRefreshGate(minIntervalMs = 2_000)
        assertTrue(gate.shouldPost("a", 1_000, force = false))
        assertTrue(gate.shouldPost("b", 1_100, force = true))
    }

    @Test
    fun screenOff_skipsPeriodic_butNotForced() {
        val gate = NotificationRefreshGate()
        gate.screenOn = false
        assertFalse(gate.shouldPost("a", 0, force = false))
        assertTrue(gate.shouldPost("a", 1, force = true))
    }

    @Test
    fun reset_allowsSameFrameAgain() {
        val gate = NotificationRefreshGate()
        assertTrue(gate.shouldPost("a", 0, force = false))
        gate.reset()
        assertTrue(gate.shouldPost("a", 1, force = false))
    }

    @Test
    fun quality_parse() {
        assertEquals(TunnelQuality.GOOD, TunnelQuality.parse("good"))
        assertEquals(TunnelQuality.DEGRADED, TunnelQuality.parse("degraded"))
        assertEquals(TunnelQuality.BAD, TunnelQuality.parse("bad"))
        assertEquals(TunnelQuality.GOOD, TunnelQuality.parse("???"))
        assertEquals(TunnelQuality.GOOD, TunnelQuality.parse(null))
    }
}