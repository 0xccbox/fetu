package com.fetu.app

import com.fetu.app.tunnel.PhysicalNetworkSupport
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.net.InetAddress

class FetuVpnServiceTest {

    @Test
    fun killSwitchActionConstant_matchesServiceContract() {
        assertEquals("com.fetu.app.ACTION_SET_KILL_SWITCH", FetuVpnService.ACTION_SET_KILL_SWITCH)
    }

    @Test
    fun classifyCoreLogLine_returnsSanitizedCategoryCodes() {
        assertEquals(
            "core_warn:handshake_timeout",
            FetuVpnService.classifyCoreLogLine("ERROR [1.2.3.4]: i/o timeout while dialing"),
        )
        assertEquals(
            "core_warn:tls_error",
            FetuVpnService.classifyCoreLogLine("WARN tls x509 verify failed for hidden.example"),
        )
        assertEquals(
            "core_warn:auth_failed",
            FetuVpnService.classifyCoreLogLine("ERROR invalid uuid"),
        )
        assertEquals(
            "core_warn:connection_reset",
            FetuVpnService.classifyCoreLogLine("WARN connection reset by peer"),
        )
        assertEquals(
            "core_warn:network_unreachable",
            FetuVpnService.classifyCoreLogLine("ERROR network is unreachable"),
        )
        assertEquals(
            "core_warn:route_failed",
            FetuVpnService.classifyCoreLogLine("FATAL tun route conflict"),
        )
        assertNull(FetuVpnService.classifyCoreLogLine("INFO inbound started"))
        assertNull(FetuVpnService.classifyCoreLogLine(null))
    }

    @Test
    fun physicalNetworkFilter_rejectsVpnEvenIfValidatedAndUnmetered() {
        assertFalse(
            PhysicalNetworkSupport.hasPhysicalInternetCapabilities(
                hasInternet = true,
                notVpn = false,
                validated = true,
                notMetered = true,
            ),
        )
        assertTrue(
            PhysicalNetworkSupport.hasPhysicalInternetCapabilities(
                hasInternet = true,
                notVpn = true,
                validated = true,
                notMetered = true,
                requireValidated = true,
                requireNotMetered = true,
            ),
        )
    }

    @Test
    fun resolveSystemInternetState_separatesNoNetworkFromUnvalidated() {
        // ОС подтвердила выход в интернет на не-VPN сети — интернет есть.
        assertEquals(
            true,
            PhysicalNetworkSupport.resolveSystemInternetState(
                anyPhysicalNetwork = true,
                anyValidatedNetwork = true,
            ),
        )
        // Сеть есть, но выход не подтверждён (портал, оборванный роутер,
        // заблокирован проверочный узел ОС) — вывода нет, решают сетевые точки.
        assertNull(
            PhysicalNetworkSupport.resolveSystemInternetState(
                anyPhysicalNetwork = true,
                anyValidatedNetwork = false,
            ),
        )
        // Физической сети нет вовсе: утечки невозможны, туннель не рвём.
        assertEquals(
            false,
            PhysicalNetworkSupport.resolveSystemInternetState(
                anyPhysicalNetwork = false,
                anyValidatedNetwork = false,
            ),
        )
    }

    @Test
    fun probeTcp_triesEveryAddressUntilOneConnects() {
        val first = InetAddress.getByAddress(byteArrayOf(1, 1, 1, 1))
        val second = InetAddress.getByAddress(byteArrayOf(8, 8, 8, 8))
        val attempted = mutableListOf<InetAddress>()
        val connected = PhysicalNetworkProbe.connectFirstAvailable(
            addresses = listOf(first, second),
            budgetMs = 3000,
            startedAtMs = 0L,
            clock = { 0L },
        ) { address, _ ->
            attempted.add(address)
            address == second
        }
        assertTrue(connected)
        assertEquals(listOf(first, second), attempted)
    }

    @Test
    fun probeTcp_givesUpWhenBudgetIsSpent() {
        val first = InetAddress.getByAddress(byteArrayOf(1, 1, 1, 1))
        val second = InetAddress.getByAddress(byteArrayOf(8, 8, 8, 8))
        var now = 0L
        val attempted = mutableListOf<InetAddress>()
        val connected = PhysicalNetworkProbe.connectFirstAvailable(
            addresses = listOf(first, second),
            budgetMs = 3000,
            startedAtMs = 0L,
            clock = { now },
        ) { address, remainingMs ->
            attempted.add(address)
            // Первый адрес съел весь бюджет — второй не опрашивается.
            now += remainingMs.toLong()
            false
        }
        assertFalse(connected)
        assertEquals(listOf(first), attempted)
    }

    @Test
    fun probeTcp_returnsFalseWithoutAddresses() {
        val connected = PhysicalNetworkProbe.connectFirstAvailable(
            addresses = emptyList(),
            budgetMs = 3000,
            startedAtMs = 0L,
            clock = { 0L },
        ) { _, _ -> true }
        assertFalse(connected)
    }

    @Test
    fun parseIpLiteral_readsIpv4WithoutDns() {
        val parsed = PhysicalNetworkProbe.parseIpLiteral("77.88.8.8")
        assertEquals(listOf(InetAddress.getByAddress(byteArrayOf(77, 88, 8, 8))), parsed)
    }

    @Test
    fun parseIpLiteral_readsIpv6WithoutDns() {
        // Ожидаемые адреса заданы байтами: тест не должен зависеть от резолвера.
        assertEquals(
            listOf(
                InetAddress.getByAddress(
                    byteArrayOf(
                        0x20, 0x01, 0x48, 0x60, 0x48, 0x60, 0, 0, 0, 0, 0, 0, 0, 0, 0x88.toByte(), 0x88.toByte(),
                    ),
                ),
            ),
            PhysicalNetworkProbe.parseIpLiteral("[2001:4860:4860::8888]"),
        )
        assertEquals(
            listOf(
                InetAddress.getByAddress(
                    byteArrayOf(0, 1, 0, 2, 0, 3, 0, 4, 0, 5, 0, 6, 0, 7, 0, 8),
                ),
            ),
            PhysicalNetworkProbe.parseIpLiteral("1:2:3:4:5:6:7:8"),
        )
        assertEquals(
            listOf(InetAddress.getByAddress(ByteArray(16))),
            PhysicalNetworkProbe.parseIpLiteral("::"),
        )
    }

    @Test
    fun parseIpLiteral_countsIpv4SuffixAsTwoGroups() {
        // Полный адрес с IPv4-суффиксом — это восемь групп: 6 hex + 2.
        assertEquals(
            listOf(
                InetAddress.getByAddress(
                    byteArrayOf(0, 1, 0, 2, 0, 3, 0, 4, 0, 5, 0, 6, 1, 2, 3, 4),
                ),
            ),
            PhysicalNetworkProbe.parseIpLiteral("1:2:3:4:5:6:1.2.3.4"),
        )
        // IPv4-mapped: `::ffff:1.2.3.4`.
        assertEquals(
            listOf(
                InetAddress.getByAddress(
                    byteArrayOf(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0xFF.toByte(), 0xFF.toByte(), 1, 2, 3, 4),
                ),
            ),
            PhysicalNetworkProbe.parseIpLiteral("::ffff:1.2.3.4"),
        )
        // Девять групп адресом не являются — и в DNS уходить не должны.
        assertNull(PhysicalNetworkProbe.parseIpLiteral("1:2:3:4:5:6:7::1.2.3.4"))
        assertNull(PhysicalNetworkProbe.parseIpLiteral("1:2:3:4:5:6:7:1.2.3.4"))
        assertNull(PhysicalNetworkProbe.parseIpLiteral("::1:2:3:4:5:6:7:8"))
        assertNull(PhysicalNetworkProbe.parseIpLiteral("1:2:3:4:5:6:7:8::"))
    }

    @Test
    fun parseIpLiteral_rejectsDomainNamesAndBrokenAddresses() {
        assertNull(PhysicalNetworkProbe.parseIpLiteral("probe.example.com"))
        assertNull(PhysicalNetworkProbe.parseIpLiteral("1.1.1.1.1"))
        assertNull(PhysicalNetworkProbe.parseIpLiteral("999.1.1.1"))
        assertNull(PhysicalNetworkProbe.parseIpLiteral("dead.beef"))
        assertNull(PhysicalNetworkProbe.parseIpLiteral(""))
        // Строка с двоеточием, но не IPv6: не должна уходить в DNS.
        assertNull(PhysicalNetworkProbe.parseIpLiteral("dead:beef"))
        assertNull(PhysicalNetworkProbe.parseIpLiteral("1::2::3"))
        assertNull(PhysicalNetworkProbe.parseIpLiteral("1:2:3:4:5:6:7:8:9"))
        assertNull(PhysicalNetworkProbe.parseIpLiteral("2001:db8::1%eth0"))
        assertNull(PhysicalNetworkProbe.parseIpLiteral("1:2:3:4:5:6:7:"))
        assertNull(PhysicalNetworkProbe.parseIpLiteral("1:2:3:4:5:6:7:1.2.3.4.5"))
    }

    @Test
    fun safeMapInterfaces_catchesEnumerationAndPerElementExceptions() {
        val failedEnumeration = PhysicalNetworkSupport.safeMapInterfaces<String, String>(
            provider = { throw java.net.SocketException("netlink denied") },
            mapper = { it },
        )
        assertTrue(failedEnumeration.isEmpty())

        val partial = PhysicalNetworkSupport.safeMapInterfaces<String, String>(
            provider = { java.util.Collections.enumeration(listOf("eth0", "broken", "wlan0")) },
            mapper = { item ->
                if (item == "broken") throw SecurityException("denied")
                item.uppercase()
            },
        )
        assertEquals(listOf("ETH0", "WLAN0"), partial)
    }

    @Test
    fun classifiesLibboxMessageWithoutDependingOnSeverityInTheText() {
        assertEquals(
            "core_warn:handshake_timeout",
            FetuVpnSupport.classifyCoreLogLine("dial 203.0.113.9:443 failed: i/o timeout"),
        )
        assertNull(FetuVpnSupport.classifyCoreLogLine("unexpected failure for an opaque identifier"))
    }

    @Test
    fun restoreFailuresExposeStableCodes() {
        assertEquals("VPN_RESTORE_CONFIG_MISSING", FetuVpnSupport.vaultBootFailureCode(VaultLoad.Missing))
        assertEquals("VPN_RESTORE_CONFIG_UNAVAILABLE", FetuVpnSupport.vaultBootFailureCode(VaultLoad.Unavailable))
        assertEquals("VPN_RESTORE_CONFIG_CORRUPT", FetuVpnSupport.vaultBootFailureCode(VaultLoad.Corrupt))
        assertEquals("VPN_RESTORE_KEY_LOST", FetuVpnSupport.vaultBootFailureCode(VaultLoad.KeyLost))
        assertEquals("VPN_RESTORE_MODULE_REQUIRED", FetuVpnSupport.RESTORE_MODULE_REQUIRED)
    }

    @Test
    fun durationSecondsSince_computesMonotonicSessionUptime() {
        assertEquals(0L, FetuVpnSupport.durationSecondsSince(0L, 50_000L))
        assertEquals(0L, FetuVpnSupport.durationSecondsSince(50_000L, 40_000L))
        assertEquals(125L, FetuVpnSupport.durationSecondsSince(10_000L, 135_900L))
    }

    @Test
    fun systemVpnLockdownState_prefersServiceAndMapsSettingsHonestly() {
        // Живой сервис (API 29+) знает статус лучше системных настроек.
        assertEquals(
            mapOf("alwaysOn" to true, "lockdown" to false),
            FetuVpnSupport.systemVpnLockdownState(
                ownPackage = "com.fetu.app",
                serviceState = true to false,
                settingsState = null,
            ),
        )
        // Без сервиса читаем настройки: always-on только для своего пакета.
        assertEquals(
            mapOf("alwaysOn" to true, "lockdown" to true),
            FetuVpnSupport.systemVpnLockdownState(
                ownPackage = "com.fetu.app",
                serviceState = null,
                settingsState = "com.fetu.app" to true,
            ),
        )
        assertEquals(
            mapOf("alwaysOn" to false, "lockdown" to false),
            FetuVpnSupport.systemVpnLockdownState(
                ownPackage = "com.fetu.app",
                serviceState = null,
                settingsState = "other.vpn.app" to true,
            ),
        )
        assertEquals(
            mapOf("alwaysOn" to false, "lockdown" to false),
            FetuVpnSupport.systemVpnLockdownState(
                ownPackage = "com.fetu.app",
                serviceState = false to true,
                settingsState = "com.fetu.app" to true,
            ),
        )
        assertEquals(
            mapOf("alwaysOn" to false, "lockdown" to false),
            FetuVpnSupport.systemVpnLockdownState(
                ownPackage = "com.fetu.app",
                serviceState = null,
                settingsState = null to true,
            ),
        )
        // Ничего не прочитано — честный null, UI статус не показывает.
        assertNull(
            FetuVpnSupport.systemVpnLockdownState(
                ownPackage = "com.fetu.app",
                serviceState = null,
                settingsState = null,
            ),
        )
    }
}
