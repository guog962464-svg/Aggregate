package io.github.guog962464.aggregate

internal sealed interface NodeProbeCancellationOwner {
    data class CliRun(val id: String) : NodeProbeCancellationOwner
    data class PackageOperation(val id: String) : NodeProbeCancellationOwner
}

/** Keeps a cancellation requested during asynchronous Service binding. */
internal class PendingNodeProbeCancellation {
    private var owner: NodeProbeCancellationOwner? = null
    private var queued = false
    private var sent = false

    fun begin(owner: NodeProbeCancellationOwner?) {
        clear()
        this.owner = owner
    }

    fun requestCancel(
        owner: NodeProbeCancellationOwner? = null,
        connected: Boolean,
        bindingPending: Boolean,
        recovering: Boolean,
        send: () -> Unit,
    ): Boolean {
        if (owner != this.owner || recovering) return false
        if (sent || queued) return true
        if (connected) {
            send()
            sent = true
            return true
        }
        if (!bindingPending) return false
        queued = true
        return true
    }

    fun afterRunDispatched(send: () -> Unit) {
        if (!queued) return
        queued = false
        send()
        sent = true
    }

    fun clear() {
        owner = null
        sent = false
        queued = false
    }
}
