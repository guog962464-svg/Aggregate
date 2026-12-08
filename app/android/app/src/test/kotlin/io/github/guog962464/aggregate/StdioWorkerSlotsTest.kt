package io.github.guog962464.aggregate

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class StdioWorkerSlotsTest {
    @Test
    fun activeServicesAreDistinctAndStaleReleaseCannotFreeTheirReplacement() {
        val pool = StdioWorkerSlots(listOf("first", "second"))
        assertEquals("first", pool.acquire("a"))
        assertEquals("second", pool.acquire("b"))
        assertNull(pool.acquire("full"))
        pool.release("a")
        assertEquals("first", pool.acquire("c"))
        pool.release("a")
        assertNull(pool.acquire("still-full"))
        pool.release("b")
        assertEquals("second", pool.acquire("d"))
    }
}
