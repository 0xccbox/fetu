package com.fetu.app.tunnel.singbox

import android.content.Context
import android.net.VpnService
import android.util.Log
import com.fetu.app.tunnel.SingBoxEngine
import io.nekohasekai.libbox.Libbox
import io.nekohasekai.libbox.SetupOptions
import java.io.File
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Единственная точка, через которую приложение создаёт ядро sing-box.
 *
 * Здесь же — обязательная настройка libbox (рабочие каталоги ядра). Убрать
 * sing-box из сборки — значит заменить этот файл заглушкой.
 */
internal object SingBoxEngineFactory {
    private const val TAG = "SingBoxEngineFactory"
    private val initialized = AtomicBoolean(false)

    /** Готовит рабочие каталоги ядра; повторный вызов безопасен. */
    fun ensureSetup(context: Context) {
        if (!initialized.compareAndSet(false, true)) return
        try {
            val baseDir = File(context.filesDir, "sing-box").apply { mkdirs() }
            val workDir = File(baseDir, "working").apply { mkdirs() }
            val tempDir = File(context.cacheDir, "sing-box-tmp").apply { mkdirs() }
            val options = SetupOptions().apply {
                basePath = baseDir.absolutePath
                workingPath = workDir.absolutePath
                tempPath = tempDir.absolutePath
                fixAndroidStack = true
            }
            Libbox.setup(options)
        } catch (e: Throwable) {
            initialized.set(false)
            Log.e(TAG, "Libbox setup failed: ${e.javaClass.simpleName}")
        }
    }

    fun create(vpnService: VpnService, callbacks: SingBoxEngine.Callbacks): SingBoxEngine =
        LibboxSingBoxEngine(vpnService, callbacks)
}
