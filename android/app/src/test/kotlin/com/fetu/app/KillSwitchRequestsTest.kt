package com.fetu.app

import com.fetu.app.KillSwitchRequests.Operation.DISABLE
import com.fetu.app.KillSwitchRequests.Operation.ENABLE
import com.fetu.app.KillSwitchRequests.Operation.HOLD
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class KillSwitchRequestsTest {
    private var time = 0L
    private val replies = ArrayDeque<() -> Unit>()
    private val requests = KillSwitchRequests({ time }) { replies.addLast(it) }

    @Test
    fun matchingHoldDeliversOnlyTheWorkerResultOnce() {
        val firstReply = mutableListOf<Boolean>()
        val secondReply = mutableListOf<Boolean>()
        val first = requests.register(HOLD, firstReply::add)
        val second = requests.register(HOLD, secondReply::add)

        assertTrue(requests.accept(first, HOLD))
        assertFalse(requests.accept(first, HOLD))
        assertTrue(requests.begin(first))
        assertTrue(requests.beginForTest(second, HOLD))
        assertTrue(firstReply.isEmpty())
        assertTrue(secondReply.isEmpty())

        requests.finish(second, false)
        requests.finish(first, true)
        requests.finish(second, true)
        deliverPostedReplies()

        assertEquals(listOf(true), firstReply)
        assertEquals(listOf(false), secondReply)
        assertFalse(requests.isRunning(first))
        assertFalse(requests.isRunning(second))
    }

    @Test
    fun mismatchedOperationAndUnstartedCompletionCannotReply() {
        val results = mutableListOf<Boolean>()
        val id = requests.register(ENABLE, results::add)

        assertFalse(requests.accept(id, DISABLE))
        assertFalse(requests.accept(id, HOLD))
        assertFalse(requests.begin(id))
        requests.finish(id, true)
        assertTrue(requests.beginForTest(id, ENABLE))
        deliverPostedReplies()
        assertTrue(results.isEmpty())

        requests.finish(id, true)
        deliverPostedReplies()
        assertEquals(listOf(true), results)
    }

    @Test
    fun dispatchFailureRejectsAndReleasesUnstartedRequest() {
        val results = mutableListOf<Boolean>()
        val id = requests.register(HOLD, results::add)
        requests.cancel(id)

        assertFalse(requests.accept(id, HOLD))
        assertFalse(requests.begin(id))
        requests.finish(id, true)
        deliverPostedReplies()
        assertEquals(listOf(false), results)
    }

    @Test
    fun cancellationPreservesStartedAndCompletedWorkerReplies() {
        val running = mutableListOf<Boolean>()
        val completed = mutableListOf<Boolean>()
        val runningId = requests.register(ENABLE, running::add)
        val completedId = requests.register(HOLD, completed::add)
        assertTrue(requests.beginForTest(runningId, ENABLE))
        assertTrue(requests.beginForTest(completedId, HOLD))
        requests.finish(completedId, true)

        requests.cancel(runningId)
        requests.cancel(completedId)
        assertTrue(running.isEmpty())
        assertTrue(completed.isEmpty())
        requests.finish(runningId, true)
        deliverPostedReplies()

        assertEquals(listOf(true), running)
        assertEquals(listOf(true), completed)
        assertFalse(requests.isRunning(runningId))
        assertFalse(requests.isRunning(completedId))
    }

    @Test
    fun cancellationBeforeWorkerPreventsQueuedMutation() {
        val results = mutableListOf<Boolean>()
        val id = requests.register(DISABLE, results::add)
        assertTrue(requests.accept(id, DISABLE))

        requests.cancel(id)
        assertFalse(requests.begin(id))
        requests.finish(id, true)
        deliverPostedReplies()

        assertEquals(listOf(false), results)
    }

    @Test
    fun timeoutPreventsQueuedWork() {
        val results = mutableListOf<Boolean>()
        val delayed = requests.register(ENABLE, results::add)
        assertTrue(requests.accept(delayed, ENABLE))

        time = KillSwitchRequests.TIMEOUT_MS
        assertFalse(requests.begin(delayed))
        requests.expire(delayed)
        requests.finish(delayed, true)
        deliverPostedReplies()

        assertEquals(listOf(false), results)
        assertFalse(requests.isRunning(delayed))
    }

    @Test
    fun timeoutFreesRequestsWhoseIntentsWereNeverDelivered() {
        val results = mutableListOf<Boolean>()
        val id = requests.register(HOLD, results::add)

        time = KillSwitchRequests.TIMEOUT_MS
        requests.expire(id)

        assertFalse(requests.accept(id, HOLD))
        assertEquals(listOf(false), results)
    }

    @Test
    fun startedOperationsDeliverTheirActualOutcomesAfterTheQueueDeadline() {
        val setting = mutableListOf<Boolean>()
        val hold = mutableListOf<Boolean>()
        val settingId = requests.register(DISABLE, setting::add)
        val holdId = requests.register(HOLD, hold::add)
        assertTrue(requests.beginForTest(settingId, DISABLE))
        assertTrue(requests.beginForTest(holdId, HOLD))

        time = KillSwitchRequests.TIMEOUT_MS
        requests.expire(settingId)
        requests.expire(holdId)
        assertTrue(setting.isEmpty())
        assertTrue(hold.isEmpty())
        requests.finish(settingId, false)
        requests.finish(holdId, true)
        deliverPostedReplies()

        assertEquals(listOf(false), setting)
        assertEquals(listOf(true), hold)
    }

    private fun KillSwitchRequests.beginForTest(
        id: String,
        operation: KillSwitchRequests.Operation,
    ): Boolean = accept(id, operation) && begin(id)

    private fun deliverPostedReplies() {
        while (replies.isNotEmpty()) replies.removeFirst().invoke()
    }
}
