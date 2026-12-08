package io.github.guog962464.aggregate

/** Reserves one declared service for each live or closing session. Main thread only. */
internal class StdioWorkerSlots<T : Any>(private val services: List<T>) {
    private val owners = MutableList<String?>(services.size) { null }

    fun acquire(session: String): T? {
        check(session !in owners)
        val index = owners.indexOf(null)
        if (index < 0) return null
        owners[index] = session
        return services[index]
    }

    fun release(session: String) {
        val index = owners.indexOf(session)
        if (index >= 0) owners[index] = null
    }
}
