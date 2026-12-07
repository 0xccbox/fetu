package com.fetu.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class SystemPromptQueueTest {

    private class FakeClock(var now: Long = 1_000L)

    private class FakeScheduler {
        private var nextId = 1
        val scheduled = linkedMapOf<Int, () -> Unit>()

        fun post(delayMs: Long, action: () -> Unit): Any {
            val id = nextId++
            scheduled[id] = action
            return id
        }

        fun cancel(token: Any) {
            scheduled.remove(token as Int)
        }

        fun runAll() {
            val copy = scheduled.entries.toList()
            scheduled.clear()
            for ((_, action) in copy) {
                action()
            }
        }
    }

    @Test
    fun batteryPromptWaitsUntilNotificationPromptClosesAndActivityResumes() {
        val clock = FakeClock()
        val scheduler = FakeScheduler()
        val queue = SystemPromptQueue(
            nowMs = { clock.now },
            postDelayed = scheduler::post,
            cancelDelayed = scheduler::cancel,
        )

        var batteryDialogCount = 0
        var deliveredResult: Boolean? = null

        // После согласия на VPN стартует ACTION_CONNECT и открывает запрос уведомлений.
        queue.onNotificationPromptStarted()
        queue.onResume()
        queue.onPause()

        // Туннель подключился, пока системный диалог уведомлений ещё на экране.
        queue.requestBatteryOptimization(
            launch = {
                batteryDialogCount++
                true
            },
            deliver = { deliveredResult = it },
        )

        // Запрос оптимизации батареи не должен перекрывать окно уведомлений.
        assertEquals(0, batteryDialogCount)
        assertNull(deliveredResult)
        assertTrue(scheduler.scheduled.isEmpty())

        // Пользователь ответил на запрос уведомлений, затем активность вернулась в фокус.
        queue.onNotificationPromptFinished()
        assertEquals(0, batteryDialogCount)
        queue.onResume()
        assertEquals(0, batteryDialogCount)
        assertEquals(1, scheduler.scheduled.size)

        // После короткой паузы на закрытие окна уведомлений открывается запрос батареи.
        scheduler.runAll()
        assertEquals(1, batteryDialogCount)
        assertEquals(true, deliveredResult)
    }

    @Test
    fun immediateLaunchWhenResumedAndNoOtherDialogOpen() {
        val clock = FakeClock()
        val scheduler = FakeScheduler()
        val queue = SystemPromptQueue(
            nowMs = { clock.now },
            postDelayed = scheduler::post,
            cancelDelayed = scheduler::cancel,
        )
        queue.onResume()

        var launched = 0
        var delivered: Boolean? = null
        queue.requestBatteryOptimization(
            launch = {
                launched++
                true
            },
            deliver = { delivered = it },
        )

        assertEquals(1, launched)
        assertEquals(true, delivered)
        assertTrue(scheduler.scheduled.isEmpty())
    }

    @Test
    fun deferredPromptCancelledIfPausedDuringSettleDelayAndRetriedOnNextResume() {
        val clock = FakeClock()
        val scheduler = FakeScheduler()
        val queue = SystemPromptQueue(
            nowMs = { clock.now },
            postDelayed = scheduler::post,
            cancelDelayed = scheduler::cancel,
        )

        var launched = 0
        var delivered: Boolean? = null
        queue.onNotificationPromptStarted()
        queue.requestBatteryOptimization(
            launch = {
                launched++
                true
            },
            deliver = { delivered = it },
        )

        queue.onNotificationPromptFinished()
        queue.onResume()
        assertEquals(1, scheduler.scheduled.size)

        // Пользователь свернул приложение до завершения паузы — отложенный запуск отменяется.
        queue.onPause()
        assertTrue(scheduler.scheduled.isEmpty())
        assertEquals(0, launched)

        // Когда пользователь вернулся, окно аккуратно показывается.
        queue.onResume()
        scheduler.runAll()
        assertEquals(1, launched)
        assertEquals(true, delivered)
    }

    @Test
    fun clearDeliversFalseToPendingRequest() {
        val clock = FakeClock()
        val scheduler = FakeScheduler()
        val queue = SystemPromptQueue(
            nowMs = { clock.now },
            postDelayed = scheduler::post,
            cancelDelayed = scheduler::cancel,
        )

        var delivered: Boolean? = null
        queue.onVpnPromptChanged(true)
        queue.requestBatteryOptimization(
            launch = { true },
            deliver = { delivered = it },
        )

        queue.clear()
        assertFalse(delivered ?: true)
    }
}
