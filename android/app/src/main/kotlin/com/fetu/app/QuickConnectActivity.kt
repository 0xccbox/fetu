package com.fetu.app

import io.flutter.embedding.android.FlutterActivityLaunchConfigs.BackgroundMode
import io.flutter.embedding.android.RenderMode

/**
 * Невидимый Flutter-хост для быстрых действий (виджет, плитка, ярлыки).
 *
 * Нужен, когда движок ещё не поднят: Dart собирает конфиг и поднимает VPN,
 * а окно приложения не мелькает на экране. После успеха активность сразу
 * закрывается; при ошибке открывается обычный [MainActivity].
 */
class QuickConnectActivity : MainActivity() {

    override val silentQuickHost: Boolean get() = true

    /** Прозрачный режим на `FlutterFragmentActivity` автоматически включает `TextureView`. */
    override fun getBackgroundMode(): BackgroundMode = BackgroundMode.transparent

    /** TextureView, чтобы `window.alpha = 0` скрывал и Flutter-поверхность. */
    override fun getRenderMode(): RenderMode = RenderMode.texture
}
