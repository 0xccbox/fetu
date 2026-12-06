package com.fetu.app

import android.os.Build
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class TunnelBootReceiverTest {

    @Test
    fun shouldStartServiceOnBoot_falseWhenNoConfig() {
        assertFalse(
            TunnelBootReceiver.shouldStartServiceOnBoot(
                sdkInt = Build.VERSION_CODES.UPSIDE_DOWN_CAKE,
                hasPersistedConfig = false,
            ),
        )
    }

    @Test
    fun shouldStartServiceOnBoot_trueBelowAndroid15WhenConfigExists() {
        assertTrue(
            TunnelBootReceiver.shouldStartServiceOnBoot(
                sdkInt = Build.VERSION_CODES.UPSIDE_DOWN_CAKE,
                hasPersistedConfig = true,
            ),
        )
    }

    @Test
    fun shouldStartServiceOnBoot_falseOnAndroid15Plus() {
        assertFalse(
            TunnelBootReceiver.shouldStartServiceOnBoot(
                sdkInt = Build.VERSION_CODES.VANILLA_ICE_CREAM,
                hasPersistedConfig = true,
            ),
        )
        assertFalse(
            TunnelBootReceiver.shouldStartServiceOnBoot(
                sdkInt = Build.VERSION_CODES.VANILLA_ICE_CREAM + 1,
                hasPersistedConfig = true,
            ),
        )
    }
}
