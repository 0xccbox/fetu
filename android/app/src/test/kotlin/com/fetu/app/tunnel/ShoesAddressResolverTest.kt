package com.fetu.app.tunnel

import java.net.InetAddress
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** Регрессия на замкнутый круг DNS: адрес узла резолвится до старта ядра. */
class ShoesAddressResolverTest {

    private fun inet4(a: Int, b: Int, c: Int, d: Int): InetAddress =
        InetAddress.getByAddress(byteArrayOf(a.toByte(), b.toByte(), c.toByte(), d.toByte()))

    private fun inet6(vararg words: Int): InetAddress = InetAddress.getByAddress(
        ByteArray(16) { i -> ((words[i / 2] shr ((1 - i % 2) * 8)) and 0xFF).toByte() },
    )

    private fun resolver(map: Map<String, List<InetAddress>>) =
        ShoesAddressResolver { host -> map[host] ?: throw java.net.UnknownHostException(host) }

    /** Форма конфига — как у ShoesConfigGenerator: TUN + client_group с цепочкой. */
    private val sampleYaml = """
        - device_fd: __FETU_DEVICE_FD__
          mtu: 1500
          dns_hijack: true
          dns:
            servers:
              - url: 'https://1.1.1.1/'
                client_chain: [tunnel]
          rules:
            - conditions:
                all:
                  - network: udp
                  - protocol: [stun, dtls]
              action: block
        - client_group: tunnel
          client_chains:
            - chain:
                - address: "node.example.com:443"
                  protocol:
                    type: tls
                    sni_hostname: node.example.com
                    protocol:
                      type: anytls
                      password: secret
    """.trimIndent()

    @Test
    fun `домен заменяется на IPv4, SNI и порт не трогаются`() {
        val resolved = resolver(mapOf("node.example.com" to listOf(inet4(93, 184, 216, 34))))
            .resolveConfigYaml(sampleYaml)!!
        assertTrue(resolved.contains("""address: "93.184.216.34:443""""))
        // Имя проверки сертификата остаётся исходным доменом.
        assertTrue(resolved.contains("sni_hostname: node.example.com"))
        assertTrue(resolved.contains("password: secret"))
        // DNS-серверы и правила не изменились.
        assertTrue(resolved.contains("url: 'https://1.1.1.1/'"))
    }

    @Test
    fun `из каскада физически разрешается только входное звено`() {
        val yaml = """
            - client_group: tunnel
              client_chains:
                - chain:
                    - address: "relay.example.org:8443"
                      protocol:
                        type: tls
                        sni_hostname: relay.example.org
                    - address: "exit.internal.example:443"
                      protocol:
                        type: tls
                        sni_hostname: exit.internal.example
        """.trimIndent()
        val calls = mutableListOf<String>()
        val resolver = ShoesAddressResolver { host ->
            calls.add(host)
            if (host != "relay.example.org") throw java.net.UnknownHostException()
            listOf(inet4(192, 0, 2, 10))
        }
        assertEquals(
            yaml.replace("relay.example.org:8443", "192.0.2.10:8443"),
            resolver.resolveConfigYaml(yaml),
        )
        assertEquals(listOf("relay.example.org"), calls)
    }

    @Test
    fun `IP-литерал не резолвится повторно`() {
        val calls = mutableListOf<String>()
        val resolver = ShoesAddressResolver { host ->
            calls.add(host)
            listOf(inet4(9, 9, 9, 9))
        }
        for (literal in listOf("203.0.113.10:443", "[2001:db8::10]:443")) {
            val yaml = sampleYaml.replace("node.example.com:443", literal)
            assertEquals(yaml, resolver.resolveConfigYaml(yaml))
        }
        assertTrue(calls.isEmpty())
    }

    @Test
    fun `IPv6-ответ берётся в скобки`() {
        val v6 = inet6(0x2001, 0x0db8, 0, 0, 0, 0, 0, 0x0001)
        val resolved = resolver(mapOf("node.example.com" to listOf(v6)))
            .resolveConfigYaml(sampleYaml)!!
        // Java печатает IPv6 несжато — важно только, что адрес в скобках и порт на месте.
        assertTrue(
            "resolved=$resolved",
            Regex("""address: "\[[0-9a-f:]+\]:443"""").containsMatchIn(resolved),
        )
    }

    @Test
    fun `неразрешённый домен прерывает старт (null)`() {
        assertNull(resolver(emptyMap()).resolveConfigYaml(sampleYaml))
    }

    @Test
    fun `сохраняется порядок адресов выбранной физической сети`() {
        val v6 = inet6(0x2001, 0x0db8, 0, 0, 0, 0, 0, 0x0002)
        val v4 = inet4(192, 0, 2, 12)
        val v6First = resolver(mapOf("node.example.com" to listOf(v6, v4)))
            .resolveConfigYaml(sampleYaml)!!
        val v4First = resolver(mapOf("node.example.com" to listOf(v4, v6)))
            .resolveConfigYaml(sampleYaml)!!
        assertTrue(Regex("""address: "\[[0-9a-f:]+\]:443"""").containsMatchIn(v6First))
        assertTrue(v4First.contains("""address: "192.0.2.12:443""""))
    }

    @Test
    fun `таймаут DNS и отсутствие первого звена прерывают подготовку`() {
        val calls = mutableListOf<String>()
        val resolver = ShoesAddressResolver { host ->
            calls.add(host)
            throw java.util.concurrent.TimeoutException()
        }
        assertNull(resolver.resolveConfigYaml("- device_fd: __FETU_DEVICE_FD__"))
        assertTrue(calls.isEmpty())
        assertNull(resolver.resolveConfigYaml(sampleYaml))
        assertEquals(listOf("node.example.com"), calls)
    }

    @Test
    fun `зависший lookup прерывается и не блокирует следующий`() {
        val entered = java.util.concurrent.CountDownLatch(1)
        try {
            PhysicalNetworkDns.lookupWithinDeadline(timeoutMs = 500) {
                entered.countDown()
                java.util.concurrent.CountDownLatch(1).await()
                emptyList()
            }
            org.junit.Assert.fail("lookup must expire")
        } catch (_: java.util.concurrent.TimeoutException) {
            assertEquals(0L, entered.count)
        }
        val address = inet4(192, 0, 2, 15)
        assertEquals(listOf(address), PhysicalNetworkDns.lookupWithinDeadline { listOf(address) })
    }

    @Test
    fun `splitHostPort разбирает скобочный IPv6 и обычный адрес`() {
        val resolver = resolver(emptyMap())
        assertEquals("example.com" to 443, resolver.splitHostPort("example.com:443"))
        assertEquals("2001:db8::1" to 443, resolver.splitHostPort("[2001:db8::1]:443"))
        assertNull(resolver.splitHostPort("example.com"))
        assertNull(resolver.splitHostPort("example.com:notaport"))
    }
}
