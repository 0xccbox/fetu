package com.fetu.app.tunnel.singbox

import android.net.IpPrefix
import android.net.ProxyInfo
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor
import com.fetu.app.TunConfigurator
import io.nekohasekai.libbox.RoutePrefixIterator
import io.nekohasekai.libbox.StringIterator
import io.nekohasekai.libbox.TunOptions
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
 * Построение TUN по запросу ядра sing-box: переводит [TunOptions] в
 * `VpnService.Builder`. Общие правила (dual-stack, откат на IPv4-only, фильтры
 * приложений) живут в [TunConfigurator].
 */
internal object LibboxTunConfigurator {

    /** Извлекает данные [TunOptions] за один проход по итераторам. */
    fun snapshot(options: TunOptions): TunOptionsSnapshot {
        val httpProxyEnabled = runCatching {
            options.isHTTPProxyEnabled && Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q
        }.getOrDefault(false)
        return TunOptionsSnapshot(
            mtu = options.mtu.takeIf { it > 0 } ?: TunConfigurator.DEFAULT_MTU,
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
    ): ParcelFileDescriptor? = TunConfigurator.establishWithFallback(
        initialIncludeIpv6 = !TunConfigurator.isKernelIpv6Disabled(),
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

    private fun configureBuilder(
        vpnService: VpnService,
        snapshot: TunOptionsSnapshot,
        includeIpv6: Boolean,
        logWarn: (String) -> Unit,
    ): VpnService.Builder {
        val builder = TunConfigurator.newBuilder(vpnService, snapshot.mtu, logWarn)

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
            TunConfigurator.applyPackageFilters(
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
                builder.addAddress(TunConfigurator.FALLBACK_INET4_ADDRESS, TunConfigurator.FALLBACK_INET4_PREFIX)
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
                builder.addAddress(TunConfigurator.FALLBACK_INET6_ADDRESS, TunConfigurator.FALLBACK_INET6_PREFIX)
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
            if (!TunConfigurator.shouldIncludeDns(dnsServer, includeIpv6)) continue
            try {
                builder.addDnsServer(dnsServer)
                addedDns = true
            } catch (e: Exception) {
                logWarn("Failed to add DNS server: ${e.javaClass.simpleName}")
            }
        }
        if (!addedDns) {
            try {
                builder.addDnsServer(TunConfigurator.FALLBACK_DNS_TUN)
            } catch (_: Exception) {
                try {
                    builder.addDnsServer(TunConfigurator.FALLBACK_DNS_PUBLIC)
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
}
