import 'package:flutter/services.dart';

class ScreenCaptureService {
  static const MethodChannel _channel =
      MethodChannel('com.smartchat.ai/screen_capture');
  static Future<void> cancelImageRequest() =>
      _channel.invokeMethod<void>('cancelImageRequest');
  static Future<String?> captureScreenAsBase64() =>
      _channel.invokeMethod<String>('captureScreen');
  static Future<List<String>?> pickImagesAsBase64({int maxImages = 5}) async =>
      (await _channel.invokeListMethod<String>('pickImages', {'maxImages': maxImages}));
  static Future<String?> pickImageAsBase64() =>
      _channel.invokeMethod<String>('pickImage');
}
