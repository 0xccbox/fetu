package com.fetu.app

import android.content.pm.PackageManager
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor
import java.io.File

/**
 * Общие правила построения Android TUN-интерфейса для всех ядер.
 *
 * Строит dual-stack (IPv4 + IPv6) конфигурацию по умолчанию для защиты от утечек
 * и автоматически откатывается на IPv4-only, если в ядре устройства отключён IPv6
 * (`disable_ipv6=1`) или `VpnService.Builder.establish()` отверг IPv6-адрес.
 */
internal object TunConfigurator {

    /** Приватный ULA-адрес TUN-интерфейса, если ядро не задало IPv6. */
    const val FALLBACK_INET6_ADDRESS = "fdfe:dcba:9876::1"

    /** Префикс ULA-адреса (хватает point-to-point). */
    const val FALLBACK_INET6_PREFIX = 126

    internal const val FALLBACK_INET4_ADDRESS = "172.19.0.1"
    internal const val FALLBACK_INET4_PREFIX = 30
    const val FALLBACK_DNS_TUN = "172.19.0.2"
    internal const val FALLBACK_DNS_PUBLIC = "1.1.1.1"
    const val DEFAULT_MTU = 1500

    private val disableIpv6Paths = listOf(
        "/proc/sys/net/ipv6/conf/all/disable_ipv6",
        "/proc/sys/net/ipv6/conf/default/disable_ipv6",
    )

    /** Возвращает `true`, если IPv6 отключён на уровне ядра устройства. */
    fun isKernelIpv6Disabled(readSysctl: (String) -> String? = ::readProcFile): Boolean =
        disableIpv6Paths.any { path ->
            try {
                readSysctl(path)?.trim() == "1"
            } catch (_: Exception) {
                false
            }
        }

    /** Проверяет, следует ли добавлять DNS-сервер в TUN при текущем режиме IPv6. */
    fun shouldIncludeDns(dnsServer: String, includeIpv6: Boolean): Boolean =
        dnsServer.isNotBlank() && (includeIpv6 || !dnsServer.contains(':'))

    /**
     * Создаёт TUN-интерфейс через [attempt] с автоматическим откатом на IPv4-only.
     */
    fun <T> establishWithFallback(
        initialIncludeIpv6: Boolean,
        logWarn: (String) -> Unit,
        onIpv4OnlyFallback: () -> Unit = {},
        attempt: (includeIpv6: Boolean) -> T?,
    ): T? {
        if (initialIncludeIpv6) {
            val dualStack = attempt(true)
            if (dualStack != null) return dualStack
            logWarn("Dual-stack TUN establish failed, retrying IPv4-only")
            // Вызывающий может учесть, что интерфейс будет без IPv6-маршрутов.
            onIpv4OnlyFallback()
        }
        return attempt(false)
    }

    /**
     * Создаёт полный TUN для shoes или Kill Switch. Android установит маршрут
     * только после успешного добавления адресов, DNS и маршрутов.
     *
     * [includePackages]/[excludePackages] — фильтры приложений ядра shoes
     * (правила «по приложениям» применяет ОС). Пустые списки — TUN без
     * фильтров, как у Kill Switch.
     *
     * При IPv4-only адреса, маршруты и DNS IPv6 полностью опущены. Android
     * блокирует такое семейство, пока явно не вызван `allowFamily`.
     */
    fun establishFullTunnel(
        vpnService: VpnService,
        mtu: Int,
        logWarn: (String) -> Unit,
        logError: (String, Exception) -> Unit,
        includePackages: List<String> = emptyList(),
        excludePackages: List<String> = emptyList(),
    ): ParcelFileDescriptor? = establishWithFallback(
        initialIncludeIpv6 = !isKernelIpv6Disabled(),
        logWarn = logWarn,
    ) { includeIpv6 ->
        try {
            val builder = newBuilder(vpnService, mtu, logWarn)
                .addAddress(FALLBACK_INET4_ADDRESS, FALLBACK_INET4_PREFIX)
                .addDnsServer(FALLBACK_DNS_TUN)
                .addRoute("0.0.0.0", 0)
            if (includeIpv6) {
                builder.addAddress(FALLBACK_INET6_ADDRESS, FALLBACK_INET6_PREFIX)
                builder.addRoute("::", 0)
            }
            applyPackageFilters(builder, vpnService, includePackages, excludePackages)
            builder.establish()
        } catch (e: Exception) {
            logError("Full TUN establish failed (ipv6=$includeIpv6)", e)
            null
        }
    }

    internal fun newBuilder(vpnService: VpnService, mtu: Int, logWarn: (String) -> Unit): VpnService.Builder {
        val builder = vpnService.Builder().setSession("Fetu").setMtu(mtu)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) builder.setMetered(false)
        try {
            builder.setBlocking(true)
        } catch (e: Exception) {
            logWarn("Failed to enable blocking mode: ${e.javaClass.simpleName}")
        }
        return builder
    }

    /**
     * Применяет фильтры приложений к [builder].
     *
     * Android запрещает вызывать addAllowedApplication и
     * addDisallowedApplication одновременно (бросает IllegalStateException).
     * Само приложение ([vpnService.packageName]) намеренно остаётся внутри
     * TUN: это гарантирует честность 204-зонда в Dart и соблюдение Kill Switch
     * (инвариант #4), а хосты подписок обходят туннель через bypass-правила.
     */
    fun applyPackageFilters(
        builder: VpnService.Builder,
        vpnService: VpnService,
        includePackages: List<String>,
        excludePackages: List<String>,
    ) {
        val include = if (includePackages.isEmpty()) {
            emptyList()
        } else {
            // include-режим: собственный пакет обязан остаться в TUN,
            // иначе зонды и метрики пойдут мимо VPN.
            listOf(vpnService.packageName) + includePackages.filter { it != vpnService.packageName }
        }
        if (include.isNotEmpty()) {
            for (pkg in include) {
                try {
                    builder.addAllowedApplication(pkg)
                } catch (_: PackageManager.NameNotFoundException) {
                }
            }
            return
        }
        for (pkg in excludePackages) {
            try {
                builder.addDisallowedApplication(pkg)
            } catch (_: PackageManager.NameNotFoundException) {
            }
        }
    }

    private fun readProcFile(path: String): String? =
        runCatching { File(path).readText() }.getOrNull()
}
