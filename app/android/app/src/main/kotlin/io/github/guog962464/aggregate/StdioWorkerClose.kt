package io.github.guog962464.aggregate

/** Coalesces close requests and their result on the channel's main thread. */
internal class StdioWorkerClose {
    private val replies = mutableListOf<(Boolean) -> Unit>()
    private var outcome: Boolean? = null
    var started = false
        private set

    fun request(reply: ((exitUnconfirmed: Boolean) -> Unit)?): Boolean {
        val completed = outcome
        if (completed != null) {
            reply?.invoke(completed)
            return false
        }
        if (reply != null) replies.add(reply)
        if (started) return false
        started = true
        return true
    }

    fun finish(exitUnconfirmed: Boolean, reclaim: () -> Unit) {
        if (outcome != null) return
        outcome = exitUnconfirmed
        reclaim()
        for (reply in replies) reply(exitUnconfirmed)
        replies.clear()
    }
}
