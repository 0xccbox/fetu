package com.fetu.app.tunnel.singbox

import android.content.Context
import android.net.VpnService
import android.util.Log
import com.fetu.app.tunnel.SingBoxEngine
import io.nekohasekai.libbox.Libbox
import io.nekohasekai.libbox.SetupOptions
import java.io.File
import java.io.IOException

/**
 * Единственная точка, через которую приложение создаёт ядро sing-box.
 *
 * Здесь же — обязательная настройка libbox (рабочие каталоги ядра).
 */
internal object SingBoxEngineFactory {
    private const val TAG = "SingBoxEngineFactory"
    private var initialized = false

    /** Готовит рабочие каталоги до запуска libbox, включая очистку старых снимков. */
    @Synchronized
    fun ensureSetup(context: Context): Boolean {
        if (initialized) return true
        return try {
            val baseDir = File(context.filesDir, "sing-box")
            val workDir = File(baseDir, "working")
            val tempDir = File(context.cacheDir, "sing-box-tmp")
            LibboxConfigSnapshot.reservePath(baseDir, workDir)
            val options = SetupOptions().apply {
                basePath = baseDir.absolutePath
                workingPath = workDir.absolutePath
                tempPath = tempDir.absolutePath
                fixAndroidStack = true
            }
            Libbox.setup(options)
            initialized = true
            true
        } catch (e: Exception) {
            Log.e(TAG, "LIBBOX_SETUP_FAILED ${e.javaClass.simpleName}")
            false
        } catch (e: LinkageError) {
            Log.e(TAG, "LIBBOX_SETUP_FAILED ${e.javaClass.simpleName}")
            false
        }
    }

    fun create(
        vpnService: VpnService,
        callbacks: SingBoxEngine.Callbacks,
        onPhysicalNetworkEvent: (action: String, snapshot: Map<String, Any>?) -> Unit =
            { _, _ -> },
        onMonitorStateChanged: (active: Boolean) -> Unit = {},
    ): SingBoxEngine {
        check(ensureSetup(vpnService))
        return LibboxSingBoxEngine(vpnService, callbacks, onPhysicalNetworkEvent, onMonitorStateChanged)
    }
}

/** Shields the optional snapshot without changing the command socket or rule cache paths. */
internal object LibboxConfigSnapshot {
    private const val FILE_NAME = "configuration.json"
    private val draftDirs = listOf("oom_draft", "power_draft")
    private val reportDirs = listOf("crash_reports", "oom_reports", "power_reports")

    fun reservePath(baseDir: File, workDir: File) {
        // sing-box-lx v1.14.9 log.go: saveConfigSnapshot ignores os.WriteFile errors.
        // Its only reader is copyConfigSnapshot (report.go); the daemon uses the in-memory input.
        // A directory prevents even a transient plaintext write before startOrReloadService returns.
        val snapshot = File(baseDir, FILE_NAME)
        if (!snapshot.isDirectory) {
            removeSnapshot(snapshot)
            if (!snapshot.mkdirs()) throw IOException()
        }
        // Run before Libbox.setup, which archives old crash reports and may copy a legacy snapshot.
        for (draft in draftDirs) {
            removeSnapshot(File(File(workDir, draft), FILE_NAME))
        }
        for (group in reportDirs) {
            val directory = File(workDir, group)
            if (!directory.exists()) continue
            val reports = directory.listFiles() ?: throw IOException()
            for (report in reports) {
                if (report.isDirectory) removeSnapshot(File(report, FILE_NAME))
            }
        }
    }

    private fun removeSnapshot(file: File) {
        if (file.exists() && !file.delete()) throw IOException()
    }
}
