package com.example.smart_chat_ai

/** Main-thread request ownership. Late callbacks must never release a newer request. */
internal class ImageRequestRegistry<T> {
    data class Request<T>(val id: Long, val owner: Any, val value: T, var selecting: Boolean = true)
    private var nextId = 0L
    @Volatile var current: Request<T>? = null
        private set

    fun begin(owner: Any, value: T): Long {
        check(current == null)
        val request = Request(++nextId, owner, value)
        current = request
        return request.id
    }

    fun markProcessing(id: Long) {
        current?.takeIf { it.id == id }?.selecting = false
    }

    fun take(id: Long): Request<T>? {
        val request = current?.takeIf { it.id == id } ?: return null
        current = null
        return request
    }
}
