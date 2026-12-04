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
}
