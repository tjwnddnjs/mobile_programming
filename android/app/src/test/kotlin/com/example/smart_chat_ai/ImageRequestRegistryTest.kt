package com.example.smart_chat_ai

import org.junit.Assert.*
import org.junit.Test

class ImageRequestRegistryTest {
    @Test fun cancelledPickerCannotCompleteOrClearNextUpload() {
        val state = ImageRequestRegistry<String>()
        val overlay = Any()
        val first = state.begin(overlay, "old overlay callback")
        assertEquals("old overlay callback", state.take(first)?.value)
        val second = state.begin(Any(), "new app callback")
        assertNull(state.take(first))
        state.markProcessing(first)
        assertEquals(second, state.current?.id)
        assertTrue(state.current!!.selecting)
        assertEquals("new app callback", state.take(second)?.value)
        assertNull(state.current)
    }

    @Test fun completingRequestOnlyDeliversItsResultOnce() {
        val state = ImageRequestRegistry<String>()
        val id = state.begin(Any(), "image")
        assertNotNull(state.take(id))
        assertNull(state.take(id))
    }

    @Test fun acceptedImagesAreNotTreatedAsAnAbandonedChooser() {
        val state = ImageRequestRegistry<String>()
        val owner = Any()
        val id = state.begin(owner, "image")
        assertTrue(state.current!!.selecting)
        state.markProcessing(id)
        assertFalse(state.current!!.selecting)
        assertSame(owner, state.current!!.owner)
    }
}
