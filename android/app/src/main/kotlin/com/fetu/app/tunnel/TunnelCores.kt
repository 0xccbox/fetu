package com.fetu.app.tunnel

import com.fetu.app.tunnel.singbox.SingBoxCore
import com.shoesproxy.ShoesNative

/**
 * Единственная точка, которая знает, какие ядра есть в этой сборке.
 *
 * Вызывающий код не обращается к библиотекам ядер напрямую: подключение,
 * перезагрузка и проверка доступности идут через [isAvailable]. Убрать ядро из
 * сборки — значит убрать его ветку отсюда и его класс движка.
 */
internal object TunnelCores {
    /** Доступно ли ядро [core] на этом устройстве (`null` — ядро по умолчанию). */
    fun isAvailable(core: String?): Boolean = when (core ?: TunnelEngine.CORE_SING_BOX) {
        TunnelEngine.CORE_SING_BOX -> SingBoxCore.isLoaded()
        TunnelEngine.CORE_SHOES -> ShoesNative.load()
        else -> false
    }

    /** Есть ли в сборке хотя бы одно рабочее ядро. */
    fun anyAvailable(): Boolean = SingBoxCore.isLoaded() || ShoesNative.load()
}
