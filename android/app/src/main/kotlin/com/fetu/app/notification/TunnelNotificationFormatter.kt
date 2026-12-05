package com.fetu.app.notification

import java.text.NumberFormat
import java.util.Locale

/**
 * Форматирование данных для уведомления.
 *
 * Ядро отдаёт байты; в шторке показываем мегабиты в секунду и объём в
 * удобных единицах с локальным разделителем дробной части
 * (`8,4` в RU, `8.4` в EN).
 */
internal object TunnelNotificationFormatter {

    private const val BITS_IN_MEGABIT = 1_000_000.0
    private const val BYTES_IN_STEP = 1024.0
    private const val COUNTRY_CODE_LENGTH = 2
    private const val SEPARATOR = "  ·  "

    /** Число скорости без единицы: `8,4` (мегабиты в секунду). */
    fun speedNumber(bytesPerSecond: Long, locale: Locale): String {
        if (bytesPerSecond <= 0L) return "0"
        val megabits = bytesPerSecond * 8.0 / BITS_IN_MEGABIT
        val format = NumberFormat.getNumberInstance(locale).apply {
            maximumFractionDigits = if (megabits < 10.0) 1 else 0
        }
        return format.format(megabits)
    }

    /** Скорость из байт/с в строку вида `8,4 Мбит/с`. */
    fun speed(bytesPerSecond: Long, unit: String, locale: Locale): String =
        "${speedNumber(bytesPerSecond, locale)} $unit"

    /**
     * Объём в байтах → `124 МБ`.
     *
     * [units] — четыре единицы через запятую (`Б,КБ,МБ,ГБ`).
     */
    fun bytes(value: Long, units: String, locale: Locale): String {
        val names = units.split(',').map { it.trim() }.filter { it.isNotEmpty() }
            .ifEmpty { TunnelNotificationSession.FALLBACK_BYTE_UNITS.split(',') }
        var amount = value.coerceAtLeast(0L).toDouble()
        var index = 0
        while (amount >= BYTES_IN_STEP && index < names.lastIndex) {
            amount /= BYTES_IN_STEP
            index++
        }
        val format = NumberFormat.getNumberInstance(locale).apply {
            maximumFractionDigits = if (index >= 2 && amount < 10.0) 1 else 0
        }
        return "${format.format(amount)} ${names[index]}"
    }

    /** Нормализованный ISO-код страны (`DE`) или пустая строка. */
    fun countryCode(raw: String): String {
        val code = raw.trim().uppercase(Locale.ROOT)
        val valid = code.length == COUNTRY_CODE_LENGTH && code.all { it in 'A'..'Z' }
        return if (valid) code else ""
    }

    /** Название страны на языке интерфейса; пусто, если код неизвестен. */
    fun countryName(raw: String, locale: Locale): String {
        val code = countryCode(raw)
        if (code.isEmpty()) return ""
        val name = Locale("", code).getDisplayCountry(locale)
        return if (name.equals(code, ignoreCase = true)) "" else name
    }

    /**
     * Вторая строка под именем сервера: `Германия · Авто · Hysteria 2`.
     *
     * Страна не повторяется, если провайдер уже вписал её в имя узла.
     */
    fun serverDetails(
        nodeName: String,
        country: String,
        autoLabel: String,
        protocol: String,
    ): String {
        val parts = ArrayList<String>(3)
        if (country.isNotBlank() && !nodeName.contains(country, ignoreCase = true)) {
            parts.add(country)
        }
        val channel = listOf(autoLabel, protocol).filter { it.isNotBlank() }
        if (channel.isNotEmpty()) parts.add(channel.joinToString(" · "))
        return parts.joinToString(SEPARATOR)
    }
}
