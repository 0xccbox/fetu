package com.fetu.app.tunnel.singbox

import android.net.DnsResolver
import android.net.Network
import android.os.Build
import android.os.CancellationSignal
import android.system.OsConstants
import io.nekohasekai.libbox.ExchangeContext
import io.nekohasekai.libbox.LocalDNSTransport
import java.net.Inet4Address
import java.net.Inet6Address
import java.net.InetAddress
import java.util.concurrent.CountDownLatch
import java.util.concurrent.ExecutorService
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Транспорт локального DNS для libbox поверх активной физической сети Android.
 *
 * Изолирует системные DNS-запросы (`lookup` и `rawQuery`) в обход TUN-интерфейса.
 */
internal class AndroidLocalDnsTransport(
    private val physicalNetworkProvider: () -> Network?,
    private val dnsExecutor: ExecutorService,
) : LocalDNSTransport {

    override fun raw(): Boolean = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q

    override fun lookup(ctx: ExchangeContext, network: String, domain: String) {
        val cleanDomain = domain.trimEnd('.')
        val physicalNetwork = physicalNetworkProvider()
        try {
            val addrs = if (physicalNetwork != null) {
                physicalNetwork.getAllByName(cleanDomain)
            } else {
                InetAddress.getAllByName(cleanDomain)
            }
            val filtered = addrs.filter { addr ->
                when (network) {
                    "ip4" -> addr is Inet4Address
                    "ip6" -> addr is Inet6Address
                    else -> true
                }
            }.mapNotNull { it.hostAddress }
            ctx.success(filtered.joinToString("\n"))
        } catch (_: Exception) {
            ctx.errnoCode(OsConstants.EAI_FAIL)
        }
    }

    override fun exchange(ctx: ExchangeContext, message: ByteArray) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            ctx.errnoCode(OsConstants.ENOSYS)
            return
        }
        val physicalNetwork = physicalNetworkProvider()
        if (physicalNetwork == null) {
            ctx.errnoCode(OsConstants.ENETUNREACH)
            return
        }
        val signal = CancellationSignal()
        val latch = CountDownLatch(1)
        val completed = AtomicBoolean(false)
        ctx.onCancel {
            signal.cancel()
            if (completed.compareAndSet(false, true)) {
                ctx.errnoCode(OsConstants.ECANCELED)
            }
            latch.countDown()
        }
        try {
            DnsResolver.getInstance().rawQuery(
                physicalNetwork,
                message,
                DnsResolver.FLAG_EMPTY,
                dnsExecutor,
                signal,
                object : DnsResolver.Callback<ByteArray> {
                    override fun onAnswer(answer: ByteArray, rcode: Int) {
                        try {
                            if (completed.compareAndSet(false, true)) {
                                if (rcode == 0) {
                                    ctx.rawSuccess(answer)
                                } else {
                                    ctx.errorCode(rcode)
                                }
                            }
                        } finally {
                            latch.countDown()
                        }
                    }

                    override fun onError(error: DnsResolver.DnsException) {
                        try {
                            if (completed.compareAndSet(false, true)) {
                                ctx.errnoCode(OsConstants.EIO)
                            }
                        } finally {
                            latch.countDown()
                        }
                    }
                },
            )
        } catch (_: Exception) {
            if (completed.compareAndSet(false, true)) {
                ctx.errnoCode(OsConstants.EIO)
            }
            latch.countDown()
            return
        }
        try {
            if (!latch.await(10, TimeUnit.SECONDS)) {
                signal.cancel()
                if (completed.compareAndSet(false, true)) {
                    ctx.errnoCode(OsConstants.ETIMEDOUT)
                }
            }
        } catch (_: InterruptedException) {
            signal.cancel()
            if (completed.compareAndSet(false, true)) {
                ctx.errnoCode(OsConstants.EINTR)
            }
        }
    }
}
