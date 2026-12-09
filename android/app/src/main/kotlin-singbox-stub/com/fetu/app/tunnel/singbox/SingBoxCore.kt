package com.fetu.app.tunnel.singbox

/**
 * Заглушка сборки без библиотеки sing-box (`FETU_ANDROID_LIBBOX=none`).
 *
 * Ядра в APK нет: подключиться к нему нельзя, а `TunnelCores` сообщает о его
 * недоступности. Реальная реализация — в `src/main/kotlin-singbox`.
 */
internal object SingBoxCore {
    fun isLoaded(): Boolean = false
}
