package com.fetu.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** H-4 (белый список deep-link) и L-2 (порог передачи конфига через Binder). */
class DeepLinkAndConfigLimitsTest {

    @Test
    fun deepLink_allowsOnlyTvAndImportHosts() {
        assertTrue(ShellChannelHandler.isForwardableDeepLink("fetu", "tv", 80))
        assertTrue(ShellChannelHandler.isForwardableDeepLink("FETU", "Import", 80))
        assertFalse(ShellChannelHandler.isForwardableDeepLink("fetu", "evil", 80))
        assertFalse(ShellChannelHandler.isForwardableDeepLink("fetu", null, 80))
        assertFalse(ShellChannelHandler.isForwardableDeepLink("https", "tv", 80))
        assertFalse(ShellChannelHandler.isForwardableDeepLink(null, "tv", 80))
    }

    @Test
    fun deepLink_rejectsOversizedUri() {
        val max = ShellChannelHandler.MAX_DEEP_LINK_LENGTH
        assertTrue(ShellChannelHandler.isForwardableDeepLink("fetu", "tv", max))
        assertFalse(ShellChannelHandler.isForwardableDeepLink("fetu", "tv", max + 1))
        assertFalse(ShellChannelHandler.isForwardableDeepLink("fetu", "tv", 0))
    }

    @Test
    fun concurrentConfigTicketsKeepTheirOwnPayloadAndCanBeUsedOnce() {
        val handoff = TunnelConfigHandoff { 0 }
        val first = handoff.put("first")!!
        val second = handoff.put("second")!!

        assertEquals("second", handoff.take(second))
        assertNull(handoff.take(second))
        assertEquals("first", handoff.take(first))
    }

    @Test
    fun configHandoffDiscardsStaleOrCancelledCommands() {
        var now = 0L
        val handoff = TunnelConfigHandoff { now }
        val expired = handoff.put("expired")!!
        val cancelled = handoff.put("cancelled")!!
        handoff.discard(cancelled)
        now += 30_000L

        assertNull(handoff.take(cancelled))
        assertNull(handoff.take(expired))
        assertNotNull(handoff.put("next"))
    }
}