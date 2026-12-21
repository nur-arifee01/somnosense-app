import 'package:flutter/foundation.dart';

class WebSyncService {
  static final WebSyncService instance = WebSyncService._internal();
  WebSyncService._internal();

  String _serverUrl = "http://localhost:8080";
  bool _enabled = false;
  final bool _isConnectedToWeb = false;
  String _lastSyncStatus = "กำลังรันบน Web Browser (โหมดแสดงผล / Demo)";
  VoidCallback? _onStatusChanged;

  String get serverUrl => _serverUrl;
  bool get enabled => _enabled;
  bool get isConnectedToWeb => _isConnectedToWeb;
  String get lastSyncStatus => _lastSyncStatus;

  void init({
    required Map<String, dynamic> Function() stateProvider,
    required void Function(List<dynamic> commands) commandHandler,
    required VoidCallback onStatusChanged,
  }) {
    _onStatusChanged = onStatusChanged;
  }

  void markDirty() {}

  void setServerUrl(String url) {
    final cleaned = url.trim();
    if (cleaned.isEmpty) return;
    _serverUrl = cleaned;
    _lastSyncStatus = "บันทึก URL แล้ว (โหมด Web Browser)";
    _onStatusChanged?.call();
  }

  void setEnabled(bool val) {
    _enabled = val;
    _lastSyncStatus = val
        ? "กำลังรันบน Web Browser (โหมดแสดงผล / Demo)"
        : "ปิดการซิงค์ชั่วคราว";
    _onStatusChanged?.call();
  }

  void triggerAutoDiscovery() {
    _lastSyncStatus = "Auto-Discover รองรับเฉพาะบนแอปมือถือ Android/iOS";
    _onStatusChanged?.call();
  }
}
