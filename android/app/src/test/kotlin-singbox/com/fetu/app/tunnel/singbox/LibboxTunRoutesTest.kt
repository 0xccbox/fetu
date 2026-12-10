package com.fetu.app.tunnel.singbox

import org.junit.Assert.assertEquals
import org.junit.Test

class LibboxTunRoutesTest {
    @Test(expected = IllegalArgumentException::class)
    fun partialRouteInstallationFailsTheBuilder() {
        val routes = listOf(TunPrefix("0.0.0.0", 1), TunPrefix("128.0.0.0", 1))

        LibboxTunConfigurator.addFamilyRoutes(routes, emptyList(), "0.0.0.0") { route ->
            require(route.address != "128.0.0.0")
        }
    }

    @Test
    fun defaultRouteIsRequiredWhenNeitherRouteListIsProvided() {
        val applied = mutableListOf<TunPrefix>()

        LibboxTunConfigurator.addFamilyRoutes(emptyList(), emptyList(), "::") { applied.add(it) }

        assertEquals(listOf(TunPrefix("::", 0)), applied)
    }
}
