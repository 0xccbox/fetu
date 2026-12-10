package com.fetu.app

import java.util.UUID

/** Tracks one reply per in-process Kill Switch request shared by the activity and service. */
internal class KillSwitchRequests(
    private val now: () -> Long,
    private val postReply: (() -> Unit) -> Unit,
) {
    enum class Operation { HOLD, ENABLE, DISABLE }

    private enum class State { WAITING, ACCEPTED, RUNNING, COMPLETED }

    private class Request(
        val operation: Operation,
        val deadline: Long,
        val reply: (Boolean) -> Unit,
        var state: State = State.WAITING,
    )

    private val requests = mutableMapOf<String, Request>()

    @Synchronized
    fun register(operation: Operation, reply: (Boolean) -> Unit): String {
        val id = UUID.randomUUID().toString()
        requests[id] = Request(operation, now() + TIMEOUT_MS, reply)
        return id
    }

    /** Claims the intent once without taking ownership of the caller's reply. */
    @Synchronized
    fun accept(id: String, operation: Operation): Boolean {
        val request = requests[id] ?: return false
        if (request.operation != operation || request.state != State.WAITING ||
            now() >= request.deadline
        ) return false
        request.state = State.ACCEPTED
        return true
    }

    /** Queued I/O must still be requested when the worker is ready to start it. */
    @Synchronized
    fun begin(id: String): Boolean {
        val request = requests[id] ?: return false
        if (request.state != State.ACCEPTED || now() >= request.deadline) return false
        request.state = State.RUNNING
        return true
    }

    @Synchronized
    fun isRunning(id: String): Boolean {
        val request = requests[id] ?: return false
        return request.state == State.RUNNING
    }

    /** Posts only the first outcome of a request whose work actually started. */
    fun finish(id: String, success: Boolean) {
        synchronized(this) {
            val request = requests[id] ?: return
            if (request.state != State.RUNNING) return
            request.state = State.COMPLETED
        }
        postReply { reply(id, success) { it.state == State.COMPLETED } }
    }

    fun expire(id: String) = reply(id, false, ::hasExpired)

    /** A started operation keeps its reply even if the activity is destroyed. */
    fun cancel(id: String) = reply(id, false, ::isQueued)

    private fun isQueued(request: Request): Boolean =
        request.state == State.WAITING || request.state == State.ACCEPTED

    private fun reply(id: String, success: Boolean, shouldReply: (Request) -> Boolean) {
        val response = synchronized(this) {
            val request = requests[id] ?: return
            if (!shouldReply(request)) return
            requests.remove(id)
            request.reply
        }
        response(success)
    }

    private fun hasExpired(request: Request): Boolean {
        // A command already applying protection or writing to disk must report its outcome.
        // Otherwise a retry can race it or tear down a blackhole it has just installed.
        return now() >= request.deadline && isQueued(request)
    }

    companion object {
        const val TIMEOUT_MS = 10_000L
    }
}
