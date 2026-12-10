package com.fetu.app.tunnel.singbox

import java.io.File
import java.io.IOException
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class LibboxSingBoxEngineTest {
    @get:Rule val folder = TemporaryFolder()

    @Test
    fun snapshotPathCannotBeWrittenAndLegacyReportCopiesAreRemoved() {
        val base = folder.newFolder("sing-box")
        val work = File(base, "working")
        val snapshot = File(base, "configuration.json").apply { writeText("{}") }
        val copies = listOf("crash_reports/time", "oom_draft", "oom_reports/time", "power_draft", "power_reports/time")
            .map { path -> File(work, "$path/configuration.json").apply { parentFile!!.mkdirs(); writeText("{}") } }
        val report = File(work, "crash_reports/time/metadata.json").apply { writeText("{}") }
        val socketPath = File(base, "command.sock").apply { createNewFile() }

        repeat(2) { LibboxConfigSnapshot.reservePath(base, work) }
        assertTrue(snapshot.isDirectory)
        assertThrows(IOException::class.java) { snapshot.writeText("{}") }
        copies.forEach { assertFalse(it.exists()) }
        assertTrue(report.isFile)
        assertTrue(socketPath.isFile)
    }

    @Test
    fun snapshotPreparationFailsIfBasePathCannotBeCreated() {
        assertThrows(IOException::class.java) {
            LibboxConfigSnapshot.reservePath(folder.newFile(), File(folder.root, "working"))
        }
    }

    @Test
    fun statusInterval_isOneSecondInNanoseconds() {
        assertEquals(1_000_000_000L, LibboxSingBoxEngine.STATUS_INTERVAL_NS)
    }
}
