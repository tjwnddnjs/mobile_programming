package com.example.smart_chat_ai

import flutter.overlay.window.flutter_overlay_window.OverlayDragRegions
import org.junit.Assert.*
import org.junit.Test

class OverlayDragRegionsTest {
    @Test fun onlyHeadingDragsWhileBodyScrolls() {
        val regions = OverlayDragRegions()
        regions.set(1, 10, 20f, 30f, 200f, 90f)
        assertTrue(regions.canStart(100f, 60f, false))
        assertFalse(regions.canStart(100f, 200f, false))
        assertFalse(regions.canStart(100f, 200f, true))
    }
    @Test fun frontDialogWinsOverProgressPanelAndLateDisposalIsIsolated() {
        val regions = OverlayDragRegions()
        regions.set(1, 0, 20f, 200f, 200f, 260f)
        regions.set(2, 10, 20f, 30f, 200f, 90f)
        assertFalse(regions.canStart(100f, 220f, false))
        assertTrue(regions.canStart(100f, 60f, false))
        regions.remove(1)
        assertTrue(regions.canStart(100f, 60f, false))
    }
    @Test fun menuUsesFullWindowDragAfterResizeClearsOldTitles() {
        val regions = OverlayDragRegions()
        regions.set(1, 10, 20f, 30f, 200f, 90f)
        regions.clear()
        assertTrue(regions.canStart(100f, 200f, true))
        assertFalse(regions.canStart(100f, 200f, false))
    }
}
