package com.fetu.app.notification

import java.text.NumberFormat
import java.util.Locale

/**
 * Форматирование скоростей для уведомления.
 *
 * Ядро отдаёт байты в секунду; в шторке показываем мегабиты в секунду
 * с локальным разделителем дробной части (`8,4` в RU, `8.4` в EN).
 */
internal object TunnelNotificationFormatter {

    private const val BITS_IN_MEGABIT = 1_000_000.0

    /** Скорость из байт/с в строку вида `8,4 Мбит/с`. */
    fun speed(bytesPerSecond: Long, unit: String, locale: Locale): String {
        if (bytesPerSecond <= 0L) return "0 $unit"
        val megabits = bytesPerSecond * 8.0 / BITS_IN_MEGABIT
        val format = NumberFormat.getNumberInstance(locale).apply {
            maximumFractionDigits = if (megabits < 10.0) 1 else 0
        }
        return "${format.format(megabits)} $unit"
    }
}
