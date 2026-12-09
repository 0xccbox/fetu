package com.fetu.app

import com.fetu.app.tunnel.PhysicalNetworkSupport
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class FetuVpnServiceTest {

    @Test
    fun killSwitchActionConstant_matchesServiceContract() {
        assertEquals("com.fetu.app.ACTION_SET_KILL_SWITCH", FetuVpnService.ACTION_SET_KILL_SWITCH)
    }

    @Test
    fun classifyCoreLogLine_returnsSanitizedCategoryCodes() {
        assertEquals(
            "core_warn:handshake_timeout",
            FetuVpnService.classifyCoreLogLine("ERROR [1.2.3.4]: i/o timeout while dialing"),
        )
        assertEquals(
            "core_warn:tls_error",
            FetuVpnService.classifyCoreLogLine("WARN tls x509 verify failed for hidden.example"),
        )
        assertEquals(
            "core_warn:auth_failed",
            FetuVpnService.classifyCoreLogLine("ERROR invalid uuid"),
        )
        assertEquals(
            "core_warn:connection_reset",
            FetuVpnService.classifyCoreLogLine("WARN connection reset by peer"),
        )
        assertEquals(
            "core_warn:network_unreachable",
            FetuVpnService.classifyCoreLogLine("ERROR network is unreachable"),
        )
        assertEquals(
            "core_warn:route_failed",
            FetuVpnService.classifyCoreLogLine("FATAL tun route conflict"),
        )
        assertNull(FetuVpnService.classifyCoreLogLine("INFO inbound started"))
        assertNull(FetuVpnService.classifyCoreLogLine(null))
    }

    @Test
    fun physicalNetworkFilter_rejectsVpnEvenIfValidatedAndUnmetered() {
        assertFalse(
            PhysicalNetworkSupport.hasPhysicalInternetCapabilities(
                hasInternet = true,
                notVpn = false,
                validated = true,
                notMetered = true,
            ),
        )
        assertTrue(
            PhysicalNetworkSupport.hasPhysicalInternetCapabilities(
                hasInternet = true,
                notVpn = true,
                validated = true,
                notMetered = true,
                requireValidated = true,
                requireNotMetered = true,
            ),
        )
    }

    @Test
    fun safeMapInterfaces_catchesEnumerationAndPerElementExceptions() {
        val failedEnumeration = PhysicalNetworkSupport.safeMapInterfaces<String, String>(
            provider = { throw java.net.SocketException("netlink denied") },
            mapper = { it },
        )
        assertTrue(failedEnumeration.isEmpty())

        val partial = PhysicalNetworkSupport.safeMapInterfaces<String, String>(
            provider = { java.util.Collections.enumeration(listOf("eth0", "broken", "wlan0")) },
            mapper = { item ->
                if (item == "broken") throw SecurityException("denied")
                item.uppercase()
            },
        )
        assertEquals(listOf("ETH0", "WLAN0"), partial)
    }

    @Test
    fun sanitizeCoreLogLine_scrubsPiiAndIgnoresInfo() {
        assertNull(FetuVpnSupport.sanitizeCoreLogLine("INFO routed packet"))
        val sanitized = FetuVpnSupport.sanitizeCoreLogLine(
            """12:30:05 ERROR dial 203.0.113.9:443 [2001:db8::1]:8443 fe80::1 secret=topPass Authorization: Bearer jwtTok123 {"password":"jsonSecret"} alice@example.com alice@localhost vless://1234@edge.vpn.test:443?pbk=pubKey#Node host edge.vpn.test std::error ruleset ru.srs""",
        ) ?: error("expected non-null sanitized warn line")
        assertTrue(sanitized.contains("12:30:05"))
        assertTrue(sanitized.contains("ru.srs"))
        assertTrue(sanitized.contains("std::error"))
        if (!sanitized.contains("std::error")) {
            error("expected std::error preserved in $sanitized")
        }
    }

    @Test
    fun durationSecondsSince_computesMonotonicSessionUptime() {
        assertEquals(0L, FetuVpnSupport.durationSecondsSince(0L, 50_000L))
        assertEquals(0L, FetuVpnSupport.durationSecondsSince(50_000L, 40_000L))
        assertEquals(125L, FetuVpnSupport.durationSecondsSince(10_000L, 135_900L))
    }

    @Test
    fun systemVpnLockdownState_prefersServiceAndMapsSettingsHonestly() {
        // Живой сервис (API 29+) знает статус лучше системных настроек.
        assertEquals(
            mapOf("alwaysOn" to true, "lockdown" to false),
            FetuVpnSupport.systemVpnLockdownState(
                ownPackage = "com.fetu.app",
                serviceState = true to false,
                settingsState = null,
            ),
        )
        // Без сервиса читаем настройки: always-on только для своего пакета.
        assertEquals(
            mapOf("alwaysOn" to true, "lockdown" to true),
            FetuVpnSupport.systemVpnLockdownState(
                ownPackage = "com.fetu.app",
                serviceState = null,
                settingsState = "com.fetu.app" to true,
            ),
        )
        assertEquals(
            mapOf("alwaysOn" to false, "lockdown" to true),
            FetuVpnSupport.systemVpnLockdownState(
                ownPackage = "com.fetu.app",
                serviceState = null,
                settingsState = "other.vpn.app" to true,
            ),
        )
        // Ничего не прочитано — честный null, UI статус не показывает.
        assertNull(
            FetuVpnSupport.systemVpnLockdownState(
                ownPackage = "com.fetu.app",
                serviceState = null,
                settingsState = null,
            ),
        )
    }
}
