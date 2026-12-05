package com.fetu.app.notification

import org.junit.Assert.assertEquals
import org.junit.Test

class TrafficAccumulatorTest {

    @Test
    fun growingCounters_passThrough() {
        val acc = TrafficAccumulator()
        acc.update(100, 200)
        acc.update(150, 900)
        assertEquals(150, acc.uploadTotal)
        assertEquals(900, acc.downloadTotal)
    }

    @Test
    fun counterReset_afterReload_doesNotLoseTraffic() {
        val acc = TrafficAccumulator()
        acc.update(1_000, 5_000)
        // live-reload: ядро начало счёт заново
        acc.update(10, 20)
        assertEquals(1_010, acc.uploadTotal)
        assertEquals(5_020, acc.downloadTotal)
        acc.update(60, 120)
        assertEquals(1_060, acc.uploadTotal)
        assertEquals(5_120, acc.downloadTotal)
    }

    @Test
    fun uploadAndDownloadResetIndependently() {
        val acc = TrafficAccumulator()
        acc.update(500, 500)
        acc.update(0, 600)
        assertEquals(500, acc.uploadTotal)
        assertEquals(600, acc.downloadTotal)
    }

    @Test
    fun reset_startsNewSession() {
        val acc = TrafficAccumulator()
        acc.update(500, 500)
        acc.reset()
        assertEquals(0, acc.uploadTotal)
        assertEquals(0, acc.downloadTotal)
        acc.update(7, 9)
        assertEquals(7, acc.uploadTotal)
        assertEquals(9, acc.downloadTotal)
    }

    @Test
    fun negativeValues_areClamped() {
        val acc = TrafficAccumulator()
        acc.update(-5, -9)
        assertEquals(0, acc.uploadTotal)
        assertEquals(0, acc.downloadTotal)
    }
}