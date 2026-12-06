package com.fetu.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class FetuVpnServiceTest {

    @Test
    fun statusInterval_isOneSecondInNanoseconds() {
        assertEquals(1_000_000_000L, FetuVpnService.STATUS_INTERVAL_NS)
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
}
