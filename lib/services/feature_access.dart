import 'package:flutter/services.dart';

class FeatureAccess {
  static const _channel = MethodChannel('com.smartchat.ai/feature_access');
  static Future<bool> acquire() async => await _channel.invokeMethod<bool>('acquire') ?? false;
  static Future<void> release() => _channel.invokeMethod<void>('release');
  static Future<void> overlayClosed() => _channel.invokeMethod<void>('overlayClosed');
}
