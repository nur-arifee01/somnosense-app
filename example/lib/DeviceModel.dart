import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:mdsflutter/Mds.dart';

class DeviceModel extends ChangeNotifier {
  final String? _name;
  final String? _serial;
  String? _address;

  String? get name => _name;
  String? get serial => _serial;
  String? get address => _address;
  set address(String? addr) => _address = addr;

  // 1. App Info & Device Info
  String _appName = "-";
  String _appVersion = "-";
  String _appCompany = "-";
  String _swVersion = "-";
  String get appName => _appName;
  String get appVersion => _appVersion;
  String get appCompany => _appCompany;
  String get swVersion => _swVersion;

  // 2. Battery / Energy
  String _batteryLevel = "-";
  int _batteryPercent = -1;
  String get batteryLevel => _batteryLevel;
  int get batteryPercent => _batteryPercent;

  // 3. Linear Acceleration & Posture
  StreamSubscription? _accSubscription;
  int _accSampleRate = 26;
  int get accSampleRate => _accSampleRate;
  String _accelerometerData = "";
  String get accelerometerData => _accelerometerData;
  double _accX = 0.0;
  double _accY = 0.0;
  double _accZ = 0.0;
  double get accX => _accX;
  double get accY => _accY;
  double get accZ => _accZ;
  String _posture = "";
  String get posture => _posture;
  bool get accelerometerSubscribed => _accSubscription != null;

  // 4. Heart Rate & R-R Interval
  StreamSubscription? _hrSubscription;
  String _hrData = "";
  String get hrData => _hrData;
  double _hrBpm = 0.0;
  double get hrBpm => _hrBpm;
  String _rrIntervalData = "";
  String get rrIntervalData => _rrIntervalData;
  int _rrMs = 0;
  int get rrMs => _rrMs;
  bool get hrSubscribed => _hrSubscription != null;

  // 5. Angular Velocity (Gyroscope)
  StreamSubscription? _gyroSubscription;
  int _gyroSampleRate = 26;
  int get gyroSampleRate => _gyroSampleRate;
  String _gyroData = "";
  String get gyroData => _gyroData;
  double _gyroX = 0.0;
  double _gyroY = 0.0;
  double _gyroZ = 0.0;
  bool get gyroSubscribed => _gyroSubscription != null;

  // 6. Magnetic Field (Magnetometer)
  StreamSubscription? _magnSubscription;
  int _magnSampleRate = 26;
  int get magnSampleRate => _magnSampleRate;
  String _magnData = "";
  String get magnData => _magnData;
  double _magnX = 0.0;
  double _magnY = 0.0;
  double _magnZ = 0.0;
  bool get magnSubscribed => _magnSubscription != null;

  // 7. Multi Subscription (Acc + Gyro + Magn together)
  bool get multiSubscribed =>
      accelerometerSubscribed && gyroSubscribed && magnSubscribed;

  // 8. IMU (IMU6 / IMU9)
  StreamSubscription? _imuSubscription;
  String _imuMode = "IMU6"; // "IMU6" or "IMU9"
  String get imuMode => _imuMode;
  int _imuSampleRate = 26;
  int get imuSampleRate => _imuSampleRate;
  String _imuAccData = "";
  String _imuGyroData = "";
  String _imuMagnData = "";
  String get imuAccData => _imuAccData;
  String get imuGyroData => _imuGyroData;
  String get imuMagnData => _imuMagnData;
  bool get imuSubscribed => _imuSubscription != null;

  // 9. ECG (Electrocardiogram)
  StreamSubscription? _ecgSubscription;
  int _ecgSampleRate = 125;
  int get ecgSampleRate => _ecgSampleRate;
  final List<double> _ecgSamples = <double>[];
  List<double> get ecgSamples => _ecgSamples;
  String _ecgStatus = "";
  String get ecgStatus => _ecgStatus;
  bool get ecgSubscribed => _ecgSubscription != null;

  // 10. LED
  bool _ledStatus = false;
  bool get ledStatus => _ledStatus;

  // 11. Temperature
  String _temperature = "";
  double? _temperatureCelsius;
  String get temperature => _temperature;
  double? get temperatureCelsius => _temperatureCelsius;

  // 12. Memory Diagnostic & Device Settings
  String _memoryDiagnostic = "";
  String get memoryDiagnostic => _memoryDiagnostic;
  String _uartStatus = "-";
  String get uartStatus => _uartStatus;
  String _settingsMessage = "";
  String get settingsMessage => _settingsMessage;

  // 13. Saved Data (CSV Log Buffer)
  final List<String> _csvLogs = <String>[
    "Timestamp,Sensor,Value1,Value2,Value3,Extra"
  ];
  List<String> get csvLogs => _csvLogs;
  int get csvRowCount => _csvLogs.length - 1;

  DeviceModel(this._name, this._serial, [this._address]) {
    if (_serial != null && _serial!.isNotEmpty) {
      fetchDeviceAndAppInfo();
      getBatteryLevel();
    }
  }

  @override
  void dispose() {
    unsubscribeAll();
    super.dispose();
  }

  void unsubscribeAll() {
    _accSubscription?.cancel();
    _accSubscription = null;
    _hrSubscription?.cancel();
    _hrSubscription = null;
    _gyroSubscription?.cancel();
    _gyroSubscription = null;
    _magnSubscription?.cancel();
    _magnSubscription = null;
    _imuSubscription?.cancel();
    _imuSubscription = null;
    _ecgSubscription?.cancel();
    _ecgSubscription = null;
  }

  void _addCsvLog(String sensor, String v1,
      [String v2 = "", String v3 = "", String extra = ""]) {
    final ts = DateTime.now().toIso8601String();
    _csvLogs.add("$ts,$sensor,$v1,$v2,$v3,$extra");
    if (_csvLogs.length > 501) {
      _csvLogs.removeAt(1);
    }
  }

  void clearCsvLogs() {
    _csvLogs.clear();
    _csvLogs.add("Timestamp,Sensor,Value1,Value2,Value3,Extra");
    notifyListeners();
  }

  // =========================================================
  // 1. App Info (/Info/App & /Info)
  // =========================================================
  void fetchDeviceAndAppInfo() {
    if (_serial == null || _serial!.isEmpty) return;

    MdsAsync.get(Mds.createRequestUri(_serial!, "/Info"), "{}").then((value) {
      if (value is Map) {
        _swVersion = (value["Sw"] ?? value["sw"] ?? "-").toString();
        notifyListeners();
      }
    }).catchError((e) {
      debugPrint("GET /Info error: $e");
    });

    MdsAsync.get(Mds.createRequestUri(_serial!, "/Info/App"), "{}")
        .then((value) {
      if (value is Map) {
        _appName = (value["name"] ?? value["Name"] ?? "-").toString();
        _appVersion = (value["version"] ?? value["Version"] ?? "-").toString();
        _appCompany = (value["company"] ?? value["Company"] ?? "-").toString();
        notifyListeners();
      }
    }).catchError((e) {
      debugPrint("GET /Info/App error: $e");
    });
  }

  // =========================================================
  // 2. Battery / Energy (/System/Energy/Level)
  // =========================================================
  void getBatteryLevel() {
    if (_serial == null || _serial!.isEmpty) return;
    MdsAsync.get(Mds.createRequestUri(_serial!, "/System/Energy/Level"), "{}")
        .then((value) {
      if (value is num) {
        _batteryPercent = value.toInt();
        _batteryLevel = "$_batteryPercent %";
      } else if (value is Map && value.containsKey("Content")) {
        final raw = value["Content"];
        _batteryPercent = raw is num ? raw.toInt() : (int.tryParse("$raw") ?? -1);
        _batteryLevel = "${value["Content"]} %";
      } else {
        _batteryPercent = int.tryParse("$value") ?? -1;
        _batteryLevel = "$value %";
      }
      _addCsvLog("Battery", _batteryLevel);
      notifyListeners();
    }).catchError((e) {
      _batteryLevel = "อ่านค่าไม่ได้";
      notifyListeners();
    });
  }

  // =========================================================
  // 3. Linear Acceleration (/Meas/Acc/{rate}) + Posture
  // =========================================================
  void setAccSampleRate(int rate) {
    _accSampleRate = rate;
    if (accelerometerSubscribed) {
      unsubscribeFromAccelerometer();
      subscribeToAccelerometer();
    } else {
      notifyListeners();
    }
  }

  void subscribeToAccelerometer() {
    _accelerometerData = "";
    _posture = "";
    _accSubscription?.cancel();
    _accSubscription = MdsAsync.subscribe(
            Mds.createSubscriptionUri(_serial!, "/Meas/Acc/$_accSampleRate"),
            "{}")
        .listen((event) {
      _onNewAccelerometerData(event);
    }, onError: (e) {
      debugPrint("Acc error: $e");
      unsubscribeFromAccelerometer();
    });
    notifyListeners();
  }

  void _onNewAccelerometerData(dynamic accData) {
    if (accData is! Map || !accData.containsKey("Body")) return;
    Map<String, dynamic> body = accData["Body"];
    List<dynamic>? accArray = body["ArrayAcc"];
    if (accArray == null || accArray.isEmpty) return;
    dynamic acc = accArray.last;
    double x = (acc["x"] as num).toDouble();
    double y = (acc["y"] as num).toDouble();
    double z = (acc["z"] as num).toDouble();
    _accX = x;
    _accY = y;
    _accZ = z;
    _accelerometerData = "x: ${x.toStringAsFixed(2)}\n"
        "y: ${y.toStringAsFixed(2)}\n"
        "z: ${z.toStringAsFixed(2)}";
    _posture = _detectPosture(x, y, z);
    _addCsvLog("Acc", x.toStringAsFixed(3), y.toStringAsFixed(3),
        z.toStringAsFixed(3), _posture);
    notifyListeners();
  }

  String _detectPosture(double x, double y, double z) {
    double magnitude = math.sqrt(x * x + y * y + z * z);
    if (magnitude < 6.0 || magnitude > 14.0) {
      return "กำลังเคลื่อนไหว";
    }

    double absX = x.abs();
    double absY = y.abs();
    double absZ = z.abs();

    if (absZ >= absX && absZ >= absY && absZ > 5.0) {
      return z > 0 ? "นอนหงาย (Supine)" : "นอนคว่ำ (Prone)";
    } else if (absX >= absY && absX >= absZ && absX > 5.0) {
      return x > 0 ? "นอนตะแคงขวา" : "นอนตะแคงซ้าย";
    } else if (absY >= absX && absY >= absZ && absY > 5.0) {
      return y > 0 ? "ยืน / นั่งตัวตรง" : "ยืน / นั่ง (กลับหัว)";
    } else {
      return "กึ่งเอน / เอียงตัว";
    }
  }

  void unsubscribeFromAccelerometer() {
    _accSubscription?.cancel();
    _accSubscription = null;
    notifyListeners();
  }

  // =========================================================
  // 4. Heart Rate & R-R Interval (/Meas/HR)
  // =========================================================
  void subscribeToHr() {
    _hrData = "";
    _rrIntervalData = "";
    _hrSubscription?.cancel();
    _hrSubscription = MdsAsync.subscribe(
            Mds.createSubscriptionUri(_serial!, "/Meas/HR"), "{}")
        .listen((event) {
      _onNewHrData(event);
    }, onError: (e) {
      debugPrint("HR error: $e");
      unsubscribeFromHr();
    });
    notifyListeners();
  }

  void _onNewHrData(dynamic hrData) {
    if (hrData is! Map || !hrData.containsKey("Body")) return;
    Map<String, dynamic> body = hrData["Body"];
    double hr = (body["average"] as num).toDouble();
    _hrBpm = hr;
    _hrData = "${hr.toStringAsFixed(1)} bpm";

    int? latestRrMs;
    if (body.containsKey("rrData") && body["rrData"] is List) {
      List<dynamic> rrList = body["rrData"];
      if (rrList.isNotEmpty) {
        int rrMs = (rrList.last as num).toInt();
        if (rrMs > 0) {
          latestRrMs = rrMs;
          _rrMs = rrMs;
          double rrSec = rrMs / 1000.0;
          _rrIntervalData = "$rrMs ms (${rrSec.toStringAsFixed(2)} วินาที)";
        }
      }
    }
    if (_rrIntervalData.isEmpty && hr > 0) {
      int estRrMs = (60000.0 / hr).round();
      latestRrMs = estRrMs;
      _rrMs = estRrMs;
      double estRrSec = estRrMs / 1000.0;
      _rrIntervalData = "$estRrMs ms (${estRrSec.toStringAsFixed(2)} วินาที)";
    }
    _addCsvLog(
        "HR", hr.toStringAsFixed(1), (latestRrMs ?? 0).toString(), "ms");
    notifyListeners();
  }

  void unsubscribeFromHr() {
    _hrSubscription?.cancel();
    _hrSubscription = null;
    notifyListeners();
  }

  // =========================================================
  // 5. Angular Velocity / Gyroscope (/Meas/Gyro/{rate})
  // =========================================================
  void setGyroSampleRate(int rate) {
    _gyroSampleRate = rate;
    if (gyroSubscribed) {
      unsubscribeFromGyro();
      subscribeToGyro();
    } else {
      notifyListeners();
    }
  }

  void subscribeToGyro() {
    _gyroData = "";
    _gyroSubscription?.cancel();
    _gyroSubscription = MdsAsync.subscribe(
            Mds.createSubscriptionUri(_serial!, "/Meas/Gyro/$_gyroSampleRate"),
            "{}")
        .listen((event) {
      if (event is! Map || !event.containsKey("Body")) return;
      Map<String, dynamic> body = event["Body"];
      List<dynamic>? arr = body["ArrayGyro"];
      if (arr == null || arr.isEmpty) return;
      dynamic g = arr.last;
      double x = (g["x"] as num).toDouble();
      double y = (g["y"] as num).toDouble();
      double z = (g["z"] as num).toDouble();
      _gyroX = x;
      _gyroY = y;
      _gyroZ = z;
      _gyroData = "x: ${x.toStringAsFixed(2)} °/s\n"
          "y: ${y.toStringAsFixed(2)} °/s\n"
          "z: ${z.toStringAsFixed(2)} °/s";
      _addCsvLog("Gyro", x.toStringAsFixed(3), y.toStringAsFixed(3),
          z.toStringAsFixed(3));
      notifyListeners();
    }, onError: (e) {
      debugPrint("Gyro error: $e");
      unsubscribeFromGyro();
    });
    notifyListeners();
  }

  void unsubscribeFromGyro() {
    _gyroSubscription?.cancel();
    _gyroSubscription = null;
    notifyListeners();
  }

  // =========================================================
  // 6. Magnetic Field / Magnetometer (/Meas/Magn/{rate})
  // =========================================================
  void setMagnSampleRate(int rate) {
    _magnSampleRate = rate;
    if (magnSubscribed) {
      unsubscribeFromMagn();
      subscribeToMagn();
    } else {
      notifyListeners();
    }
  }

  void subscribeToMagn() {
    _magnData = "";
    _magnSubscription?.cancel();
    _magnSubscription = MdsAsync.subscribe(
            Mds.createSubscriptionUri(_serial!, "/Meas/Magn/$_magnSampleRate"),
            "{}")
        .listen((event) {
      if (event is! Map || !event.containsKey("Body")) return;
      Map<String, dynamic> body = event["Body"];
      List<dynamic>? arr = body["ArrayMagn"] ?? body["ArrayMagnl"];
      if (arr == null || arr.isEmpty) return;
      dynamic m = arr.last;
      double x = (m["x"] as num).toDouble();
      double y = (m["y"] as num).toDouble();
      double z = (m["z"] as num).toDouble();
      _magnX = x;
      _magnY = y;
      _magnZ = z;
      _magnData = "x: ${x.toStringAsFixed(2)} µT\n"
          "y: ${y.toStringAsFixed(2)} µT\n"
          "z: ${z.toStringAsFixed(2)} µT";
      _addCsvLog("Magn", x.toStringAsFixed(3), y.toStringAsFixed(3),
          z.toStringAsFixed(3));
      notifyListeners();
    }, onError: (e) {
      debugPrint("Magn error: $e");
      unsubscribeFromMagn();
    });
    notifyListeners();
  }

  void unsubscribeFromMagn() {
    _magnSubscription?.cancel();
    _magnSubscription = null;
    notifyListeners();
  }

  // =========================================================
  // 7. Multi Subscription (Acc + Gyro + Magn simultaneously)
  // =========================================================
  void toggleMultiSubscription() {
    if (multiSubscribed) {
      unsubscribeFromAccelerometer();
      unsubscribeFromGyro();
      unsubscribeFromMagn();
    } else {
      if (!accelerometerSubscribed) subscribeToAccelerometer();
      if (!gyroSubscribed) subscribeToGyro();
      if (!magnSubscribed) subscribeToMagn();
    }
  }

  // =========================================================
  // 8. IMU (IMU6 / IMU9) (/Meas/IMU6/{rate} or /Meas/IMU9/{rate})
  // =========================================================
  void setImuMode(String mode) {
    if (_imuMode == mode) return;
    _imuMode = mode;
    if (imuSubscribed) {
      unsubscribeFromImu();
      subscribeToImu();
    } else {
      notifyListeners();
    }
  }

  void subscribeToImu() {
    _imuAccData = "";
    _imuGyroData = "";
    _imuMagnData = "";
    _imuSubscription?.cancel();
    _imuSubscription = MdsAsync.subscribe(
            Mds.createSubscriptionUri(
                _serial!, "/Meas/$_imuMode/$_imuSampleRate"),
            "{}")
        .listen((event) {
      if (event is! Map || !event.containsKey("Body")) return;
      Map<String, dynamic> body = event["Body"];
      List<dynamic>? accArr = body["ArrayAcc"];
      List<dynamic>? gyroArr = body["ArrayGyro"];
      List<dynamic>? magnArr = body["ArrayMagn"] ?? body["ArrayMagnl"];

      if (accArr != null && accArr.isNotEmpty) {
        dynamic a = accArr.last;
        double ax = (a["x"] as num).toDouble();
        double ay = (a["y"] as num).toDouble();
        double az = (a["z"] as num).toDouble();
        _accX = ax;
        _accY = ay;
        _accZ = az;
        _imuAccData =
            "x: ${ax.toStringAsFixed(2)}, y: ${ay.toStringAsFixed(2)}, z: ${az.toStringAsFixed(2)}";
        _posture = _detectPosture(ax, ay, az);
      }
      if (gyroArr != null && gyroArr.isNotEmpty) {
        dynamic g = gyroArr.last;
        double gx = (g["x"] as num).toDouble();
        double gy = (g["y"] as num).toDouble();
        double gz = (g["z"] as num).toDouble();
        _gyroX = gx;
        _gyroY = gy;
        _gyroZ = gz;
        _imuGyroData =
            "x: ${gx.toStringAsFixed(2)}, y: ${gy.toStringAsFixed(2)}, z: ${gz.toStringAsFixed(2)}";
      }
      if (magnArr != null && magnArr.isNotEmpty) {
        dynamic m = magnArr.last;
        double mx = (m["x"] as num).toDouble();
        double my = (m["y"] as num).toDouble();
        double mz = (m["z"] as num).toDouble();
        _magnX = mx;
        _magnY = my;
        _magnZ = mz;
        _imuMagnData =
            "x: ${mx.toStringAsFixed(2)}, y: ${my.toStringAsFixed(2)}, z: ${mz.toStringAsFixed(2)}";
      }
      _addCsvLog("$_imuMode", _imuAccData.replaceAll(",", ";"),
          _imuGyroData.replaceAll(",", ";"), _imuMagnData.replaceAll(",", ";"));
      notifyListeners();
    }, onError: (e) {
      debugPrint("IMU error: $e");
      unsubscribeFromImu();
    });
    notifyListeners();
  }

  void unsubscribeFromImu() {
    _imuSubscription?.cancel();
    _imuSubscription = null;
    notifyListeners();
  }

  // =========================================================
  // 9. ECG (/Meas/ECG/{rate})
  // =========================================================
  void setEcgSampleRate(int rate) {
    _ecgSampleRate = rate;
    if (ecgSubscribed) {
      unsubscribeFromEcg();
      subscribeToEcg();
    } else {
      notifyListeners();
    }
  }

  void subscribeToEcg() {
    _ecgSamples.clear();
    _ecgStatus = "กำลังรับสัญญาณ ECG ($_ecgSampleRate Hz)...";
    _ecgSubscription?.cancel();
    _ecgSubscription = MdsAsync.subscribe(
            Mds.createSubscriptionUri(_serial!, "/Meas/ECG/$_ecgSampleRate"),
            "{}")
        .listen((event) {
      if (event is! Map || !event.containsKey("Body")) return;
      Map<String, dynamic> body = event["Body"];
      List<dynamic>? samples = body["Samples"];
      if (samples == null || samples.isEmpty) return;

      for (final s in samples) {
        _ecgSamples.add((s as num).toDouble());
      }
      while (_ecgSamples.length > 250) {
        _ecgSamples.removeAt(0);
      }
      int latestSample = (samples.last as num).toInt();
      _ecgStatus = "Sample ล่าสุด: $latestSample ($_ecgSampleRate Hz)";
      _addCsvLog("ECG", latestSample.toString());
      notifyListeners();
    }, onError: (e) {
      _ecgStatus = "ECG Error: $e";
      unsubscribeFromEcg();
    });
    notifyListeners();
  }

  void unsubscribeFromEcg() {
    _ecgSubscription?.cancel();
    _ecgSubscription = null;
    notifyListeners();
  }

  // =========================================================
  // 10. LED (/Component/Led)
  // =========================================================
  void switchLed() {
    Map<String, bool> contract = <String, bool>{"isOn": !_ledStatus};
    MdsAsync.put(
            Mds.createRequestUri(_serial!, "/Component/Led"), jsonEncode(contract))
        .then((value) {
      _ledStatus = !_ledStatus;
      notifyListeners();
    }).catchError((e) {
      debugPrint("switchLed error: $e");
    });
  }

  // =========================================================
  // 11. Temperature (/Meas/Temp)
  // =========================================================
  void getTemperature() {
    MdsAsync.get(Mds.createRequestUri(_serial!, "/Meas/Temp"), "{}")
        .then((value) {
      double kelvin = (value["Measurement"] as num).toDouble();
      double celsius = kelvin - 273.15;
      _temperatureCelsius = celsius;
      _temperature =
          "${celsius.toStringAsFixed(1)} °C (${kelvin.toStringAsFixed(1)} K)";
      _addCsvLog("Temp", celsius.toStringAsFixed(2), kelvin.toStringAsFixed(2));
      notifyListeners();
    }).catchError((e) {
      _temperature = "อ่านค่าไม่ได้";
      notifyListeners();
    });
  }

  // =========================================================
  // 12. Memory Diagnostic & Device Settings
  // =========================================================
  void getMemoryDiagnostic() {
    _memoryDiagnostic = "กำลังดึงข้อมูลหน่วยความจำ...";
    notifyListeners();
    MdsAsync.get(
            Mds.createRequestUri(_serial!, "/Whiteboard/Metrics/Threads"), "{}")
        .then((value) {
      _memoryDiagnostic = const JsonEncoder.withIndent('  ').convert(value);
      notifyListeners();
    }).catchError((e) {
      _memoryDiagnostic = "อุปกรณ์นี้ไม่รองรับคำสั่ง Memory Diagnostic ($e)";
      notifyListeners();
    });
  }

  void getUartStatus() {
    MdsAsync.get(Mds.createRequestUri(_serial!, "/System/Settings/UartOn"), "{}")
        .then((value) {
      _uartStatus = value.toString();
      notifyListeners();
    }).catchError((e) {
      _uartStatus = "ไม่รองรับ ($e)";
      notifyListeners();
    });
  }

  void setUartStatus(bool enable) {
    MdsAsync.put(Mds.createRequestUri(_serial!, "/System/Settings/UartOn"),
            jsonEncode({"State": enable}))
        .then((_) {
      _uartStatus = enable ? "Enabled (true)" : "Disabled (false)";
      _settingsMessage = "อัปเดตสถานะ UART สำเร็จ";
      notifyListeners();
    }).catchError((e) {
      _settingsMessage = "ตั้งค่า UART ไม่สำเร็จ: $e";
      notifyListeners();
    });
  }

  void setPowerOffAfterReset(bool enable) {
    MdsAsync.put(
            Mds.createRequestUri(
                _serial!, "/System/Settings/PowerOffAfterReset"),
            jsonEncode({"State": enable}))
        .then((_) {
      _settingsMessage = "ตั้งค่า PowerOffAfterReset = $enable สำเร็จ";
      notifyListeners();
    }).catchError((e) {
      _settingsMessage = "ตั้งค่า PowerOffAfterReset ไม่สำเร็จ: $e";
      notifyListeners();
    });
  }

  // =========================================================
  // 13. Remote Command Execution & Web Sync Serialization
  // =========================================================
  void handleRemoteCommand(String action, [dynamic payload]) {
    switch (action) {
      case "refresh_info":
        fetchDeviceAndAppInfo();
        getBatteryLevel();
        break;
      case "toggle_acc":
        if (accelerometerSubscribed) {
          unsubscribeFromAccelerometer();
        } else {
          subscribeToAccelerometer();
        }
        break;
      case "set_acc_rate":
        if (payload is num) setAccSampleRate(payload.toInt());
        break;
      case "toggle_hr":
        if (hrSubscribed) {
          unsubscribeFromHr();
        } else {
          subscribeToHr();
        }
        break;
      case "toggle_ecg":
        if (ecgSubscribed) {
          unsubscribeFromEcg();
        } else {
          subscribeToEcg();
        }
        break;
      case "set_ecg_rate":
        if (payload is num) setEcgSampleRate(payload.toInt());
        break;
      case "toggle_gyro":
        if (gyroSubscribed) {
          unsubscribeFromGyro();
        } else {
          subscribeToGyro();
        }
        break;
      case "toggle_magn":
        if (magnSubscribed) {
          unsubscribeFromMagn();
        } else {
          subscribeToMagn();
        }
        break;
      case "toggle_imu":
        if (imuSubscribed) {
          unsubscribeFromImu();
        } else {
          subscribeToImu();
        }
        break;
      case "set_imu_mode":
        if (payload is String) setImuMode(payload);
        break;
      case "toggle_multi":
        toggleMultiSubscription();
        break;
      case "get_temp":
        getTemperature();
        break;
      case "toggle_led":
        switchLed();
        break;
      case "run_diagnostic":
        getMemoryDiagnostic();
        break;
      case "clear_csv":
        clearCsvLogs();
        break;
      case "subscribe_sleep_preset":
        if (!hrSubscribed) subscribeToHr();
        if (!ecgSubscribed) subscribeToEcg();
        if (!accelerometerSubscribed) subscribeToAccelerometer();
        getBatteryLevel();
        break;
      case "unsubscribe_all_sensors":
        unsubscribeAll();
        break;
    }
  }

  Map<String, dynamic> toJson() {
    final int logStart = _csvLogs.length > 60 ? _csvLogs.length - 60 : 0;
    return {
      "name": _name ?? "Movesense",
      "serial": _serial ?? "-",
      "address": _address ?? "-",
      "swVersion": _swVersion,
      "appName": _appName,
      "appVersion": _appVersion,
      "appCompany": _appCompany,
      "batteryLevel": _batteryLevel,
      "accSampleRate": _accSampleRate,
      "accelerometerSubscribed": accelerometerSubscribed,
      "accelerometerData": _accelerometerData,
      "accX": _accX,
      "accY": _accY,
      "accZ": _accZ,
      "posture": _posture,
      "hrSubscribed": hrSubscribed,
      "hrData": _hrData,
      "hrBpm": _hrBpm,
      "rrIntervalData": _rrIntervalData,
      "rrMs": _rrMs,
      "ecgSampleRate": _ecgSampleRate,
      "ecgSubscribed": ecgSubscribed,
      "ecgStatus": _ecgStatus,
      "ecgSamples": _ecgSamples,
      "gyroSampleRate": _gyroSampleRate,
      "gyroSubscribed": gyroSubscribed,
      "gyroData": _gyroData,
      "gyroX": _gyroX,
      "gyroY": _gyroY,
      "gyroZ": _gyroZ,
      "magnSampleRate": _magnSampleRate,
      "magnSubscribed": magnSubscribed,
      "magnData": _magnData,
      "magnX": _magnX,
      "magnY": _magnY,
      "magnZ": _magnZ,
      "imuMode": _imuMode,
      "imuSubscribed": imuSubscribed,
      "imuAccData": _imuAccData,
      "imuGyroData": _imuGyroData,
      "imuMagnData": _imuMagnData,
      "multiSubscribed": multiSubscribed,
      "temperature": _temperature,
      "ledStatus": _ledStatus,
      "memoryDiagnostic": _memoryDiagnostic,
      "uartStatus": _uartStatus,
      "settingsMessage": _settingsMessage,
      "csvRowCount": csvRowCount,
      "recentCsvLogs": _csvLogs.sublist(logStart),
    };
  }
}
