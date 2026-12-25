package com.fetu.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class TunConfiguratorTest {

    @Test
    fun kernelIpv6Disabled_returnsTrue_whenAllSysctlIsOne() {
        val disabled = TunConfigurator.isKernelIpv6Disabled { path ->
            if (path.endsWith("/all/disable_ipv6")) "1\n" else "0\n"
        }
        assertTrue(disabled)
    }

    @Test
    fun kernelIpv6Disabled_returnsTrue_whenDefaultSysctlIsOne() {
        val disabled = TunConfigurator.isKernelIpv6Disabled { path ->
            if (path.endsWith("/default/disable_ipv6")) " 1 " else "0"
        }
        assertTrue(disabled)
    }

    @Test
    fun kernelIpv6Disabled_returnsFalse_whenZeroOrUnreadable() {
        assertFalse(TunConfigurator.isKernelIpv6Disabled { "0\n" })
        assertFalse(TunConfigurator.isKernelIpv6Disabled { null })
        assertFalse(TunConfigurator.isKernelIpv6Disabled { throw SecurityException("denied") })
    }

    @Test
    fun shouldIncludeDns_filtersIpv6OnlyInIpv4Mode() {
        assertTrue(TunConfigurator.shouldIncludeDns("172.19.0.2", includeIpv6 = false))
        assertFalse(TunConfigurator.shouldIncludeDns("fdfe:dcba:9876::2", includeIpv6 = false))
        assertTrue(TunConfigurator.shouldIncludeDns("fdfe:dcba:9876::2", includeIpv6 = true))
        assertFalse(TunConfigurator.shouldIncludeDns("   ", includeIpv6 = true))
    }

    @Test
    fun establishWithFallback_usesDualStackOnce_whenItSucceeds() {
        val attempts = mutableListOf<Boolean>()
        val result = TunConfigurator.establishWithFallback(
            initialIncludeIpv6 = true,
            logWarn = {},
        ) { includeIpv6 ->
            attempts.add(includeIpv6)
            "tun-fd"
        }

        assertEquals("tun-fd", result)
        assertEquals(listOf(true), attempts)
    }

    @Test
    fun establishWithFallback_retriesIpv4Only_whenDualStackFails() {
        val attempts = mutableListOf<Boolean>()
        val warnings = mutableListOf<String>()
        val result = TunConfigurator.establishWithFallback(
            initialIncludeIpv6 = true,
            logWarn = warnings::add,
        ) { includeIpv6 ->
            attempts.add(includeIpv6)
            if (includeIpv6) null else "ipv4-tun-fd"
        }

        assertEquals("ipv4-tun-fd", result)
        assertEquals(listOf(true, false), attempts)
        assertEquals(1, warnings.size)
    }

    @Test
    fun establishWithFallback_skipsDualStack_whenIpv6DisabledInKernel() {
        val attempts = mutableListOf<Boolean>()
        val result = TunConfigurator.establishWithFallback(
            initialIncludeIpv6 = false,
            logWarn = {},
        ) { includeIpv6 ->
            attempts.add(includeIpv6)
            "ipv4-tun-fd"
        }

        assertEquals("ipv4-tun-fd", result)
        assertEquals(listOf(false), attempts)
    }

    @Test
    fun establishWithFallback_returnsNull_whenBothAttemptsFail() {
        val attempts = mutableListOf<Boolean>()
        val result = TunConfigurator.establishWithFallback<String>(
            initialIncludeIpv6 = true,
            logWarn = {},
        ) { includeIpv6 ->
            attempts.add(includeIpv6)
            null
        }

        assertNull(result)
        assertEquals(listOf(true, false), attempts)
    }

    @Test
    fun establishWithFallback_signalsIpv4OnlyFallback_whenDualStackFails() {
        var degraded = 0
        TunConfigurator.establishWithFallback(
            initialIncludeIpv6 = true,
            logWarn = {},
            onIpv4OnlyFallback = { degraded++ },
        ) { includeIpv6 -> if (includeIpv6) null else "ipv4-tun-fd" }

        assertEquals(1, degraded)
    }

    @Test
    fun establishWithFallback_doesNotSignalFallback_whenDualStackSucceedsOrIpv6Disabled() {
        var degraded = 0
        TunConfigurator.establishWithFallback(
            initialIncludeIpv6 = true,
            logWarn = {},
            onIpv4OnlyFallback = { degraded++ },
        ) { "dual-stack-fd" }
        // IPv6 отключён в ядре устройства — утечки IPv6 нет, это не деградация.
        TunConfigurator.establishWithFallback(
            initialIncludeIpv6 = false,
            logWarn = {},
            onIpv4OnlyFallback = { degraded++ },
        ) { "ipv4-fd" }

        assertEquals(0, degraded)
    }

    @Test
    fun shouldIncludeDns_permitsIpv4OnlyBlackholeDnsWhenIpv6Disabled() {
        assertTrue(TunConfigurator.shouldIncludeDns("172.19.0.2", includeIpv6 = false))
        assertFalse(TunConfigurator.shouldIncludeDns("fdfe:dcba:9876::2", includeIpv6 = false))
    }

    @Test
    fun rememberedIpv6Rejection_skipsIpv6EvenWhenSysctlUnreadable() {
        TunConfigurator.resetIpv6TunRejectionForTesting()
        try {
            // На Android 11+ чтение /proc/sys запрещено SELinux -> вернётся null.
            assertTrue(TunConfigurator.shouldIncludeIpv6InTun({ null }, nowMs = 1_000L))
            TunConfigurator.noteIpv6TunRejected(nowMs = 1_000L)
            assertFalse(TunConfigurator.shouldIncludeIpv6InTun({ null }, nowMs = 2_000L))
            assertFalse(TunConfigurator.shouldIncludeIpv6InTun({ "0" }, nowMs = 2_000L))
            // Через 10 минут или при смене сети IPv6 перепроверяется.
            assertTrue(
                TunConfigurator.shouldIncludeIpv6InTun(
                    { null },
                    nowMs = 1_000L + 11L * 60L * 1_000L,
                )
            )
        } finally {
            TunConfigurator.resetIpv6TunRejectionForTesting()
        }
    }
}
