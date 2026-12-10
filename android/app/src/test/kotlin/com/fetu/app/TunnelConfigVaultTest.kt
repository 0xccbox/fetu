package com.fetu.app

import com.fetu.app.tunnel.TunnelEngine
import java.io.FileNotFoundException
import java.io.IOException
import java.security.ProviderException
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import org.junit.Assert.assertEquals
import org.junit.Assert.assertSame
import org.junit.Test

class TunnelConfigVaultTest {
    private val key = KeyGenerator.getInstance("AES").generateKey()

    @Test
    fun failedAuthenticationAndInvalidPayloadsAreCorrupt() {
        val bytes = encrypt("{}\u0000singBox\u0000session")
        bytes[bytes.lastIndex] = (bytes.last().toInt() xor 1).toByte()
        assertSame(VaultLoad.Corrupt, TunnelConfigVault.decode({ bytes }, { key }))
        assertSame(VaultLoad.Corrupt, TunnelConfigVault.decode({ ByteArray(12) }, { key }))
        assertSame(VaultLoad.Corrupt, TunnelConfigVault.decode({ encrypt("missing separator") }, { key }))
    }

    @Test
    fun unavailableKeyAndStorageAreDistinguishedFromCorruption() {
        val bytes = encrypt("{}\u0000session")
        assertSame(VaultLoad.Unavailable, TunnelConfigVault.decode({ bytes }, { throw ProviderException() }))
        assertSame(VaultLoad.Unavailable, TunnelConfigVault.decode({ throw IOException() }, { key }))
        assertSame(VaultLoad.Missing, TunnelConfigVault.decode({ throw FileNotFoundException() }, { key }))
        assertSame(VaultLoad.KeyLost, TunnelConfigVault.decode({ bytes }, { null }))
    }

    @Test
    fun readsLegacyAndCurrentRecordsWithSameEncryptionFormat() {
        fun read(payload: String) = TunnelConfigVault.decode({ encrypt(payload) }, { key })
        assertEquals(VaultLoad.Ready(TunnelConfigRecord("{}", "old session")), read("{}\u0000old session"))
        assertEquals(VaultLoad.Ready(TunnelConfigRecord("{}", null)), read("{}\u0000"))
        assertEquals(
            VaultLoad.Ready(TunnelConfigRecord("{}", "session", TunnelEngine.CORE_SHOES)),
            read("{}\u0000shoes\u0000session"),
        )
        assertEquals(
            VaultLoad.Ready(TunnelConfigRecord("{}", null, TunnelEngine.CORE_SHOES, listOf("a.b", "c.d"), listOf("e.f"))),
            read("{}\u0000shoes\u0000\u0000a.b\u001fc.d\u0000e.f"),
        )
    }

    private fun encrypt(payload: String): ByteArray {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key)
        return cipher.iv + cipher.doFinal(payload.toByteArray())
    }
}
