package com.fetu.app

import org.junit.Assert.assertFalse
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
    fun config_isStagedOnlyWhenLargerThanBinderLimit() {
        val limit = FetuVpnSupport.BINDER_CONFIG_LIMIT_CHARS
        assertFalse(FetuVpnSupport.shouldStageConfig("{}"))
        assertFalse(FetuVpnSupport.shouldStageConfig("x".repeat(limit)))
        assertTrue(FetuVpnSupport.shouldStageConfig("x".repeat(limit + 1)))
    }
}