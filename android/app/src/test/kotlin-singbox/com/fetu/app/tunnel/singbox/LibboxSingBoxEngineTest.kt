package com.fetu.app.tunnel.singbox

import org.junit.Assert.assertEquals
import org.junit.Test

class LibboxSingBoxEngineTest {

    @Test
    fun statusInterval_isOneSecondInNanoseconds() {
        assertEquals(1_000_000_000L, LibboxSingBoxEngine.STATUS_INTERVAL_NS)
    }
}
