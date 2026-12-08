package io.github.guog962464.aggregate

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class StdioWorkerCloseTest {
    @Test
    fun concurrentRequestsWaitForTheSameTimeout() {
        val closing = StdioWorkerClose()
        val replies = mutableListOf<Boolean>()
        var reclaimed = 0

        assertTrue(closing.request { replies.add(it) })
        assertFalse(closing.request { replies.add(it) })
        assertTrue(replies.isEmpty())
        closing.finish(true) { reclaimed++ }
        closing.finish(false) { reclaimed++ }

        assertEquals(listOf(true, true), replies)
        assertEquals(1, reclaimed)
    }

    @Test
    fun callerJoinsCleanupStartedByServiceDisconnect() {
        val closing = StdioWorkerClose()
        val replies = mutableListOf<Boolean>()

        assertTrue(closing.request(null))
        assertFalse(closing.request { replies.add(it) })
        assertTrue(replies.isEmpty())
        closing.finish(false) {}
        assertEquals(listOf(false), replies)
    }
}
