package flutter.overlay.window.flutter_overlay_window;

import java.util.HashMap;
import java.util.Map;

/** Title bounds in physical pixels. The frontmost dialog owns the drag area. */
public final class OverlayDragRegions {
    private static final class Region {
        final int id, priority;
        final float left, top, right, bottom;
        Region(int id, int priority, float left, float top, float right, float bottom) {
            this.id = id; this.priority = priority;
            this.left = left; this.top = top; this.right = right; this.bottom = bottom;
        }
    }
    private final Map<Integer, Region> regions = new HashMap<>();
    public void set(int id, int priority, float left, float top, float right, float bottom) {
        regions.put(id, new Region(id, priority, left, top, right, bottom));
    }
    public void remove(int id) { regions.remove(id); }
    public void clear() { regions.clear(); }
    public boolean isEmpty() { return regions.isEmpty(); }
    public boolean canStart(float x, float y, boolean fallback) {
        Region top = null;
        for (Region region : regions.values()) {
            if (top == null || region.priority > top.priority ||
                    (region.priority == top.priority && region.id > top.id)) top = region;
        }
        if (top == null) return fallback;
        return x >= top.left && x < top.right && y >= top.top && y < top.bottom;
    }
}
