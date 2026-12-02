import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';

/// Reports the title bounds to Android; native raw touch coordinates move the
/// window without rebasing Flutter gestures or interfering with body scrolling.
class OverlayDragHandle extends StatefulWidget {
  const OverlayDragHandle(
      {super.key,
      required this.child,
      this.enabled = true,
      this.priority = 10});
  final Widget child;
  final bool enabled;
  final int priority;

  @override
  State<OverlayDragHandle> createState() => _OverlayDragHandleState();
}

class _OverlayDragHandleState extends State<OverlayDragHandle> {
  static int _nextId = 0;
  late final int _id = ++_nextId;
  bool _scheduled = false;

  void _scheduleReport() {
    if (_scheduled || !mounted) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      unawaited(_report());
    });
  }

  Future<void> _report() async {
    if (!mounted || !widget.enabled) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    try {
      await FlutterOverlayWindow.setDragHandle(
          _id, widget.priority, [rect.left, rect.top, rect.right, rect.bottom]);
    } catch (_) {
      // The native service may have closed before the last frame completed.
    }
  }

  @override
  void dispose() {
    if (widget.enabled) {
      unawaited(FlutterOverlayWindow.setDragHandle(_id, widget.priority, null)
          .catchError((Object _) {}));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    _scheduleReport();
    return _DragBoundsReporter(
      onPaint: _scheduleReport,
      child: Tooltip(message: 'Drag to move', child: widget.child),
    );
  }
}

class _DragBoundsReporter extends SingleChildRenderObjectWidget {
  const _DragBoundsReporter({required this.onPaint, required super.child});
  final VoidCallback onPaint;
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _DragBoundsRenderBox(onPaint);
  @override
  void updateRenderObject(
      BuildContext context, _DragBoundsRenderBox renderObject) {
    renderObject.onPaint = onPaint;
  }
}

class _DragBoundsRenderBox extends RenderProxyBox {
  _DragBoundsRenderBox(this.onPaint);
  VoidCallback onPaint;
  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    onPaint();
  }
}
