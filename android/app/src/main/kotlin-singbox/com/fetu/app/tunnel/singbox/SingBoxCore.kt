package com.fetu.app.tunnel.singbox

import io.nekohasekai.libbox.Libbox

/** Загружена ли библиотека sing-box на этом устройстве. */
internal object SingBoxCore {
    fun isLoaded(): Boolean = try {
        Libbox.touch()
        true
    } catch (_: Throwable) {
        false
    }
}
