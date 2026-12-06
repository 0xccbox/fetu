package com.fetu.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class FetuVpnServiceTest {

    @Test
    fun statusInterval_isOneSecondInNanoseconds() {
        assertEquals(1_000_000_000L, FetuVpnService.STATUS_INTERVAL_NS)
    }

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
            FetuPlatformBridge.hasPhysicalInternetCapabilities(
                hasInternet = true,
                notVpn = false,
                validated = true,
                notMetered = true,
            ),
        )
        assertTrue(
            FetuPlatformBridge.hasPhysicalInternetCapabilities(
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
        val failedEnumeration = FetuPlatformBridge.safeMapInterfaces<String, String>(
            provider = { throw java.net.SocketException("netlink denied") },
            mapper = { it },
        )
        assertTrue(failedEnumeration.isEmpty())

        val partial = FetuPlatformBridge.safeMapInterfaces<String, String>(
            provider = { java.util.Collections.enumeration(listOf("eth0", "broken", "wlan0")) },
            mapper = { item ->
                if (item == "broken") throw SecurityException("denied")
                item.uppercase()
            },
        )
        assertEquals(listOf("ETH0", "WLAN0"), partial)
    }
}
