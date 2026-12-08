package com.fetu.app.tunnel

import org.junit.Assert.assertEquals
import org.junit.Test

class ShoesTunnelEngineTest {
    @Test
    fun `device descriptor is replaced only in the generated TUN field`() {
        val yaml = """
            - device_fd: __FETU_DEVICE_FD__
              mtu: 1500
            - client_group: tunnel
              client_chains:
                - chain:
                    - address: "203.0.113.10:443"
                      protocol:
                        password: __FETU_DEVICE_FD__
        """.trimIndent()
        val profile = ShoesTunnelEngine.Profile(yaml, mtu = 1500)

        assertEquals(yaml.replaceFirst("device_fd: __FETU_DEVICE_FD__", "device_fd: 217"), profile.withDeviceFd(217))
        assertEquals(yaml.replaceFirst("device_fd: __FETU_DEVICE_FD__", "device_fd: 310"), profile.withDeviceFd(310))
    }
}
