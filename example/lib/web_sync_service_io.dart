import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

class WebSyncService {
  static final WebSyncService instance = WebSyncService._internal();
  WebSyncService._internal();

  String _serverUrl = "http://10.200.31.42:8080";
  bool _enabled = true;
  bool _isConnectedToWeb = false;
  String _lastSyncStatus = "กำลังค้นหา Web Server บนคอมพิวเตอร์...";
  DateTime? _lastSuccessTime;

  final HttpClient _httpClient = HttpClient()
    ..connectionTimeout = const Duration(milliseconds: 1200)
    ..idleTimeout = const Duration(seconds: 15);

  Timer? _syncTimer;
  Timer? _discoveryTimer;
  RawDatagramSocket? _udpSocket;
  bool _isSending = false;
  bool _dirty = true;

  Map<String, dynamic> Function()? _stateProvider;
  void Function(List<dynamic> commands)? _commandHandler;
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
    _stateProvider = stateProvider;
    _commandHandler = commandHandler;
    _onStatusChanged = onStatusChanged;

    _startUdpDiscovery();

    _syncTimer?.cancel();
    // Push updates at ~10 Hz when dirty, or heartbeat every 800ms
    int tickCount = 0;
    _syncTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      tickCount++;
      if (!_enabled) return;
      if (_dirty || tickCount % 8 == 0) {
        _dirty = false;
        _pushStateNow();
      }
    });
  }

  void markDirty() {
    _dirty = true;
  }

  void setServerUrl(String url) {
    String cleaned = url.trim();
    if (cleaned.isEmpty) return;
    if (!cleaned.startsWith("http://") && !cleaned.startsWith("https://")) {
      cleaned = "http://$cleaned";
    }
    if (cleaned.endsWith("/")) {
      cleaned = cleaned.substring(0, cleaned.length - 1);
    }
    // Add default port 8080 if no port is specified
    final uri = Uri.tryParse(cleaned);
    if (uri != null && !uri.hasPort) {
      cleaned = "${uri.scheme}://${uri.host}:8080";
    }
    _serverUrl = cleaned;
    _lastSyncStatus = "กำลังเชื่อมต่อไปยัง $_serverUrl ...";
    _dirty = true;
    _onStatusChanged?.call();
    _pushStateNow();
  }

  void setEnabled(bool val) {
    _enabled = val;
    if (!_enabled) {
      _isConnectedToWeb = false;
      _lastSyncStatus = "ปิดการซิงค์หน้าเว็บชั่วคราว";
    } else {
      _dirty = true;
    }
    _onStatusChanged?.call();
  }

  void triggerAutoDiscovery() {
    _lastSyncStatus = "กำลังค้นหา IP คอมพิวเตอร์ในวง Wi-Fi...";
    _onStatusChanged?.call();
    _sendUdpDiscoveryPacket();
  }

  Future<void> _startUdpDiscovery() async {
    try {
      _udpSocket?.close();
      _udpSocket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      _udpSocket!.broadcastEnabled = true;
      _udpSocket!.listen((RawSocketEvent event) {
        if (event == RawSocketEvent.read) {
          final dg = _udpSocket!.receive();
          if (dg == null) return;
          final msg = utf8.decode(dg.data, allowMalformed: true).trim();
          if (msg.startsWith("MOVESENSE_WEB_SERVER")) {
            final hostIp = dg.address.address;
            int port = 8080;
            final parts = msg.split(":");
            if (parts.length > 1) {
              port = int.tryParse(parts[1]) ?? 8080;
            }
            final discoveredUrl = "http://$hostIp:$port";
            if (_serverUrl != discoveredUrl || !_isConnectedToWeb) {
              _serverUrl = discoveredUrl;
              _dirty = true;
              _pushStateNow();
            }
          }
        }
      });

      _discoveryTimer?.cancel();
      _discoveryTimer = Timer.periodic(const Duration(seconds: 3), (_) {
        if (!_isConnectedToWeb && _enabled) {
          _sendUdpDiscoveryPacket();
        }
      });
      _sendUdpDiscoveryPacket();
    } catch (e) {
      debugPrint("UDP discovery bind error: $e");
    }
  }

  void _sendUdpDiscoveryPacket() {
    try {
      if (_udpSocket == null) return;
      final data = utf8.encode("MOVESENSE_DISCOVER");
      _udpSocket!.send(data, InternetAddress("255.255.255.255"), 8081);
    } catch (_) {}
  }

  Future<void> _pushStateNow() async {
    if (_isSending || !_enabled || _stateProvider == null) return;
    _isSending = true;

    try {
      final uri = Uri.parse("$_serverUrl/api/sync");
      final payload = jsonEncode(_stateProvider!());
      final bytes = utf8.encode(payload);
      final req = await _httpClient.postUrl(uri);
      req.headers.set(
        HttpHeaders.contentTypeHeader,
        "application/json; charset=utf-8",
      );
      req.contentLength = bytes.length;
      req.add(bytes);
      final resp = await req.close().timeout(const Duration(milliseconds: 1200));
      final bodyStr = await resp.transform(utf8.decoder).join();

      if (resp.statusCode == 200) {
        final bool wasConnected = _isConnectedToWeb;
        _isConnectedToWeb = true;
        _lastSuccessTime = DateTime.now();
        _lastSyncStatus = "ซิงค์แบบ Real-time กับ $_serverUrl";
        if (!wasConnected) {
          _onStatusChanged?.call();
        }
        if (bodyStr.isNotEmpty) {
          final decoded = jsonDecode(bodyStr);
          if (decoded is Map && decoded["commands"] is List) {
            final cmds = decoded["commands"] as List;
            if (cmds.isNotEmpty) {
              _commandHandler?.call(cmds);
              _dirty = true;
            }
          }
        }
      }
    } catch (e) {
      final now = DateTime.now();
      if (_lastSuccessTime == null ||
          now.difference(_lastSuccessTime!).inSeconds > 3) {
        if (_isConnectedToWeb) {
          _isConnectedToWeb = false;
          _lastSyncStatus = "ยังไม่พบคอม ($_serverUrl) - กำลังค้นหาอัตโนมัติ...";
          _onStatusChanged?.call();
        }
      }
    } finally {
      _isSending = false;
    }
  }
}
