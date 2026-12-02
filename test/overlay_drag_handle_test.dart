import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_chat_ai/widgets/overlay_drag_handle.dart';

void main() {
  testWidgets('title publishes bounds and removes only its own native handle',
      (tester) async {
    const channel = MethodChannel('x-slayer/overlay');
    final messenger = tester.binding.defaultBinaryMessenger;
    final handles = <int, List<dynamic>>{};
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'setDragHandle');
      final args = call.arguments as Map;
      if (args['rect'] == null) {
        handles.remove(args['id']);
      } else {
        handles[args['id'] as int] = args['rect'] as List;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final scroll = ScrollController();
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Column(children: [
      const SizedBox(
          height: 70,
          width: double.infinity,
          child: OverlayDragHandle(child: Center(child: Text('Move panel')))),
      TextButton(onPressed: () => taps++, child: const Text('Action')),
      Expanded(
          child: ListView.builder(
              controller: scroll,
              itemCount: 50,
              itemBuilder: (_, index) => ListTile(title: Text('Row $index')))),
    ]))));
    await tester.pumpAndSettle();
    expect(handles.length, 1);
    expect(handles.values.single[1], 0.0);
    expect(handles.values.single[3], 70.0);
    await tester.tap(find.text('Action'));
    expect(taps, 1);
    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));
    expect(handles.values.single[3], 70.0);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(handles, isEmpty);
    scroll.dispose();
  });

  testWidgets('normal app headings do not register a native drag region',
      (tester) async {
    const channel = MethodChannel('x-slayer/overlay');
    var nativeCalls = 0;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async {
      nativeCalls++;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: OverlayDragHandle(
                enabled: false, child: Text('App heading')))));
    await tester.drag(find.text('App heading'), const Offset(80, 30));
    await tester.pumpAndSettle();
    expect(nativeCalls, 0);
  });
}
