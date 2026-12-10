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
}
