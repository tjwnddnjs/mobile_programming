Based on flutter_overlay_window 0.5.0 (MIT; see LICENSE).

This local patch adds setDragHandle and native title hit testing. Functional
panels use Android raw touch coordinates to drag only their title; text fields,
buttons and scroll views retain ordinary gestures. Title handles are scoped by
ID and priority so disposing an older dialog cannot unregister the new one.
Menus retain the original full-window dragging behavior.
