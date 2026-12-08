package com.fetu.app.tunnel

import android.net.TrafficStats
import android.os.Process
import android.os.SystemClock

/**
 * Счётчики трафика ядра shoes через статистику собственного процесса.
 *
 * shoes v0.3.8 не отдаёт счётчики через FFI, поэтому объём и скорость
 * берутся из системной статистики UID приложения: почти весь этот трафик —
 * шифрованный поток через VPN-узел (защищённые сокеты) плюс собственные
 * запросы приложения, которые идут в туннеле. Базовая линия снимается при
 * старте сессии, поэтому [sample] возвращает объём за сессию, а не с
 * загрузки устройства.
 *
 * Часть устройств возвращает `-1` (статистика недоступна) — в этом случае
 * [sample] возвращает `null`, и UI честно показывает нули вместо выдуманных
 * чисел.
 */
internal class ShoesTrafficStats {

    private val uid = Process.myUid()
    private var baseTxBytes = -1L
    private var baseRxBytes = -1L
    private var lastRawTx = 0L
    private var lastRawRx = 0L
    private var lastAtElapsedMs = 0L

    /**
     * Очередной отсчёт: объём за сессию и скорость между отсчётами.
     *
     * Первый вызов только фиксирует базовую линию и возвращает нули.
     * Возвращает `null`, если системная статистика недоступна.
     */
    fun sample(nowElapsedMs: Long = SystemClock.elapsedRealtime()): ShoesTrafficSample? {
        val tx = TrafficStats.getUidTxBytes(uid)
        val rx = TrafficStats.getUidRxBytes(uid)
        if (tx < 0 || rx < 0) return null
        if (baseTxBytes < 0 || baseRxBytes < 0) {
            baseTxBytes = tx
            baseRxBytes = rx
            lastAtElapsedMs = nowElapsedMs
            return ShoesTrafficSample(0L, 0L, 0L, 0L)
        }
        val rawTx = (tx - baseTxBytes).coerceAtLeast(0L)
        val rawRx = (rx - baseRxBytes).coerceAtLeast(0L)
        val elapsedMs = (nowElapsedMs - lastAtElapsedMs).coerceAtLeast(1L)
        val uploadSpeed = ((rawTx - lastRawTx).coerceAtLeast(0L) * 1000L / elapsedMs)
        val downloadSpeed = ((rawRx - lastRawRx).coerceAtLeast(0L) * 1000L / elapsedMs)
        lastRawTx = rawTx
        lastRawRx = rawRx
        lastAtElapsedMs = nowElapsedMs
        return ShoesTrafficSample(rawTx, rawRx, uploadSpeed, downloadSpeed)
    }
}

/** Отсчёт трафика shoes: объём за сессию и скорости (байты/сек). */
internal data class ShoesTrafficSample(
    val uploadBytes: Long,
    val downloadBytes: Long,
    val uploadSpeed: Long,
    val downloadSpeed: Long,
)
