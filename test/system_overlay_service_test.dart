import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_chat_ai/models/contact_model.dart';
import 'package:smart_chat_ai/services/system_overlay_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const plugin = MethodChannel('x-slayer/overlay_channel');
  const setup = MethodChannel('com.smartchat.ai/overlay_setup');
  const messages = BasicMessageChannel<Object?>(
    'x-slayer/overlay_messenger',
    JSONMessageCodec(),
  );
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(plugin, null);
    messenger.setMockMethodCallHandler(setup, null);
    messenger.setMockDecodedMessageHandler<Object?>(messages, null);
  });

  test(
      'restart waits for service destruction before preparing and sharing target',
      () async {
    var active = true;
    var closing = false;
    var stoppingReads = 0;
    final events = <String>[];
    messenger.setMockMethodCallHandler(plugin, (call) async {
      switch (call.method) {
        case 'checkPermission':
          return true;
        case 'isOverlayActive':
          if (closing && ++stoppingReads >= 2) active = false;
          return active;
        case 'closeOverlay':
          events.add('close');
          closing = true;
          return true;
        case 'showOverlay':
          events.add('show');
          closing = false;
          active = true;
          return null;
      }
      throw UnimplementedError(call.method);
    });
    messenger.setMockMethodCallHandler(setup, (call) async {
      expect(active, isFalse);
      expect(stoppingReads, greaterThanOrEqualTo(2));
      events.add(call.method);
      return null;
    });
    messenger.setMockDecodedMessageHandler<Object?>(messages, (message) async {
      expect(active, isTrue);
      events.add('share');
      return message;
    });
    expect(
        await SystemOverlayService.showSystemOverlay(
          target:
              ContactModel(id: 'test', name: 'Test', relationship: 'Friend'),
        ),
        isTrue);
    expect(events, ['close', 'prepare', 'show', 'share']);
  });

  test('closing an already stopped overlay does not call hanging plugin close',
      () async {
    messenger.setMockMethodCallHandler(plugin, (call) async {
      expect(call.method, 'isOverlayActive');
      return false;
    });
    await SystemOverlayService.closeSystemOverlay();
  });
}
