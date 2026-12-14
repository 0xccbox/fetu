package com.fetu.app.tunnel

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class DefaultInterfaceTrackerTest {

    @Test
    fun deduplicatesRepeatedCapabilitiesUpdatesForSameNetworkAndInterface() {
        val tracker = DefaultInterfaceTracker<Int>()
        val wifiState = DefaultInterfaceState("wlan0", 12, isExpensive = false, isConstrained = false)

        val token = tracker.onMonitorStarted()
        assertTrue(token > 0L)

        val netGen = tracker.beginUnderlyingUpdate(100, token)
        assertNotNull(netGen)
        tracker.commitUnderlyingUpdate(100, netGen!!, token)

        val ifToken = tracker.beginInterfaceUpdate(token, wifiState)
        assertNotNull(ifToken)
        tracker.commitInterfaceUpdate(wifiState, ifToken!!)

        // Повторное событие onCapabilitiesChanged для той же сети и тех же флагов игнорируется.
        assertNull(tracker.beginUnderlyingUpdate(100, token))
        assertNull(tracker.beginInterfaceUpdate(token, wifiState))
    }

    @Test
    fun reportsChangesWhenNetworkMeteredOrConstrainedOrNameChanges() {
        val tracker = DefaultInterfaceTracker<Int>()
        val unmetered = DefaultInterfaceState("wlan0", 12, isExpensive = false, isConstrained = false)
        val metered = DefaultInterfaceState("wlan0", 12, isExpensive = true, isConstrained = false)
        val cellular = DefaultInterfaceState("rmnet0", 15, isExpensive = true, isConstrained = true)

        val token = tracker.onMonitorStarted()
        tracker.commitUnderlyingUpdate(100, tracker.beginUnderlyingUpdate(100, token)!!, token)
        tracker.commitInterfaceUpdate(unmetered, tracker.beginInterfaceUpdate(token, unmetered)!!)

        // Та же сеть сменила тарифность -> сеть в VpnService не дёргаем, интерфейс обновляем.
        assertNull(tracker.beginUnderlyingUpdate(100, token))
        val meteredToken = tracker.beginInterfaceUpdate(token, metered)
        assertNotNull(meteredToken)
        tracker.commitInterfaceUpdate(metered, meteredToken!!)

        // Переключение на мобильную сеть -> обновляем и VpnService, и интерфейс.
        val net2Gen = tracker.beginUnderlyingUpdate(101, token)
        assertNotNull(net2Gen)
        tracker.commitUnderlyingUpdate(101, net2Gen!!, token)

        val cellToken = tracker.beginInterfaceUpdate(token, cellular)
        assertNotNull(cellToken)
        tracker.commitInterfaceUpdate(cellular, cellToken!!)
    }

    @Test
    fun openTunReappliesUnderlyingNetworkWithoutRedundantInterfaceUpdate() {
        val tracker = DefaultInterfaceTracker<Int>()
        val wifiState = DefaultInterfaceState("wlan0", 12, isExpensive = false, isConstrained = false)

        val token = tracker.onMonitorStarted()
        tracker.commitUnderlyingUpdate(100, tracker.beginUnderlyingUpdate(100, token)!!, token)
        tracker.commitInterfaceUpdate(wifiState, tracker.beginInterfaceUpdate(token, wifiState)!!)

        // Повторный establish() (live-reload) сбрасывает привязку в ОС -> нужно применить заново.
        tracker.onTunEstablished()
        val reappliedGen = tracker.beginUnderlyingUpdate(100)
        assertNotNull(reappliedGen)
        tracker.commitUnderlyingUpdate(100, reappliedGen!!)

        // При этом интерфейс для sing-box не менялся.
        assertNull(tracker.beginInterfaceUpdate(token, wifiState))
    }

    @Test
    fun onNetworkLostClearsUnderlyingAndDeduplicatesRepeatedLoss() {
        val tracker = DefaultInterfaceTracker<Int>()
        val wifiState = DefaultInterfaceState("wlan0", 12, isExpensive = false, isConstrained = false)

        val token = tracker.onMonitorStarted()
        tracker.commitUnderlyingUpdate(100, tracker.beginUnderlyingUpdate(100, token)!!, token)
        tracker.commitInterfaceUpdate(wifiState, tracker.beginInterfaceUpdate(token, wifiState)!!)

        val lostToken = tracker.beginNetworkLost(token)
        assertNotNull(lostToken)
        tracker.commitInterfaceUpdate(DefaultInterfaceState.LOST, lostToken!!)

        // Повторная потеря не спамит пустым интерфейсом.
        assertNull(tracker.beginNetworkLost(token))

        // Когда прежняя сеть 100 вернулась, она снова применяется и сообщается.
        val recoveredNetGen = tracker.beginUnderlyingUpdate(100, token)
        assertNotNull(recoveredNetGen)
        tracker.commitUnderlyingUpdate(100, recoveredNetGen!!, token)

        val recoveredIfToken = tracker.beginInterfaceUpdate(token, wifiState)
        assertNotNull(recoveredIfToken)
        tracker.commitInterfaceUpdate(wifiState, recoveredIfToken!!)
    }

    @Test
    fun staleMonitorTokenCannotMutateAfterCloseOrRestart() {
        val tracker = DefaultInterfaceTracker<Int>()
        val wifiState = DefaultInterfaceState("wlan0", 12, isExpensive = false, isConstrained = false)

        val token1 = tracker.onMonitorStarted()
        assertTrue(tracker.isMonitorActive(token1))

        tracker.onMonitorClosed()
        assertFalse(tracker.isMonitorActive(token1))
        assertNull(tracker.beginInterfaceUpdate(token1, wifiState))
        assertNull(tracker.beginNetworkLost(token1))
        assertNull(tracker.beginUnderlyingUpdate(100, token1))

        val token2 = tracker.onMonitorStarted()
        assertNotEquals(token1, token2)
        assertFalse(tracker.isMonitorActive(token1))
        assertTrue(tracker.isMonitorActive(token2))

        // Старый коллбэк от token1 не может ни получить обновление, ни закоммитить его в сессию token2.
        assertNull(tracker.beginInterfaceUpdate(token1, wifiState))
        tracker.commitInterfaceUpdate(wifiState, token1)
        assertNotNull(tracker.beginInterfaceUpdate(token2, wifiState))
    }

    @Test
    fun shutdownPermanentlyRejectsUpdates() {
        val tracker = DefaultInterfaceTracker<Int>()
        val wifiState = DefaultInterfaceState("wlan0", 12, isExpensive = false, isConstrained = false)

        val token = tracker.onMonitorStarted()
        tracker.onShutdown()

        assertFalse(tracker.isMonitorActive(token))
        assertEquals(0L, tracker.onMonitorStarted())
        assertNull(tracker.beginUnderlyingUpdate(100))
        assertNull(tracker.beginInterfaceUpdate(token, wifiState))
        assertNull(tracker.beginNetworkLost(token))
    }
}
