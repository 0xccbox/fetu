package com.fetu.app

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
        assertEquals(VaultLoad.Ready(TunnelConfigRecord("{}", null)), read("{}\u0000   "))
        assertEquals(VaultLoad.Ready(TunnelConfigRecord("{}", "session")), read("{}\u0000singBox\u0000session"))
        assertEquals(VaultLoad.Ready(TunnelConfigRecord("{}", null)), read("{}\u0000\u0000"))
        assertSame(VaultLoad.Missing, read("{}\u0000shoes\u0000session"))
        assertSame(VaultLoad.Missing, read("{}\u0000shoes\u0000\u0000a.b\u001fc.d\u0000e.f"))
        assertSame(VaultLoad.Missing, read("listeners:\n  - {}\u0000singBox\u0000session"))
        assertEquals(
            VaultLoad.Ready(TunnelConfigRecord("""{"dns":{},"outbounds":[]}""", "session")),
            read("""{"dns":{},"experimental":{"clash_api":{}},"outbounds":[]}""" + "\u0000singBox\u0000session"),
        )
        assertEquals(
            VaultLoad.Ready(TunnelConfigRecord("""{"dns":{}}""", null)),
            read("""{"dns":{},"experimental":{"clash_api":{}}}""" + "\u0000"),
        )
        assertEquals(
            VaultLoad.Ready(TunnelConfigRecord("""{"experimental":{"cache_file":{"enabled":true}},"dns":{}}""", "s")),
            read("""{"experimental":{"clash_api":{},"cache_file":{"enabled":true}},"dns":{}}""" + "\u0000s"),
        )
        assertEquals(
            """{"outbounds":[{"tag":"experimental"}]}""",
            TunnelConfigVault.stripLegacyClashApi("""{"outbounds":[{"tag":"experimental"}]}"""),
        )
    }

    @Test
    fun detectsLoopbackSocksOutboundRequiringExternalModuleRuntime() {
        fun requires(config: String) = TunnelConfigVault.requiresExternalModuleRuntime(config)

        assertEquals(
            true,
            requires(
                """{"outbounds":[{"type":"socks","tag":"proxy","server":"127.0.0.1","server_port":45678,"version":"5"}]}""",
            ),
        )
        assertEquals(
            true,
            requires("""{"outbounds": [ {"type": "socks", "server": "::1"} ]}"""),
        )
        assertEquals(
            true,
            requires("""{"outbounds":[{"type":"socks","server":"localhost"}]}"""),
        )
        assertEquals(
            false,
            requires("""{"outbounds":[{"type":"socks","server":"203.0.113.5","server_port":1080}]}"""),
        )
        assertEquals(
            false,
            requires("""{"outbounds":[{"type":"vless","tag":"proxy","server":"example.com"}]}"""),
        )
        assertEquals(
            false,
            requires("""{"route":{"rules":[{"domain":["127.0.0.1"],"outbound":"direct"}]}}"""),
        )
        assertEquals(false, requires("{}"))
        assertEquals(false, requires("""{"outbounds":[]}"""))
    }

    private fun encrypt(payload: String): ByteArray {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key)
        return cipher.iv + cipher.doFinal(payload.toByteArray())
    }
}
