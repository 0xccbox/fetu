package com.fetu.app

import android.content.pm.PackageManager
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor
import android.os.SystemClock
import java.io.File

/**
 * Общие правила построения Android TUN-интерфейса (sing-box и Kill Switch).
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
    const val DEFAULT_MTU = 1500

    private val disableIpv6Paths = listOf(
        "/proc/sys/net/ipv6/conf/all/disable_ipv6",
        "/proc/sys/net/ipv6/conf/default/disable_ipv6",
    )
    private const val IPV6_RETRY_AFTER_MS = 10L * 60L * 1_000L

    /**
     * Приложению на Android 11+ SELinux запрещает читать `/proc/sys/net/...`
     * (`proc_net`), поэтому чтение `disable_ipv6` возвращает `null` даже при
     * глобально выключенном IPv6. После первого отказа `establish()` с IPv6
     * запоминаем это на время процесса и больше не создаём сбойный двухстековый
     * интерфейс (иначе каждый `openTun` пересоздаёт TUN дважды и роняет потоки).
     */
    private val stateLock = Any()

    @Volatile
    private var ipv6TunRejected: Boolean = false

    /** Момент отказа (`elapsedRealtime`); отказ не «вечный» — перепроверяем раз в 10 минут. */
    @Volatile
    private var ipv6TunRejectedAtMs: Long = 0L

    @Volatile
    private var lastKnownNetworkKey: String? = null

    /** Учитывает как sysctl (если читается), так и уже подтверждённый отказ IPv6. */
    internal fun shouldIncludeIpv6InTun(
        readSysctl: (String) -> String? = ::readProcFile,
        nowMs: Long = SystemClock.elapsedRealtime(),
    ): Boolean = synchronized(stateLock) {
        if (ipv6TunRejected &&
            nowMs - ipv6TunRejectedAtMs > IPV6_RETRY_AFTER_MS
        ) {
            ipv6TunRejected = false
        }
        !ipv6TunRejected && !isKernelIpv6Disabled(readSysctl)
    }

    /** Запоминает, что системный `VpnService` отклонил IPv6-интерфейс в этой сессии. */
    internal fun noteIpv6TunRejected(
        nowMs: Long = SystemClock.elapsedRealtime(),
        networkKey: String? = null,
    ) = synchronized(stateLock) {
        if (networkKey != null && lastKnownNetworkKey != null && networkKey != lastKnownNetworkKey) {
            return@synchronized
        }
        ipv6TunRejected = true
        ipv6TunRejectedAtMs = nowMs
    }

    /** На новой физической сети (новый ключ) даём IPv6 второй шанс: там он может работать. */
    internal fun onPhysicalNetworkKeyChanged(networkKey: String) = synchronized(stateLock) {
        if (lastKnownNetworkKey != networkKey) {
            lastKnownNetworkKey = networkKey
            ipv6TunRejected = false
        }
    }

    /** Сброс флага для unit-тестов. */
    internal fun resetIpv6TunRejectionForTesting() = synchronized(stateLock) {
        ipv6TunRejected = false
        ipv6TunRejectedAtMs = 0L
        lastKnownNetworkKey = null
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
     * Создаёт полный TUN для Kill Switch. Android установит маршрут только после
     * успешного добавления адресов, DNS и маршрутов.
     *
     * При IPv4-only адреса, маршруты и DNS IPv6 полностью опущены. Android
     * блокирует такое семейство, пока явно не вызван `allowFamily`.
     */
    fun establishFullTunnel(
        vpnService: VpnService,
        mtu: Int,
        logWarn: (String) -> Unit,
        logError: (String, Exception) -> Unit,
    ): ParcelFileDescriptor? = establishWithFallback(
        initialIncludeIpv6 = shouldIncludeIpv6InTun(),
        logWarn = logWarn,
        onIpv4OnlyFallback = ::noteIpv6TunRejected,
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
