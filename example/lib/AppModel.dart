import 'dart:async';
import 'dart:collection';

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:mdsflutter_example/Device.dart';
import 'package:mdsflutter/Mds.dart';
import 'package:mdsflutter_example/DeviceConnectionStatus.dart';
import 'package:mdsflutter_example/DeviceModel.dart';
import 'package:mdsflutter_example/WebSyncService.dart';
import 'package:mdsflutter_example/sleep_session_model.dart';

class AppModel extends ChangeNotifier {
  final Set<Device> _deviceList = <Device>{};
  final Map<String, DeviceModel> _deviceModels = <String, DeviceModel>{};
  SleepSessionModel? _sleepSession;
  bool _isScanning = false;
  String _lastError = "";
  void Function(Device)? _onDeviceMdsConnectedCb;
  void Function(Device)? _onDeviceDisonnectedCb;

  // Overnight auto-reconnect state
  final Set<String> _manualDisconnectAddresses = <String>{};
  Device? _autoReconnectTarget;
  Timer? _autoReconnectTimer;
  bool _isAutoReconnecting = false;
  int _autoReconnectAttempts = 0;

  AppModel() {
    WebSyncService.instance.init(
      stateProvider: _buildSyncState,
      commandHandler: _handleWebCommands,
      onStatusChanged: () => notifyListeners(),
    );
  }

  void attachSleepSession(SleepSessionModel session) {
    _sleepSession = session;
    session.onRecordingStateChanged = () {
      WebSyncService.instance.markDirty();
    };
    session.onRecordingStopped = () {
      _stopAutoReconnect();
    };
  }

  UnmodifiableListView<Device> get deviceList =>
      UnmodifiableListView(_deviceList);

  List<Device> get connectedDevices => _deviceList
      .where((d) => d.connectionStatus == DeviceConnectionStatus.CONNECTED)
      .toList();

  bool get isScanning => _isScanning;
  String get lastError => _lastError;
  bool get isAutoReconnecting => _isAutoReconnecting;
  int get autoReconnectAttempts => _autoReconnectAttempts;

  bool get isWebConnected => WebSyncService.instance.isConnectedToWeb;
  String get webServerUrl => WebSyncService.instance.serverUrl;
  String get webSyncStatus => WebSyncService.instance.lastSyncStatus;

  void setWebServerUrl(String url) {
    WebSyncService.instance.setServerUrl(url);
    notifyListeners();
  }

  void triggerWebAutoDiscovery() {
    WebSyncService.instance.triggerAutoDiscovery();
    notifyListeners();
  }

  DeviceModel getOrCreateDeviceModel(Device device) {
    final key = (device.serial != null && device.serial!.isNotEmpty)
        ? device.serial!
        : (device.address ?? "unknown");
    if (_deviceModels.containsKey(key)) {
      final existing = _deviceModels[key]!;
      existing.address = device.address;
      return existing;
    }
    final model = DeviceModel(device.name, device.serial, device.address);
    model.addListener(_onAnyDeviceModelChanged);
    _deviceModels[key] = model;
    WebSyncService.instance.markDirty();
    return model;
  }

  void _onAnyDeviceModelChanged() {
    WebSyncService.instance.markDirty();
  }

  Map<String, dynamic> _buildSyncState() {
    final connected = connectedDevices;
    final List<Map<String, dynamic>> modelsJson = <Map<String, dynamic>>[];
    for (final dev in connected) {
      final m = getOrCreateDeviceModel(dev);
      modelsJson.add(m.toJson());
    }
    return {
      "timestamp": DateTime.now().toIso8601String(),
      "isScanning": _isScanning,
      "lastError": _lastError,
      "connectedCount": connected.length,
      "scannedDevices": _deviceList
          .map((d) => {
                "name": d.name ?? "Movesense",
                "address": d.address ?? "-",
                "serial": d.serial ?? "-",
                "status": d.connectionStatus.statusName,
                "isConnected":
                    d.connectionStatus == DeviceConnectionStatus.CONNECTED,
              })
          .toList(),
      "devices": modelsJson,
      "recording": _sleepSession?.toSyncJson() ??
          {
            "isRecording": false,
            "elapsedSeconds": 0,
            "patientId": "",
            "sampleCount": 0,
          },
    };
  }

  void _handleWebCommands(List<dynamic> commands) {
    for (final raw in commands) {
      if (raw is! Map) continue;
      final String action = (raw["action"] ?? "").toString();
      final String serial = (raw["serial"] ?? "").toString();
      final dynamic payload = raw["payload"];

      if (action == "start_recording") {
        final String pid = (payload is Map && payload["patientId"] != null)
            ? payload["patientId"].toString()
            : "";
        final DeviceModel? targetModel = connectedDevices.isNotEmpty
            ? getOrCreateDeviceModel(connectedDevices.first)
            : null;
        _sleepSession?.startRecording(
          targetModel,
          patientId: pid,
          subscribeAllIfNone: true,
        );
        continue;
      } else if (action == "stop_recording") {
        if (_sleepSession?.isRecording == true) {
          _sleepSession?.stopRecording();
        }
        continue;
      } else if (action == "start_scan") {
        if (!_isScanning) startScan();
        continue;
      } else if (action == "stop_scan") {
        if (_isScanning) stopScan();
        continue;
      } else if (action == "connect_address") {
        final String addr = (raw["address"] ?? "").toString();
        for (final d in _deviceList) {
          if (d.address == addr &&
              d.connectionStatus == DeviceConnectionStatus.NOT_CONNECTED) {
            connectToDevice(d);
            break;
          }
        }
        continue;
      } else if (action == "disconnect_address") {
        final String addr = (raw["address"] ?? "").toString();
        for (final d in _deviceList) {
          if (d.address == addr) {
            disconnectFromDevice(d);
            break;
          }
        }
        continue;
      }

      if (serial == "ALL") {
        for (final dev in connectedDevices) {
          getOrCreateDeviceModel(dev).handleRemoteCommand(action, payload);
        }
      } else if (serial.isNotEmpty && _deviceModels.containsKey(serial)) {
        _deviceModels[serial]!.handleRemoteCommand(action, payload);
      } else if (connectedDevices.isNotEmpty) {
        getOrCreateDeviceModel(connectedDevices.first)
            .handleRemoteCommand(action, payload);
      }
    }
  }

  String get scanButtonText =>
      _isScanning ? "หยุดสแกน (Stop Scan)" : "สแกนหาอุปกรณ์ (Start Scan)";

  void onDeviceMdsConnected(void Function(Device) cb) {
    _onDeviceMdsConnectedCb = cb;
  }

  void onDeviceMdsDisconnected(void Function(Device) cb) {
    _onDeviceDisonnectedCb = cb;
  }

  @override
  void notifyListeners() {
    WebSyncService.instance.markDirty();
    super.notifyListeners();
  }

  void startScan() {
    _lastError = "";
    if (kIsWeb) {
      _isScanning = false;
      _lastError =
          "โหมด Web Browser ไม่รองรับการสแกน BLE โดยตรง — สามารถทดสอบผ่านโหมด Demo (เปิดจำลองแหวน O2Ring หรือดูผลทดสอบในแท็บผลการนอน) ได้ครับ";
      notifyListeners();
      return;
    }
    _deviceList.removeWhere((device) =>
        device.connectionStatus == DeviceConnectionStatus.NOT_CONNECTED);
    notifyListeners();

    try {
      Mds.startScan((name, address) {
        if (address == null || address.isEmpty) return;
        final existing = _deviceList.where((d) => d.address == address);
        if (existing.isEmpty) {
          _deviceList.add(Device(name ?? "Movesense", address));
          notifyListeners();
        }
      });
      _isScanning = true;
      notifyListeners();
    } on PlatformException catch (e) {
      _isScanning = false;
      _lastError = e.message ?? "Scan failed";
      notifyListeners();
    }
  }

  void stopScan() {
    if (!kIsWeb) {
      Mds.stopScan();
    }
    _isScanning = false;
    notifyListeners();
  }

  void connectToDevice(Device device) {
    if (kIsWeb) return;
    _lastError = "";
    if (device.address != null) {
      _manualDisconnectAddresses.remove(device.address);
    }
    if (_isScanning) {
      stopScan();
    }
    device.onConnecting();
    notifyListeners();
    Mds.connect(
        device.address!,
        (serial) => _onDeviceMdsConnected(device.address, serial),
        () => _onDeviceDisconnected(device.address),
        (error) => _onDeviceConnectError(device.address, error),
        (address) => _onDeviceBleConnected(address));
  }

  void disconnectFromDevice(Device device) {
    if (kIsWeb) return;
    if (device.address != null) {
      _manualDisconnectAddresses.add(device.address!);
    }
    if (_autoReconnectTarget?.address == device.address) {
      _stopAutoReconnect();
    }
    if (device.serial != null && _deviceModels.containsKey(device.serial)) {
      final m = _deviceModels.remove(device.serial);
      m?.removeListener(_onAnyDeviceModelChanged);
      m?.unsubscribeAll();
    }
    Mds.disconnect(device.address!);
    _onDeviceDisconnected(device.address);
  }

  void _startAutoReconnect(Device device) {
    if (kIsWeb || device.address == null) return;
    _autoReconnectTarget = device;
    _isAutoReconnecting = true;
    _autoReconnectAttempts = 0;
    _autoReconnectTimer?.cancel();
    _autoReconnectTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      final target = _autoReconnectTarget;
      if (target == null ||
          _sleepSession?.isRecording != true ||
          target.connectionStatus == DeviceConnectionStatus.CONNECTED) {
        _stopAutoReconnect();
        return;
      }
      if (target.connectionStatus == DeviceConnectionStatus.NOT_CONNECTED) {
        _autoReconnectAttempts++;
        debugPrint(
            "Overnight auto-reconnect attempt #$_autoReconnectAttempts to ${target.address}");
        connectToDevice(target);
      }
    });
    // Trigger an initial reconnect try after 3 seconds
    Future<void>.delayed(const Duration(seconds: 3), () {
      final target = _autoReconnectTarget;
      if (target != null &&
          _isAutoReconnecting &&
          _sleepSession?.isRecording == true &&
          target.connectionStatus == DeviceConnectionStatus.NOT_CONNECTED) {
        _autoReconnectAttempts++;
        connectToDevice(target);
      }
    });
    notifyListeners();
  }

  void _stopAutoReconnect() {
    _autoReconnectTimer?.cancel();
    _autoReconnectTimer = null;
    _autoReconnectTarget = null;
    if (_isAutoReconnecting) {
      _isAutoReconnecting = false;
      _autoReconnectAttempts = 0;
      notifyListeners();
    }
  }

  void _onDeviceMdsConnected(String? address, String serial) {
    for (final element in _deviceList) {
      if (element.address == address) {
        final bool wasReconnecting =
            _isAutoReconnecting && _autoReconnectTarget?.address == address;
        element.onMdsConnected(serial);
        final DeviceModel model = getOrCreateDeviceModel(element);
        if (wasReconnecting) {
          _stopAutoReconnect();
          _sleepSession?.onReconnectedDevice(model);
        } else if (_sleepSession?.isRecording == true) {
          _sleepSession?.attachDeviceIfRecording(model);
        }
        notifyListeners();
        if (_onDeviceMdsConnectedCb != null) {
          _onDeviceMdsConnectedCb!.call(element);
        }
        break;
      }
    }
  }

  void _onDeviceBleConnected(String address) {
    for (final element in _deviceList) {
      if (element.address == address) {
        element.onBleConnected(address);
        notifyListeners();
        break;
      }
    }
  }

  void _onDeviceDisconnected(String? address) {
    for (final element in _deviceList) {
      if (element.address == address) {
        if (element.serial != null &&
            _deviceModels.containsKey(element.serial)) {
          final m = _deviceModels.remove(element.serial);
          m?.removeListener(_onAnyDeviceModelChanged);
          m?.unsubscribeAll();
        }
        element.onDisconnected();

        final bool wasManual =
            address != null && _manualDisconnectAddresses.contains(address);
        if (_sleepSession?.isRecording == true && !wasManual) {
          _sleepSession?.detachDeviceWhileRecording();
          if (!_isAutoReconnecting) {
            _startAutoReconnect(element);
          }
        }

        notifyListeners();
        if (_onDeviceDisonnectedCb != null) {
          _onDeviceDisonnectedCb!.call(element);
        }
        break;
      }
    }
  }

  void _onDeviceConnectError(String? address, String error) {
    _lastError = _isAutoReconnecting
        ? "กำลังพยายามเชื่อมต่อ Movesense ใหม่ (ครั้งที่ $_autoReconnectAttempts)..."
        : "เชื่อมต่อไม่สำเร็จ ($address): $error";
    _onDeviceDisconnected(address);
    debugPrint("Error connecting to device: $error");
  }
}
