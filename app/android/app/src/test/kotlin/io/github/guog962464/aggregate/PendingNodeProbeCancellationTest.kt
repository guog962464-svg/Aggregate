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
            gate.requestCancel(owner, connected, bindingPending = true, recovering = false) { sends++ }

        gate.begin("run-1")
        assertFalse(cancel(null))
        assertFalse(cancel("run-2", connected = false))
        gate.afterRunDispatched { sends++ }
        assertEquals(0, sends)
        assertTrue(cancel("run-1", connected = false))
        gate.afterRunDispatched { sends++ }
        assertTrue(cancel("run-1"))
        assertEquals(1, sends)
        gate.begin("run-2")
        assertFalse(cancel("run-1"))
        assertTrue(cancel("run-2"))
        assertEquals(2, sends)
        gate.begin(null)
        assertFalse(cancel("run-2"))
        assertTrue(cancel(null))
        assertEquals(3, sends)
    }
}
