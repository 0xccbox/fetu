package com.fetu.app

import org.junit.Assert.assertEquals
import org.junit.Test

class FetuVpnServiceTest {

    @Test
    fun statusInterval_isOneSecondInNanoseconds() {
        assertEquals(1_000_000_000L, FetuVpnService.STATUS_INTERVAL_NS)
    }
}
