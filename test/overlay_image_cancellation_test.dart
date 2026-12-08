import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_chat_ai/widgets/system_overlay_entrypoint.dart';

void main() {
  testWidgets(
      'cancelled gallery request restores the bubble and allows reopening',
      (tester) async {
    const overlay = MethodChannel('x-slayer/overlay');
    const images = MethodChannel('com.smartchat.ai/screen_capture');
    const access = MethodChannel('com.smartchat.ai/feature_access');
    final messenger = tester.binding.defaultBinaryMessenger;
    final windowSize = ValueNotifier(const Size(76, 76));
    final pendingImage = Completer<List<String>?>();
    var pickerCalls = 0;
    var cancelCalls = 0;
    messenger.setMockMethodCallHandler(access, (call) async =>
        call.method == 'acquire' ? true : null);
    messenger.setMockMethodCallHandler(overlay, (call) async {
      if (call.method == 'resizeOverlay') {
        final args = call.arguments as Map;
        windowSize.value = Size(
          (args['width'] as int).toDouble(),
          (args['height'] as int).toDouble(),
        );
      }
      return true;
    });
    messenger.setMockMethodCallHandler(images, (call) async {
      if (call.method == 'pickImages') {
        pickerCalls++;
        return pendingImage.future;
      }
      if (call.method == 'cancelImageRequest') {
        cancelCalls++;
        pendingImage.complete(null);
        return null;
      }
      throw UnimplementedError(call.method);
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(overlay, null);
      messenger.setMockMethodCallHandler(images, null);
      messenger.setMockMethodCallHandler(access, null);
      windowSize.dispose();
    });
    await tester.pumpWidget(MaterialApp(
      home: Center(
        child: ValueListenableBuilder<Size>(
          valueListenable: windowSize,
          builder: (_, size, child) => SizedBox(
            width: size.width,
            height: size.height,
            child: child,
          ),
          child: const SystemOverlayFloatingUI(),
        ),
      ),
    ));
    await tester.tap(find.byIcon(Icons.chat_bubble_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reply Suggestions'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Preparing images'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.tap(find.text('Attach images (up to 3)'));
    // The external picker intentionally remains unresolved. Do not settle its
    // progress animation; this is exactly the abandoned-picker regression.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(pickerCalls, 1);
    expect(windowSize.value, const Size(76, 76));
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(cancelCalls, 1);
    expect(find.byIcon(Icons.chat_bubble_outline), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.tap(find.byIcon(Icons.chat_bubble_outline));
    await tester.pumpAndSettle();
    expect(find.text('Reply Suggestions'), findsOneWidget);
    expect(find.text('Referee'), findsOneWidget);
    await tester.tap(find.text('Reply Suggestions'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(windowSize.value, const Size(260, 270));
    expect(find.text('Reply Suggestions'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('restarting closes the previous image-selection dialog',
      (tester) async {
    const overlay = MethodChannel('x-slayer/overlay');
    const access = MethodChannel('com.smartchat.ai/feature_access');
    final messenger = tester.binding.defaultBinaryMessenger;
    final windowSize = ValueNotifier(const Size(76, 76));
    messenger.setMockMethodCallHandler(access, (call) async =>
        call.method == 'acquire' ? true : null);
    messenger.setMockMethodCallHandler(overlay, (call) async {
      if (call.method == 'resizeOverlay') {
        final args = call.arguments as Map;
        windowSize.value = Size(
          (args['width'] as int).toDouble(),
          (args['height'] as int).toDouble(),
        );
      }
      return true;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(overlay, null);
      messenger.setMockMethodCallHandler(access, null);
      windowSize.dispose();
    });
    await tester.pumpWidget(MaterialApp(
      home: Center(
        child: ValueListenableBuilder<Size>(
          valueListenable: windowSize,
          builder: (_, size, child) => SizedBox(
            width: size.width,
            height: size.height,
            child: child,
          ),
          child: const SystemOverlayFloatingUI(),
        ),
      ),
    ));
    await tester.tap(find.byIcon(Icons.chat_bubble_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reply Suggestions'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Choose a conversation image'), findsOneWidget);

    // The platform creates a new small window and sends a fresh start event.
    windowSize.value = const Size(76, 76);
    unawaited(messenger.handlePlatformMessage(
      'x-slayer/overlay_messenger',
      const JSONMessageCodec().encodeMessage({'action': 'start'}),
      null,
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Choose a conversation image'), findsNothing);
    expect(find.byIcon(Icons.chat_bubble_outline), findsOneWidget);
    expect(windowSize.value, const Size(76, 76));
    await tester.tap(find.byIcon(Icons.chat_bubble_outline));
    await tester.pumpAndSettle();
    expect(find.text('Reply Suggestions'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
