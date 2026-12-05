package com.fetu.app.notification

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class TunnelNotificationSessionTest {

    @Test
    fun statusLabel_returnsConnectedOrConnecting() {
        val session = TunnelNotificationSession(
            nodeName = "Германия",
            protocolLabel = "Hysteria 2",
            statusConnected = "VPN активен",
            statusConnecting = "Подключение…",
            stopLabel = "Стоп",
            speedUnit = "Мбит/с",
            languageTag = "ru",
            protocolOptions = listOf(
                TunnelProtocolOption(id = "auto", label = "Авто", active = true),
                TunnelProtocolOption(id = "hysteria2", label = "HY2", active = false),
            ),
        )

        assertEquals("VPN активен", session.statusLabel(TunnelDisplayStatus.CONNECTED))
        assertEquals("Подключение…", session.statusLabel(TunnelDisplayStatus.CONNECTING))
        assertEquals(2, session.protocolOptions.size)
        assertTrue(session.protocolOptions.first().active)
    }

    @Test
    fun defaultSession_hasEmptyProtocolOptions() {
        assertTrue(TunnelNotificationSession.default.protocolOptions.isEmpty())
    }
}
