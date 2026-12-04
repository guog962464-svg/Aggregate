package io.github.guog962464.aggregate

/** Keeps a cancellation requested during asynchronous Service binding. */
internal class PendingNodeProbeCancellation {
    private var queued = false

    fun requestCancel(
        connected: Boolean,
        bindingPending: Boolean,
        recovering: Boolean,
        send: () -> Unit,
    ): Boolean {
        if (connected) {
            send()
            return true
        }
        if (!bindingPending || recovering) return false
        queued = true
        return true
    }

    fun afterRunDispatched(send: () -> Unit) {
        if (!queued) return
        queued = false
        send()
    }

    fun clear() {
        queued = false
    }
}
