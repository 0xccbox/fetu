package com.fetu.app

import android.content.Intent
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class TunnelBootReceiverTest {
    @Test
    fun startsAfterUnlockOnlyForBootCompletedWithSavedConfig() {
        assertTrue(TunnelBootReceiver.shouldStartServiceOnBoot(Intent.ACTION_BOOT_COMPLETED) { true })
        assertFalse(TunnelBootReceiver.shouldStartServiceOnBoot(Intent.ACTION_BOOT_COMPLETED) { false })
        assertFalse(TunnelBootReceiver.shouldStartServiceOnBoot(Intent.ACTION_LOCKED_BOOT_COMPLETED) {
            error("Should not touch credential-protected storage before unlock")
        })
        assertFalse(TunnelBootReceiver.shouldStartServiceOnBoot(null) { error("Unexpected broadcast") })
    }

    @Test
    fun skipsDelayedBootReplayForVaultSavedInCurrentBoot() {
        assertFalse(
            TunnelBootReceiver.shouldStartServiceOnBoot(
                Intent.ACTION_BOOT_COMPLETED,
                hasPersistedConfig = { true },
                savedInCurrentBoot = { true },
            ),
        )
        assertTrue(
            TunnelBootReceiver.shouldStartServiceOnBoot(
                Intent.ACTION_BOOT_COMPLETED,
                hasPersistedConfig = { true },
                savedInCurrentBoot = { false },
            ),
        )
        assertTrue(
            TunnelBootReceiver.isDelayedBootReplay(
                Intent.ACTION_BOOT_COMPLETED,
                hasPersistedConfig = { true },
                savedInCurrentBoot = { true },
            ),
        )
        assertFalse(
            TunnelBootReceiver.isDelayedBootReplay(
                Intent.ACTION_BOOT_COMPLETED,
                hasPersistedConfig = { true },
                savedInCurrentBoot = { false },
            ),
        )
    }
}
