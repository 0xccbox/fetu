package com.fetu.app.notification

import java.util.Locale
import org.junit.Assert.assertEquals
import org.junit.Test

class TunnelNotificationFormatterTest {

    private val ru = Locale.forLanguageTag("ru")
    private val en = Locale.forLanguageTag("en")

    @Test
    fun speedNumber_zeroAndNegative() {
        assertEquals("0", TunnelNotificationFormatter.speedNumber(0, en))
        assertEquals("0", TunnelNotificationFormatter.speedNumber(-5, en))
    }

    @Test
    fun speedNumber_oneDecimalBelowTen_localized() {
        // 1_050_000 байт/с = 8,4 Мбит/с
        assertEquals("8.4", TunnelNotificationFormatter.speedNumber(1_050_000, en))
        assertEquals("8,4", TunnelNotificationFormatter.speedNumber(1_050_000, ru))
    }

    @Test
    fun speedNumber_noDecimalFromTen() {
        // 2_500_000 байт/с = 20 Мбит/с
        assertEquals("20", TunnelNotificationFormatter.speedNumber(2_500_000, en))
    }

    @Test
    fun speed_appendsUnit() {
        assertEquals("8.4 Mbps", TunnelNotificationFormatter.speed(1_050_000, "Mbps", en))
    }

    @Test
    fun bytes_picksUnit() {
        val units = "B,KB,MB,GB"
        assertEquals("512 B", TunnelNotificationFormatter.bytes(512, units, en))
        assertEquals("1 KB", TunnelNotificationFormatter.bytes(1024, units, en))
        assertEquals("1 MB", TunnelNotificationFormatter.bytes(1024L * 1024, units, en))
        assertEquals("124 MB", TunnelNotificationFormatter.bytes(124L * 1024 * 1024, units, en))
    }

    @Test
    fun bytes_gigabytesKeepOneDecimalUnderTen() {
        assertEquals(
            "1.5 GB",
            TunnelNotificationFormatter.bytes(1536L * 1024 * 1024, "B,KB,MB,GB", en),
        )
    }

    @Test
    fun bytes_doesNotOverflowUnitList() {
        // Больше последней единицы — остаёмся на ГБ, а не падаем.
        assertEquals(
            "2,048 GB",
            TunnelNotificationFormatter.bytes(2048L * 1024 * 1024 * 1024, "B,KB,MB,GB", en),
        )
    }

    @Test
    fun bytes_fallsBackWhenUnitsBlank() {
        assertEquals("1 KB", TunnelNotificationFormatter.bytes(1024, "", en))
    }

    @Test
    fun countryCode_normalizes() {
        assertEquals("DE", TunnelNotificationFormatter.countryCode(" de "))
        assertEquals("", TunnelNotificationFormatter.countryCode("??"))
        assertEquals("", TunnelNotificationFormatter.countryCode("DEU"))
        assertEquals("", TunnelNotificationFormatter.countryCode(""))
    }

    @Test
    fun countryName_localized() {
        assertEquals("Germany", TunnelNotificationFormatter.countryName("DE", en))
        assertEquals("Германия", TunnelNotificationFormatter.countryName("DE", ru))
        assertEquals("", TunnelNotificationFormatter.countryName("??", en))
    }

    @Test
    fun serverDetails_joinsCountryModeAndProtocol() {
        assertEquals(
            "Германия  ·  Авто · Hysteria 2",
            TunnelNotificationFormatter.serverDetails("Frankfurt", "Германия", "Авто", "Hysteria 2"),
        )
    }

    @Test
    fun serverDetails_skipsCountryAlreadyInName() {
        assertEquals(
            "Авто · AnyTLS",
            TunnelNotificationFormatter.serverDetails("Узел А", "Узел А", "Авто", "AnyTLS"),
        )
    }

    @Test
    fun serverDetails_pinnedChannelHasNoAutoLabel() {
        assertEquals(
            "Hysteria 2",
            TunnelNotificationFormatter.serverDetails("Frankfurt", "", "", "Hysteria 2"),
        )
    }
}