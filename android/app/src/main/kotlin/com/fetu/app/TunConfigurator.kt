package com.fetu.app

import android.content.pm.PackageManager
import android.net.IpPrefix
import android.net.ProxyInfo
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor
import io.nekohasekai.libbox.RoutePrefixIterator
import io.nekohasekai.libbox.StringIterator
import io.nekohasekai.libbox.TunOptions
import java.io.File
import java.net.InetAddress

/** Префикс адреса или маршрута, извлечённый из одноразового итератора libbox. */
internal data class TunPrefix(
    val address: String,
    val prefix: Int,
)

/**
 * Иммутабельный снимок [TunOptions] для повторного построения TUN без повторного
 * чтения stateful-итераторов libbox (например, при фолбэке на IPv4-only).
 */
internal data class TunOptionsSnapshot(
    val mtu: Int,
    val autoRoute: Boolean,
    val inet4Addresses: List<TunPrefix>,
    val inet6Addresses: List<TunPrefix>,
    val dnsServers: List<String>,
    val inet4RouteAddresses: List<TunPrefix>,
    val inet4RouteRanges: List<TunPrefix>,
    val inet6RouteAddresses: List<TunPrefix>,
    val inet6RouteRanges: List<TunPrefix>,
    val inet4RouteExcludes: List<TunPrefix>,
    val inet6RouteExcludes: List<TunPrefix>,
    val includePackages: List<String>,
    val excludePackages: List<String>,
    val isHttpProxyEnabled: Boolean,
    val httpProxyServer: String?,
    val httpProxyServerPort: Int,
    val httpProxyBypassDomains: List<String>,
)

/**
 * Конфигуратор Android TUN-интерфейса для [FetuPlatformBridge].
 *
 * Строит dual-stack (IPv4 + IPv6) конфигурацию по умолчанию для защиты от утечек
 * и автоматически откатывается на IPv4-only, если в ядре отключён IPv6
 * (`disable_ipv6=1`) или `VpnService.Builder.establish()` отверг IPv6-адрес.
 */
internal object TunConfigurator {

    /** Приватный ULA-адрес TUN-интерфейса, если ядро не задало IPv6. */
    const val FALLBACK_INET6_ADDRESS = "fdfe:dcba:9876::1"

    /** Префикс ULA-адреса (хватает point-to-point). */
    const val FALLBACK_INET6_PREFIX = 126

    private const val FALLBACK_INET4_ADDRESS = "172.19.0.1"
    private const val FALLBACK_INET4_PREFIX = 30
    const val FALLBACK_DNS_TUN = "172.19.0.2"
    private const val FALLBACK_DNS_PUBLIC = "1.1.1.1"
    const val DEFAULT_MTU = 1500

    private val disableIpv6Paths = listOf(
        "/proc/sys/net/ipv6/conf/all/disable_ipv6",
        "/proc/sys/net/ipv6/conf/default/disable_ipv6",
    )

    /** Извлекает данные [TunOptions] за один проход по итераторам. */
    fun snapshot(options: TunOptions): TunOptionsSnapshot {
        val httpProxyEnabled = runCatching {
            options.isHTTPProxyEnabled && Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q
        }.getOrDefault(false)
        return TunOptionsSnapshot(
            mtu = options.mtu.takeIf { it > 0 } ?: DEFAULT_MTU,
            autoRoute = options.autoRoute,
            inet4Addresses = drainPrefixes { options.inet4Address },
            inet6Addresses = drainPrefixes { options.inet6Address },
            dnsServers = drainStrings { options.dnsServerAddress },
            inet4RouteAddresses = drainPrefixes { options.inet4RouteAddress },
            inet4RouteRanges = drainPrefixes { options.inet4RouteRange },
            inet6RouteAddresses = drainPrefixes { options.inet6RouteAddress },
            inet6RouteRanges = drainPrefixes { options.inet6RouteRange },
            inet4RouteExcludes = drainPrefixes { options.inet4RouteExcludeAddress },
            inet6RouteExcludes = drainPrefixes { options.inet6RouteExcludeAddress },
            includePackages = drainStrings { options.includePackage },
            excludePackages = drainStrings { options.excludePackage },
            isHttpProxyEnabled = httpProxyEnabled,
            httpProxyServer = if (httpProxyEnabled) runCatching { options.httpProxyServer }.getOrNull() else null,
            httpProxyServerPort = if (httpProxyEnabled) runCatching { options.httpProxyServerPort }.getOrDefault(0) else 0,
            httpProxyBypassDomains = if (httpProxyEnabled) drainStrings { options.httpProxyBypassDomain } else emptyList(),
        )
    }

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
     * Собирает и устанавливает [VpnService.Builder] по [snapshot].
     *
     * [onIpv4OnlyFallback] сообщает, что после отказа dual-stack используется
     * IPv4-only интерфейс. Для блокировки отсутствующего семейства Android
     * не должен получать `allowFamily`, адрес, маршрут или DNS этого семейства.
     */
    fun establishTun(
        vpnService: VpnService,
        snapshot: TunOptionsSnapshot,
        logWarn: (String) -> Unit,
        logError: (String, Exception) -> Unit,
        onIpv4OnlyFallback: () -> Unit = {},
    ): ParcelFileDescriptor? = establishWithFallback(
        initialIncludeIpv6 = !isKernelIpv6Disabled(),
        logWarn = logWarn,
        onIpv4OnlyFallback = onIpv4OnlyFallback,
    ) { includeIpv6 ->
        val builder = configureBuilder(vpnService, snapshot, includeIpv6, logWarn)
        try {
            builder.establish()
        } catch (e: Exception) {
            // e.message может содержать системные детали (адреса/маршруты) — в лог
            // идёт только класс исключения (правило 16).
            if (includeIpv6) {
                logWarn("Dual-stack TUN establish threw: ${e.javaClass.simpleName}")
            } else {
                logError("VpnService.Builder.establish() threw (ipv6=false)", e)
            }
            null
        }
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

    private fun newBuilder(vpnService: VpnService, mtu: Int, logWarn: (String) -> Unit): VpnService.Builder {
        val builder = vpnService.Builder().setSession("Fetu").setMtu(mtu)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) builder.setMetered(false)
        try {
            builder.setBlocking(true)
        } catch (e: Exception) {
            logWarn("Failed to enable blocking mode: ${e.javaClass.simpleName}")
        }
        return builder
    }

    private fun configureBuilder(
        vpnService: VpnService,
        snapshot: TunOptionsSnapshot,
        includeIpv6: Boolean,
        logWarn: (String) -> Unit,
    ): VpnService.Builder {
        val builder = newBuilder(vpnService, snapshot.mtu, logWarn)

        addAddresses(builder, snapshot, includeIpv6, logWarn)

        if (snapshot.autoRoute) {
            addDnsServers(builder, snapshot.dnsServers, includeIpv6, logWarn)
            addRoutes(builder, snapshot, includeIpv6, logWarn)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                excludeRoutes(builder, snapshot.inet4RouteExcludes)
                if (includeIpv6) {
                    excludeRoutes(builder, snapshot.inet6RouteExcludes)
                }
            }
            applyPackageFilters(
                builder,
                vpnService,
                snapshot.includePackages,
                snapshot.excludePackages,
            )
        }

        if (snapshot.isHttpProxyEnabled && Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val host = snapshot.httpProxyServer
            if (!host.isNullOrBlank()) {
                try {
                    builder.setHttpProxy(
                        ProxyInfo.buildDirectProxy(
                            host,
                            snapshot.httpProxyServerPort,
                            snapshot.httpProxyBypassDomains,
                        ),
                    )
                } catch (e: Exception) {
                    logWarn("Failed to configure HTTP proxy: ${e.javaClass.simpleName}")
                }
            }
        }

        return builder
    }

    private fun addAddresses(
        builder: VpnService.Builder,
        snapshot: TunOptionsSnapshot,
        includeIpv6: Boolean,
        logWarn: (String) -> Unit,
    ) {
        var addedInet4 = false
        for (item in snapshot.inet4Addresses) {
            try {
                builder.addAddress(item.address, item.prefix)
                addedInet4 = true
            } catch (e: Exception) {
                logWarn("Failed to add IPv4 address: ${e.javaClass.simpleName}")
            }
        }
        if (!addedInet4) {
            try {
                builder.addAddress(FALLBACK_INET4_ADDRESS, FALLBACK_INET4_PREFIX)
            } catch (e: Exception) {
                logWarn("Failed to add fallback IPv4 address: ${e.javaClass.simpleName}")
            }
        }

        if (!includeIpv6) return

        var addedInet6 = false
        for (item in snapshot.inet6Addresses) {
            try {
                builder.addAddress(item.address, item.prefix)
                addedInet6 = true
            } catch (e: Exception) {
                logWarn("Failed to add IPv6 address: ${e.javaClass.simpleName}")
            }
        }
        // Защита от IPv6-утечки: если ядро не задало IPv6-адрес, но включён
        // auto_route — назначаем приватный ULA-диапазон, чтобы IPv6-трафик
        // шёл в туннель, а не мимо VPN через физический интерфейс (правило 18).
        if (snapshot.autoRoute && !addedInet6) {
            try {
                builder.addAddress(FALLBACK_INET6_ADDRESS, FALLBACK_INET6_PREFIX)
            } catch (e: Exception) {
                logWarn("Failed to add fallback IPv6 address: ${e.javaClass.simpleName}")
            }
        }
    }

    private fun addDnsServers(
        builder: VpnService.Builder,
        dnsServers: List<String>,
        includeIpv6: Boolean,
        logWarn: (String) -> Unit,
    ) {
        var addedDns = false
        for (dnsServer in dnsServers) {
            if (!shouldIncludeDns(dnsServer, includeIpv6)) continue
            try {
                builder.addDnsServer(dnsServer)
                addedDns = true
            } catch (e: Exception) {
                logWarn("Failed to add DNS server: ${e.javaClass.simpleName}")
            }
        }
        if (!addedDns) {
            try {
                builder.addDnsServer(FALLBACK_DNS_TUN)
            } catch (_: Exception) {
                try {
                    builder.addDnsServer(FALLBACK_DNS_PUBLIC)
                } catch (_: Exception) {
                }
            }
        }
    }

    private fun addRoutes(
        builder: VpnService.Builder,
        snapshot: TunOptionsSnapshot,
        includeIpv6: Boolean,
        logWarn: (String) -> Unit,
    ) {
        addFamilyRoutes(
            builder = builder,
            explicitRoutes = snapshot.inet4RouteAddresses,
            autoRoutes = snapshot.inet4RouteRanges,
            fallbackAddress = "0.0.0.0",
            familyLabel = "IPv4",
            logWarn = logWarn,
        )
        if (includeIpv6) {
            addFamilyRoutes(
                builder = builder,
                explicitRoutes = snapshot.inet6RouteAddresses,
                autoRoutes = snapshot.inet6RouteRanges,
                fallbackAddress = "::",
                familyLabel = "IPv6",
                logWarn = logWarn,
            )
        }
    }

    private fun addFamilyRoutes(
        builder: VpnService.Builder,
        explicitRoutes: List<TunPrefix>,
        autoRoutes: List<TunPrefix>,
        fallbackAddress: String,
        familyLabel: String,
        logWarn: (String) -> Unit,
    ) {
        var added = addRouteList(builder, explicitRoutes, "$familyLabel route", logWarn)
        if (!added) {
            added = addRouteList(builder, autoRoutes, "$familyLabel auto route", logWarn)
        }
        if (!added) {
            try {
                builder.addRoute(fallbackAddress, 0)
            } catch (e: Exception) {
                logWarn("Failed to add default $familyLabel route: ${e.javaClass.simpleName}")
            }
        }
    }

    private fun addRouteList(
        builder: VpnService.Builder,
        routes: List<TunPrefix>,
        label: String,
        logWarn: (String) -> Unit,
    ): Boolean {
        var addedAny = false
        for (route in routes) {
            try {
                builder.addRoute(route.address, route.prefix)
                addedAny = true
            } catch (e: Exception) {
                logWarn("Failed to add $label: ${e.javaClass.simpleName}")
            }
        }
        return addedAny
    }

    private fun excludeRoutes(builder: VpnService.Builder, excluded: List<TunPrefix>) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        for (item in excluded) {
            try {
                builder.excludeRoute(IpPrefix(InetAddress.getByName(item.address), item.prefix))
            } catch (_: Exception) {
            }
        }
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

    private fun drainPrefixes(provider: () -> RoutePrefixIterator): List<TunPrefix> {
        val result = mutableListOf<TunPrefix>()
        try {
            val iterator = provider()
            while (iterator.hasNext()) {
                val item = iterator.next()
                result.add(TunPrefix(item.address(), item.prefix()))
            }
        } catch (_: Exception) {
        }
        return result
    }

    private fun drainStrings(provider: () -> StringIterator): List<String> {
        val result = mutableListOf<String>()
        try {
            val iterator = provider()
            while (iterator.hasNext()) {
                result.add(iterator.next())
            }
        } catch (_: Exception) {
        }
        return result
    }

    private fun readProcFile(path: String): String? =
        runCatching { File(path).readText() }.getOrNull()
}
