package io.github.guog962464.aggregate

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class PendingNodeProbeCancellationTest {
    @Test
    fun cancellationWhileBindingIsSentAfterTheRunRequest() {
        val gate = PendingNodeProbeCancellation()
        val sent = mutableListOf<String>()

        val accepted = gate.requestCancel(
            connected = false,
            bindingPending = true,
            recovering = false,
        ) {
            sent += "cancel"
        }
        sent += "run"
        gate.afterRunDispatched { sent += "queued-cancel" }

        assertTrue(accepted)
        assertEquals(listOf("run", "queued-cancel"), sent)
    }

    @Test
    fun cancellationWithoutAConnectedOrBindingServiceIsRejected() {
        val gate = PendingNodeProbeCancellation()
        val sent = mutableListOf<String>()

        val accepted = gate.requestCancel(
            connected = false,
            bindingPending = false,
            recovering = false,
        ) {
            sent += "cancel"
        }

        assertFalse(accepted)
        assertTrue(sent.isEmpty())
    }

    @Test
    fun cancellationIsNotQueuedDuringResultRecovery() {
        val gate = PendingNodeProbeCancellation()
        val sent = mutableListOf<String>()

        val accepted = gate.requestCancel(
            connected = false,
            bindingPending = true,
            recovering = true,
        ) {
            sent += "cancel"
        }
        gate.afterRunDispatched { sent += "queued-cancel" }

        assertFalse(accepted)
        assertTrue(sent.isEmpty())
    }

    @Test
    fun onlyCurrentOwnerCanCancelAndDuplicateRequestsAreNotSent() {
        val gate = PendingNodeProbeCancellation()
        var sends = 0
        fun cancel(owner: String?, connected: Boolean = true) =
            gate.requestCancel(owner?.let { NodeProbeCancellationOwner.CliRun(it) }, connected, bindingPending = true, recovering = false) { sends++ }

        gate.begin(NodeProbeCancellationOwner.CliRun("run-1"))
        assertFalse(cancel(null))
        assertFalse(cancel("run-2", connected = false))
        gate.afterRunDispatched { sends++ }
        assertEquals(0, sends)
        assertTrue(cancel("run-1", connected = false))
        gate.afterRunDispatched { sends++ }
        assertTrue(cancel("run-1"))
        assertEquals(1, sends)
        gate.begin(NodeProbeCancellationOwner.CliRun("run-2"))
        assertFalse(cancel("run-1"))
        assertTrue(cancel("run-2"))
        assertEquals(2, sends)
        gate.begin(null)
        assertFalse(cancel("run-2"))
        assertTrue(cancel(null))
        assertEquals(3, sends)
    }

    @Test
    fun staleOrUnscopedCancelCannotStopTheNextPackageOperation() {
        val gate = PendingNodeProbeCancellation()
        val old = NodeProbeCancellationOwner.PackageOperation("old")
        val current = NodeProbeCancellationOwner.PackageOperation("new")
        var sends = 0
        fun cancel(owner: NodeProbeCancellationOwner?, connected: Boolean = true) =
            gate.requestCancel(owner, connected, bindingPending = true, recovering = false) { sends++ }

        gate.begin(old)
        assertTrue(cancel(old, connected = false))
        gate.clear()
        gate.begin(current)
        assertFalse(cancel(old, connected = false))
        assertFalse(cancel(null))
        assertFalse(cancel(NodeProbeCancellationOwner.CliRun("new")))
        gate.afterRunDispatched { sends++ }
        assertEquals(0, sends)
        assertTrue(cancel(current, connected = false))
        gate.afterRunDispatched { sends++ }
        assertTrue(cancel(current))
        assertEquals(1, sends)
    }
}
