package com.fetu.app.tunnel

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test

class PhysicalNetworkSwitchPolicyTest {

    @Test
    fun capabilitiesNoiseOnSameInterface_doesNotTriggerReset() {
        val policy = PhysicalNetworkSwitchPolicy()
        policy.onSessionReset()

        val initial = policy.onInterfaceApplied("net_a", "wlan0", "wifi")
        assertEquals(PhysicalRecoveryKind.INITIAL_APPLY, initial)

        repeat(10) {
            val repeat = policy.onInterfaceApplied("net_a", "wlan0", "wifi")
            assertEquals(PhysicalRecoveryKind.NONE, repeat)
        }
        assertNotNull(policy.currentSnapshot())
    }

    @Test
    fun realSwitchBetweenWifiAndCellular_requestsRebindAndReset() {
        val policy = PhysicalNetworkSwitchPolicy()
        policy.onSessionReset()
        policy.onInterfaceApplied("net_wifi", "wlan0", "wifi")

        val toCellular = policy.onInterfaceApplied("net_cell", "rmnet_data0", "cellular")
        assertEquals(PhysicalRecoveryKind.REBIND_AND_RESET, toCellular)
        assertEquals("cellular", policy.currentSnapshot()?.kind)

        val backToWifi = policy.onInterfaceApplied("net_wifi", "wlan0", "wifi")
        assertEquals(PhysicalRecoveryKind.REBIND_AND_RESET, backToWifi)
    }

    @Test
    fun lossAndRecovery_requestsWakeRebindAndResetOnce() {
        val policy = PhysicalNetworkSwitchPolicy()
        policy.onSessionReset()
        policy.onInterfaceApplied("net_wifi", "wlan0", "wifi")

        policy.onNetworkLost()
        policy.onNetworkLost() // повторная потеря
        assertNull(policy.currentSnapshot())

        val restored = policy.onInterfaceApplied("net_wifi", "wlan0", "wifi")
        assertEquals(PhysicalRecoveryKind.WAKE_REBIND_AND_RESET, restored)

        // Тот же интерфейс после восстановления больше не будит/не сбрасывает.
        val afterRestore = policy.onInterfaceApplied("net_wifi", "wlan0", "wifi")
        assertEquals(PhysicalRecoveryKind.NONE, afterRestore)
    }

    @Test
    fun sessionResetWhileLost_preservesLostFlagForNextCallback() {
        val policy = PhysicalNetworkSwitchPolicy()
        policy.onSessionReset()
        policy.onInterfaceApplied("net_wifi", "wlan0", "wifi")
        policy.onNetworkLost()

        policy.onSessionReset(preserveLostState = true)
        val restored = policy.onInterfaceApplied("net_wifi", "wlan0", "wifi")
        assertEquals(PhysicalRecoveryKind.WAKE_REBIND_AND_RESET, restored)
    }

    @Test
    fun monitorRestartOnSameNetwork_isInitialApplyNotNewSwitch() {
        val policy = PhysicalNetworkSwitchPolicy()
        policy.onSessionReset()
        policy.onInterfaceApplied("net_wifi", "wlan0", "wifi")

        // Live-reload перезапускает монитор физических сетей, но сеть не менялась.
        policy.onSessionReset()
        assertEquals(
            PhysicalRecoveryKind.INITIAL_APPLY,
            policy.onInterfaceApplied("net_wifi", "wlan0", "wifi"),
        )
    }
}
