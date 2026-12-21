import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Platform bridge to native Android (Foreground Service, WakeLock, FileProvider,
/// MediaStore Downloads, Battery Optimization) and native iOS (BLE Background,
/// Documents/Files export, UIActivityViewController share, Low Power Mode check).
class OvernightPlatform {
  static const MethodChannel _channel = MethodChannel('com.somnosense/overnight');

  static bool get isAndroidNative =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static bool get isIosNative =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static bool get isMobileNative => isAndroidNative || isIosNative;

  static Future<bool> startForegroundService({
    required String title,
    required String text,
  }) async {
    if (!isMobileNative) return false;
    try {
      final res = await _channel.invokeMethod<bool>('startForegroundService', {
        'title': title,
        'text': text,
      });
      return res ?? false;
    } catch (e) {
      debugPrint('startForegroundService error: $e');
      return false;
    }
  }

  static Future<void> updateForegroundNotification({
    required String title,
    required String text,
  }) async {
    if (!isMobileNative) return;
    try {
      await _channel.invokeMethod<bool>('updateForegroundNotification', {
        'title': title,
        'text': text,
      });
    } catch (_) {}
  }

  static Future<void> stopForegroundService() async {
    if (!isMobileNative) return;
    try {
      await _channel.invokeMethod<bool>('stopForegroundService');
    } catch (e) {
      debugPrint('stopForegroundService error: $e');
    }
  }

  static Future<String?> getRecordingsDir() async {
    if (!isMobileNative) return null;
    try {
      return await _channel.invokeMethod<String>('getRecordingsDir');
    } catch (e) {
      debugPrint('getRecordingsDir error: $e');
      return null;
    }
  }

  static Future<bool> shareCsvFile(String path, {String? subject}) async {
    if (!isMobileNative) return false;
    try {
      final res = await _channel.invokeMethod<bool>('shareCsvFile', {
        'path': path,
        'subject': subject ?? 'SomnoSense AI Sleep Recording CSV',
      });
      return res ?? false;
    } catch (e) {
      debugPrint('shareCsvFile error: $e');
      return false;
    }
  }

  static Future<String?> saveCopyToDownloads(
    String path, {
    String? fileName,
  }) async {
    if (!isMobileNative) return null;
    try {
      return await _channel.invokeMethod<String>('saveCopyToDownloads', {
        'path': path,
        'fileName': fileName,
      });
    } catch (e) {
      debugPrint('saveCopyToDownloads error: $e');
      return null;
    }
  }

  static Future<bool> isIgnoringBatteryOptimizations() async {
    if (!isMobileNative) return true;
    try {
      final res =
          await _channel.invokeMethod<bool>('isIgnoringBatteryOptimizations');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestIgnoreBatteryOptimizations() async {
    if (!isMobileNative) return false;
    try {
      final res = await _channel
          .invokeMethod<bool>('requestIgnoreBatteryOptimizations');
      return res ?? false;
    } catch (e) {
      debugPrint('requestIgnoreBatteryOptimizations error: $e');
      return false;
    }
  }
}
