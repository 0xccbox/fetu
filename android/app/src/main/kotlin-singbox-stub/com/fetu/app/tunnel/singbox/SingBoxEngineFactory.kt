package com.fetu.app.tunnel.singbox

import android.content.Context
import android.net.VpnService
import com.fetu.app.tunnel.SingBoxEngine

/**
 * Заглушка сборки без библиотеки sing-box (`FETU_ANDROID_LIBBOX=none`).
 *
 * Подключение отклоняется раньше — по `TunnelCores.isAvailable`, поэтому сюда
 * управление не доходит; исключение оставлено как последняя линия защиты.
 */
internal object SingBoxEngineFactory {

    fun ensureSetup(context: Context) = Unit

    fun create(vpnService: VpnService, callbacks: SingBoxEngine.Callbacks): SingBoxEngine =
        throw IllegalStateException("sing-box core is not built into this APK")
}
