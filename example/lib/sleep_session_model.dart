import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:mdsflutter_example/DeviceModel.dart';
import 'package:mdsflutter_example/overnight_platform.dart';
import 'package:mdsflutter_example/sleep_analytics.dart';
import 'package:mdsflutter_example/sleep_csv_storage.dart';
import 'package:mdsflutter_example/sleep_diary_storage.dart';

/// Immutable summary produced when a real Movesense PSG recording finishes
/// or when a historical CSV recording is opened from on-device storage.
class SleepSessionSummary {
  final String patientId;
  final DateTime startTime;
  final DateTime endTime;
  final Duration duration;
  final bool isDemo;
  final bool isLoadedFromHistory;
  final bool hasSpo2Data;
  final double? ahi;
  final int? apneaEvents;
  final int? hypopneaEvents;
  final double? odi3;
  final double? odi4;
  final int? minSpo2;
  final double? avgSpo2;
  final double? timeBelow90Pct;
  final double avgHr;
  final double minHr;
  final double maxHr;
  final double? avgRrMs;
  final double? hrvRmssd;
  final double? avgTempC;
  final int supinePct;
  final int sidePct;
  final int pronePct;
  final int otherPosturePct;
  final int totalSamples;
  final String? csvFilePath;
  final String? csvFileName;
  final int csvRowsWritten;
  final int reconnectCount;
  final SleepAnalyticsResult analytics;

  const SleepSessionSummary({
    this.patientId = "",
    required this.startTime,
    required this.endTime,
    required this.duration,
    required this.isDemo,
    this.isLoadedFromHistory = false,
    required this.hasSpo2Data,
    required this.ahi,
    required this.apneaEvents,
    required this.hypopneaEvents,
    required this.odi3,
    required this.odi4,
    required this.minSpo2,
    required this.avgSpo2,
    required this.timeBelow90Pct,
    required this.avgHr,
    required this.minHr,
    required this.maxHr,
    this.avgRrMs,
    this.hrvRmssd,
    this.avgTempC,
    required this.supinePct,
    required this.sidePct,
    required this.pronePct,
    required this.otherPosturePct,
    required this.totalSamples,
    this.csvFilePath,
    this.csvFileName,
    this.csvRowsWritten = 0,
    this.reconnectCount = 0,
    required this.analytics,
  });

  String get dominantPostureLabel {
    if (totalSamples == 0 ||
        (supinePct == 0 &&
            sidePct == 0 &&
            pronePct == 0 &&
            otherPosturePct == 0)) {
      return "ยังไม่มีข้อมูล";
    }
    if (supinePct >= sidePct &&
        supinePct >= pronePct &&
        supinePct >= otherPosturePct) {
      return "นอนหงาย $supinePct%";
    }
    if (sidePct >= pronePct && sidePct >= otherPosturePct) {
      return "ตะแคง $sidePct%";
    }
    if (pronePct >= otherPosturePct) {
      return "นอนคว่ำ $pronePct%";
    }
    return "อื่นๆ $otherPosturePct%";
  }

  String get postureBreakdownSub {
    if (totalSamples == 0) return "ยังไม่พบข้อมูลท่านอน";
    return "หงาย $supinePct% • ตะแคง $sidePct% • คว่ำ $pronePct%";
  }
}

/// Manages real Movesense PSG chest-strap recording, 1-Hz telemetry buffers,
/// crash-safe overnight CSV file streaming, Android Foreground Service + WakeLock,
/// real-time Lead-off warning, Signal Quality %, scientific sleep analytics,
/// historical CSV viewer, STOP-BANG questionnaire, and Sleep Diary.
class SleepSessionModel extends ChangeNotifier {
  bool _isRecording = false;
  DateTime? _recordingStart;
  Duration _elapsed = Duration.zero;
  String _currentPatientId = "";
  String _defaultPatientId = "";
  Timer? _tickTimer;
  DeviceModel? _activeDeviceModel;
  VoidCallback? onRecordingStateChanged;
  VoidCallback? onRecordingStopped;

  final bool _demoRingEnabled = false;

  // Overnight 8-hour battery-saver ECG mode
  bool _batterySaverEcgMode = true;
  bool _ecgSnapshotCaptured = false;
  bool _ecgSnapshotWrittenToCsv = false;
  List<double> _capturedEcgSnapshot = <double>[];

  // Offline CSV streaming state
  final SleepCsvWriter _csvWriter = SleepCsvWriter();
  bool _isOpeningCsv = false;
  final List<Map<String, dynamic>> _pendingCsvRows = <Map<String, dynamic>>[];
  Future<void>? _pendingCloseFuture;
  String? _activeCsvPath;
  String? _activeCsvFileName;
  int _csvRowsWritten = 0;

  // Android background keep-alive & Lead-off detection state
  bool _isForegroundServiceActive = false;
  bool _isIgnoringBatteryOptimizations = true;
  int _reconnectCount = 0;
  bool _isBleTemporarilyDisconnected = false;
  int _consecutiveMissingHrSec = 0;
  int _totalLeadOffSec = 0;
  bool _isLeadOffWarning = false;
  bool _leadOffHapticFired = false;

  // Full 1-Hz telemetry buffer for current session analytics
  final List<TelemetrySample> _sessionSamples = <TelemetrySample>[];

  // Saved CSV recordings & loading state
  List<SavedCsvRecording> _savedRecordings = <SavedCsvRecording>[];
  bool _isLoadingHistoryCsv = false;

  // STOP-BANG & Sleep Diary persistent data
  StopBangAssessment? _stopBangAssessment;
  List<SleepDiaryEntry> _diaryEntries = <SleepDiaryEntry>[];

  // Rolling 1-Hz history buffers for live phone charts
  final List<double> _hrHistory = <double>[];
  final List<double> _accMagHistory = <double>[];
  final List<int> _rrHistory = <int>[];
  int _lastRrSample = 0;

  // Real session accumulators
  double _hrSum = 0;
  int _hrCount = 0;
  double _hrMin = 999;
  double _hrMax = 0;
  double _rrSum = 0;
  int _rrCount = 0;
  double _tempSum = 0;
  int _tempCount = 0;
  int _supineCount = 0;
  int _sideCount = 0;
  int _proneCount = 0;
  int _otherPostureCount = 0;
  int _totalTicks = 0;

  SleepSessionSummary? _lastSummary;

  SleepSessionModel() {
    _initAsync();
  }

  Future<void> _initAsync() async {
    await refreshBatteryOptimizationStatus();
    await _loadDiaryStore();
    await refreshSavedRecordings(autoLoadLatestIfEmpty: true);
  }

  bool get isRecording => _isRecording;
  Duration get elapsed => _elapsed;
  String get currentPatientId => _currentPatientId;
  String get defaultPatientId => _defaultPatientId;
  bool get demoRingEnabled => _demoRingEnabled;
  bool get batterySaverEcgMode => _batterySaverEcgMode;
  bool get ecgSnapshotCaptured => _ecgSnapshotCaptured;
  String? get activeCsvPath => _activeCsvPath;
  String? get activeCsvFileName => _activeCsvFileName;
  int get csvRowsWritten => _csvRowsWritten;
  bool get isForegroundServiceActive => _isForegroundServiceActive;
  bool get isIgnoringBatteryOptimizations => _isIgnoringBatteryOptimizations;
  int get reconnectCount => _reconnectCount;
  bool get isBleTemporarilyDisconnected => _isBleTemporarilyDisconnected;
  bool get isLeadOffWarning => _isLeadOffWarning;
  int get consecutiveMissingHrSec => _consecutiveMissingHrSec;
  int get totalLeadOffSec => _totalLeadOffSec;
  bool get isLoadingHistoryCsv => _isLoadingHistoryCsv;
  List<SavedCsvRecording> get savedRecordings =>
      List.unmodifiable(_savedRecordings);
  StopBangAssessment? get stopBangAssessment => _stopBangAssessment;
  List<SleepDiaryEntry> get diaryEntries => List.unmodifiable(_diaryEntries);
  List<double> get hrHistory => List.unmodifiable(_hrHistory);
  List<double> get accMagHistory => List.unmodifiable(_accMagHistory);
  SleepSessionSummary? get lastSummary => _lastSummary;

  double? get liveHrvRmssd => SleepAnalyticsEngine.computeRmssd(_rrHistory);

  double get liveSignalQualityPct {
    if (_totalTicks <= 0) return 100.0;
    final double valid = ((_hrCount / _totalTicks) * 100.0).clamp(0.0, 100.0);
    return double.parse(valid.toStringAsFixed(1));
  }

  void setDefaultPatientId(String value) {
    _defaultPatientId = value.trim();
    notifyListeners();
  }

  void setBatterySaverEcgMode(bool value) {
    if (_batterySaverEcgMode == value) return;
    _batterySaverEcgMode = value;
    notifyListeners();
  }

  Future<void> _loadDiaryStore() async {
    final data = await SleepDiaryStorage.load();
    _stopBangAssessment = data.stopBang;
    _diaryEntries = List<SleepDiaryEntry>.from(data.entries);
    notifyListeners();
  }

  Future<void> saveStopBang(StopBangAssessment assessment) async {
    _stopBangAssessment = assessment;
    notifyListeners();
    await SleepDiaryStorage.save(SleepDiaryStoreData(
      stopBang: _stopBangAssessment,
      entries: _diaryEntries,
    ));
  }

  Future<void> addSleepDiaryEntry(SleepDiaryEntry entry) async {
    _diaryEntries.insert(0, entry);
    notifyListeners();
    await SleepDiaryStorage.save(SleepDiaryStoreData(
      stopBang: _stopBangAssessment,
      entries: _diaryEntries,
    ));
  }

  Future<void> deleteSleepDiaryEntry(String id) async {
    _diaryEntries.removeWhere((e) => e.id == id);
    notifyListeners();
    await SleepDiaryStorage.save(SleepDiaryStoreData(
      stopBang: _stopBangAssessment,
      entries: _diaryEntries,
    ));
  }

  SleepDiaryEntry? diaryForCsv(String? fileName) {
    if (fileName == null || fileName.isEmpty) {
      return _diaryEntries.isNotEmpty ? _diaryEntries.first : null;
    }
    for (final e in _diaryEntries) {
      if (e.linkedCsvFileName == fileName) return e;
    }
    return null;
  }

  Future<void> refreshSavedRecordings({bool autoLoadLatestIfEmpty = false}) async {
    _savedRecordings = await SleepCsvWriter.listSavedRecordings();
    if (autoLoadLatestIfEmpty &&
        _lastSummary == null &&
        !_isRecording &&
        _savedRecordings.isNotEmpty) {
      await openSavedCsvAsSummary(_savedRecordings.first.filePath);
    } else {
      notifyListeners();
    }
  }

  /// Parses any saved on-device CSV recording and loads its complete charts,
  /// ECG snapshot, Signal Quality %, Respiratory Rate, Hypnogram & Positional analysis.
  Future<bool> openSavedCsvAsSummary(String filePath) async {
    if (_pendingCloseFuture != null) {
      await _pendingCloseFuture;
    }
    _isLoadingHistoryCsv = true;
    notifyListeners();

    try {
      final parsed = await SleepCsvWriter.parseCsvFile(filePath);
      if (parsed == null || parsed.samples.isEmpty) {
        _isLoadingHistoryCsv = false;
        notifyListeners();
        return false;
      }

      final analytics = SleepAnalyticsEngine.analyze(
        parsed.samples,
        ecgSnapshot: parsed.ecgSnapshot,
      );

      double hrSum = 0;
      int hrCnt = 0;
      double hrMin = 999;
      double hrMax = 0;
      double rrSum = 0;
      int rrCnt = 0;
      final List<int> rrAll = <int>[];
      double tempSum = 0;
      int tempCnt = 0;

      for (final s in parsed.samples) {
        if (s.hr != null && s.hr! > 0) {
          hrSum += s.hr!;
          hrCnt++;
          if (s.hr! < hrMin) hrMin = s.hr!;
          if (s.hr! > hrMax) hrMax = s.hr!;
        }
        if (s.rr != null && s.rr! >= 300 && s.rr! <= 2000) {
          rrSum += s.rr!;
          rrCnt++;
          rrAll.add(s.rr!);
        }
        if (s.tempC != null && s.tempC! > 10) {
          tempSum += s.tempC!;
          tempCnt++;
        }
      }

      final int supPct = analytics.supineMetrics.pct;
      final int sidePct = analytics.sideMetrics.pct;
      final int pronePct = analytics.proneMetrics.pct;
      final int otherPct = (100 - supPct - sidePct - pronePct).clamp(0, 100);

      _lastSummary = SleepSessionSummary(
        patientId: parsed.patientId,
        startTime: parsed.startTime,
        endTime: parsed.endTime,
        duration: parsed.duration,
        isDemo: false,
        isLoadedFromHistory: true,
        hasSpo2Data: false,
        ahi: null,
        apneaEvents: null,
        hypopneaEvents: null,
        odi3: null,
        odi4: null,
        minSpo2: null,
        avgSpo2: null,
        timeBelow90Pct: null,
        avgHr: hrCnt > 0 ? hrSum / hrCnt : 0.0,
        minHr: hrCnt > 0 ? hrMin : 0.0,
        maxHr: hrCnt > 0 ? hrMax : 0.0,
        avgRrMs: rrCnt > 0 ? rrSum / rrCnt : null,
        hrvRmssd: SleepAnalyticsEngine.computeRmssd(rrAll),
        avgTempC: tempCnt > 0 ? tempSum / tempCnt : null,
        supinePct: supPct,
        sidePct: sidePct,
        pronePct: pronePct,
        otherPosturePct: otherPct,
        totalSamples: parsed.samples.length,
        csvFilePath: parsed.filePath,
        csvFileName: parsed.fileName,
        csvRowsWritten: parsed.samples.length,
        reconnectCount: 0,
        analytics: analytics,
      );

      _isLoadingHistoryCsv = false;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('openSavedCsvAsSummary error: $e');
      _isLoadingHistoryCsv = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> refreshBatteryOptimizationStatus() async {
    _isIgnoringBatteryOptimizations =
        await OvernightPlatform.isIgnoringBatteryOptimizations();
    notifyListeners();
  }

  Future<bool> requestIgnoreBatteryOptimizations() async {
    final ok = await OvernightPlatform.requestIgnoreBatteryOptimizations();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    await refreshBatteryOptimizationStatus();
    return ok;
  }

  Future<bool> shareCsvFile(String path, {String? subject}) async {
    if (_pendingCloseFuture != null) {
      await _pendingCloseFuture;
    }
    return OvernightPlatform.shareCsvFile(path, subject: subject);
  }

  Future<String?> saveCsvToDownloads(String path, {String? fileName}) async {
    if (_pendingCloseFuture != null) {
      await _pendingCloseFuture;
    }
    return OvernightPlatform.saveCopyToDownloads(path, fileName: fileName);
  }

  Future<bool> deleteSavedRecording(String path) async {
    final ok = await SleepCsvWriter.deleteRecording(path);
    if (ok) {
      if (_lastSummary?.csvFilePath == path) {
        _lastSummary = null;
      }
      await refreshSavedRecordings();
    }
    return ok;
  }

  Map<String, dynamic> toSyncJson() {
    return {
      "isRecording": _isRecording,
      "elapsedSeconds": _elapsed.inSeconds,
      "patientId": _currentPatientId,
      "sampleCount": _totalTicks,
      "csvFileName": _activeCsvFileName ?? "",
      "csvRowsWritten": _csvRowsWritten,
      "foregroundActive": _isForegroundServiceActive,
      "leadOffWarning": _isLeadOffWarning,
      "signalQualityPct": liveSignalQualityPct,
    };
  }

  void clearLastSummary() {
    _lastSummary = null;
    notifyListeners();
  }

  void startRecording(
    DeviceModel? deviceModel, {
    String patientId = "",
    bool subscribeAllIfNone = true,
  }) {
    if (_isRecording) return;
    _activeDeviceModel = deviceModel;
    _isRecording = true;
    final String resolvedPid = patientId.trim().isNotEmpty
        ? patientId.trim()
        : (_defaultPatientId.isNotEmpty ? _defaultPatientId : "Sleep-8h");
    _currentPatientId = resolvedPid;
    _recordingStart = DateTime.now();
    _elapsed = Duration.zero;

    _hrHistory.clear();
    _accMagHistory.clear();
    _rrHistory.clear();
    _sessionSamples.clear();
    _lastRrSample = 0;
    _hrSum = 0;
    _hrCount = 0;
    _hrMin = 999;
    _hrMax = 0;
    _rrSum = 0;
    _rrCount = 0;
    _tempSum = 0;
    _tempCount = 0;
    _supineCount = 0;
    _sideCount = 0;
    _proneCount = 0;
    _otherPostureCount = 0;
    _totalTicks = 0;

    _ecgSnapshotCaptured = false;
    _ecgSnapshotWrittenToCsv = false;
    _capturedEcgSnapshot = <double>[];
    _activeCsvPath = null;
    _activeCsvFileName = null;
    _csvRowsWritten = 0;
    _pendingCsvRows.clear();
    _reconnectCount = 0;
    _isBleTemporarilyDisconnected = false;
    _consecutiveMissingHrSec = 0;
    _totalLeadOffSec = 0;
    _isLeadOffWarning = false;
    _leadOffHapticFired = false;

    if (deviceModel != null && subscribeAllIfNone) {
      final bool anyActive = deviceModel.hrSubscribed ||
          deviceModel.ecgSubscribed ||
          deviceModel.accelerometerSubscribed;
      if (!anyActive) {
        deviceModel.subscribeToHr();
        deviceModel.subscribeToEcg();
        deviceModel.subscribeToAccelerometer();
      }
      deviceModel.getBatteryLevel();
      deviceModel.getTemperature();
    }

    _startOvernightInfraAsync(resolvedPid, _recordingStart!);

    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _onTick();
    });
    onRecordingStateChanged?.call();
    notifyListeners();
  }

  Future<void> _startOvernightInfraAsync(
    String patientId,
    DateTime startTime,
  ) async {
    _isOpeningCsv = true;
    if (_pendingCloseFuture != null) {
      await _pendingCloseFuture;
    }

    final bool fgsOk = await OvernightPlatform.startForegroundService(
      title: 'SomnoSense AI กำลังบันทึกการนอน ($patientId)',
      text: 'บันทึก CSV 1 Hz ลงเครื่องอัตโนมัติ • ปิดหน้าจอได้',
    );
    _isForegroundServiceActive = fgsOk;

    final String? path = await _csvWriter.open(
      patientId: patientId,
      startTime: startTime,
    );
    _isOpeningCsv = false;

    if (path != null) {
      _activeCsvPath = path;
      _activeCsvFileName = _csvWriter.fileName;
      for (final row in _pendingCsvRows) {
        _csvWriter.appendRow(
          tSec: row['tSec'] as int,
          now: row['now'] as DateTime,
          hrBpm: row['hrBpm'] as double?,
          rrMs: row['rrMs'] as int?,
          accX: row['accX'] as double?,
          accY: row['accY'] as double?,
          accZ: row['accZ'] as double?,
          accMag: row['accMag'] as double?,
          posture: row['posture'] as String,
          tempC: row['tempC'] as double?,
          ecgSnapshot: row['ecgSnapshot'] as List<double>?,
        );
      }
      _pendingCsvRows.clear();
      _csvRowsWritten = _csvWriter.rowsWritten;
    } else {
      _pendingCsvRows.clear();
    }
    notifyListeners();
  }

  void attachDeviceIfRecording(DeviceModel? deviceModel) {
    if (!_isRecording || deviceModel == null) return;
    if (_activeDeviceModel != deviceModel) {
      _activeDeviceModel = deviceModel;
      _isBleTemporarilyDisconnected = false;
      final bool anyActive = deviceModel.hrSubscribed ||
          deviceModel.ecgSubscribed ||
          deviceModel.accelerometerSubscribed;
      if (!anyActive) {
        deviceModel.subscribeToHr();
        deviceModel.subscribeToAccelerometer();
        if (!_batterySaverEcgMode || !_ecgSnapshotCaptured) {
          deviceModel.subscribeToEcg();
        }
        deviceModel.getBatteryLevel();
        deviceModel.getTemperature();
      }
    }
  }

  void detachDeviceWhileRecording() {
    if (!_isRecording) return;
    _activeDeviceModel = null;
    _isBleTemporarilyDisconnected = true;
    OvernightPlatform.updateForegroundNotification(
      title: 'SomnoSense AI • กำลังเชื่อมต่อ Movesense ใหม่...',
      text:
          'บันทึกไปแล้ว ${formatDuration(_elapsed)} ($_csvRowsWritten แถว CSV) • กำลังค้นหาสายรัดอกอัตโนมัติ',
    );
    notifyListeners();
  }

  void onReconnectedDevice(DeviceModel deviceModel) {
    if (!_isRecording) return;
    _activeDeviceModel = deviceModel;
    _isBleTemporarilyDisconnected = false;
    _reconnectCount++;

    if (!deviceModel.hrSubscribed) {
      deviceModel.subscribeToHr();
    }
    if (!deviceModel.accelerometerSubscribed) {
      deviceModel.subscribeToAccelerometer();
    }
    if ((!_batterySaverEcgMode || !_ecgSnapshotCaptured) &&
        !deviceModel.ecgSubscribed) {
      deviceModel.subscribeToEcg();
    }
    deviceModel.getBatteryLevel();
    deviceModel.getTemperature();

    OvernightPlatform.updateForegroundNotification(
      title: 'SomnoSense AI กำลังบันทึกการนอน ($_currentPatientId)',
      text:
          'เชื่อมต่อ Movesense กลับคืนแล้ว (ครั้งที่ $_reconnectCount) • ${formatDuration(_elapsed)}',
    );
    notifyListeners();
  }

  void _onTick() {
    if (!_isRecording || _recordingStart == null) return;
    final DateTime now = DateTime.now();
    _elapsed = now.difference(_recordingStart!);
    final int tSec = _elapsed.inSeconds;
    _totalTicks++;

    double? tickHr;
    int? tickRr;
    double? tickAccX;
    double? tickAccY;
    double? tickAccZ;
    double? tickAccMag;
    String tickPosture = '';
    double? tickTemp;
    List<double>? tickEcgSnapshot;

    final dev = _activeDeviceModel;
    if (dev != null) {
      if (dev.hrBpm > 0) {
        final double hr = dev.hrBpm;
        tickHr = hr;
        _hrHistory.add(hr);
        if (_hrHistory.length > 240) _hrHistory.removeAt(0);
        _hrSum += hr;
        _hrCount++;
        if (hr < _hrMin) _hrMin = hr;
        if (hr > _hrMax) _hrMax = hr;
      }

      if (dev.rrMs >= 300 && dev.rrMs <= 2000) {
        tickRr = dev.rrMs;
        if (dev.rrMs != _lastRrSample) {
          _lastRrSample = dev.rrMs;
          _rrHistory.add(dev.rrMs);
          if (_rrHistory.length > 600) _rrHistory.removeAt(0);
          _rrSum += dev.rrMs;
          _rrCount++;
        }
      }

      final double mag = math.sqrt(
        dev.accX * dev.accX + dev.accY * dev.accY + dev.accZ * dev.accZ,
      );
      if (mag > 0.1) {
        tickAccX = dev.accX;
        tickAccY = dev.accY;
        tickAccZ = dev.accZ;
        tickAccMag = mag;
        _accMagHistory.add(mag);
        if (_accMagHistory.length > 240) _accMagHistory.removeAt(0);
      }

      final String p = dev.posture;
      tickPosture = p;
      if (p.contains("หงาย")) {
        _supineCount++;
      } else if (p.contains("ตะแคง")) {
        _sideCount++;
      } else if (p.contains("คว่ำ")) {
        _proneCount++;
      } else if (p.isNotEmpty) {
        _otherPostureCount++;
      }

      tickTemp = dev.temperatureCelsius;
      if (tickTemp != null && tickTemp > 10) {
        _tempSum += tickTemp;
        _tempCount++;
      }

      // Capture real 250-sample ECG snapshot for the report
      if (!_ecgSnapshotCaptured &&
          dev.ecgSubscribed &&
          dev.ecgSamples.length >= 180 &&
          _totalTicks >= 6) {
        final int start = dev.ecgSamples.length > 250
            ? dev.ecgSamples.length - 250
            : 0;
        _capturedEcgSnapshot =
            List<double>.from(dev.ecgSamples.sublist(start));
        _ecgSnapshotCaptured = true;
        tickEcgSnapshot = _capturedEcgSnapshot;
        _ecgSnapshotWrittenToCsv = true;

        if (_batterySaverEcgMode) {
          dev.unsubscribeFromEcg();
        }
      } else if (_batterySaverEcgMode &&
          !_ecgSnapshotCaptured &&
          dev.ecgSubscribed &&
          _totalTicks >= 35) {
        if (dev.ecgSamples.length >= 40) {
          _capturedEcgSnapshot = List<double>.from(dev.ecgSamples);
          tickEcgSnapshot = _capturedEcgSnapshot;
          _ecgSnapshotWrittenToCsv = true;
        }
        _ecgSnapshotCaptured = true;
        dev.unsubscribeFromEcg();
      }

      // Poll temperature & battery every 5 minutes
      if (_totalTicks % 300 == 0) {
        dev.getTemperature();
        dev.getBatteryLevel();
      }
    } else if (_isBleTemporarilyDisconnected) {
      tickPosture = 'ขาดการเชื่อมต่อชั่วคราว';
    }

    // Lead-off / Missing HR detection (>= 10 consecutive seconds without valid HR)
    if (tickHr != null && tickHr > 0) {
      _consecutiveMissingHrSec = 0;
      _isLeadOffWarning = false;
      _leadOffHapticFired = false;
    } else if (_totalTicks >= 5) {
      _consecutiveMissingHrSec++;
      if (_consecutiveMissingHrSec >= 10) {
        _isLeadOffWarning = true;
        _totalLeadOffSec++;
        if (!_leadOffHapticFired) {
          _leadOffHapticFired = true;
          HapticFeedback.heavyImpact();
          if (_isForegroundServiceActive) {
            OvernightPlatform.updateForegroundNotification(
              title: '⚠ เตือน: ไม่พบสัญญาณ HR / สายรัดอกหลุด',
              text:
                  'ตรวจสอบสายรัดอก Movesense ให้แนบผิวสนิท • บันทึกแล้ว ${formatDuration(_elapsed)}',
            );
          }
        }
      }
    }

    final String tsStr =
        '${now.hour.toString().padLeft(2, '0')}:'
        '${now.minute.toString().padLeft(2, '0')}:'
        '${now.second.toString().padLeft(2, '0')}';

    // Store compact in-memory sample for instant morning analytics
    _sessionSamples.add(TelemetrySample(
      tSec: tSec,
      ts: tsStr,
      hr: tickHr,
      rr: tickRr,
      accX: tickAccX,
      accY: tickAccY,
      accZ: tickAccZ,
      accMag: tickAccMag,
      posture: tickPosture,
      tempC: tickTemp,
      recordedAt: now,
    ));

    // Write 1-Hz row to crash-safe CSV file
    if (_csvWriter.isOpen) {
      _csvWriter.appendRow(
        tSec: tSec,
        now: now,
        hrBpm: tickHr,
        rrMs: tickRr,
        accX: tickAccX,
        accY: tickAccY,
        accZ: tickAccZ,
        accMag: tickAccMag,
        posture: tickPosture,
        tempC: tickTemp,
        ecgSnapshot: tickEcgSnapshot,
      );
      _csvRowsWritten = _csvWriter.rowsWritten;
    } else if (_isOpeningCsv && _pendingCsvRows.length < 30) {
      _pendingCsvRows.add({
        'tSec': tSec,
        'now': now,
        'hrBpm': tickHr,
        'rrMs': tickRr,
        'accX': tickAccX,
        'accY': tickAccY,
        'accZ': tickAccZ,
        'accMag': tickAccMag,
        'posture': tickPosture,
        'tempC': tickTemp,
        'ecgSnapshot': tickEcgSnapshot,
      });
    }

    // Update persistent Android notification every 15 seconds
    if (_isForegroundServiceActive && _totalTicks % 15 == 0) {
      final String hrPart =
          (tickHr != null && tickHr > 0) ? 'HR ${tickHr.round()} bpm' : '⚠ ไม่พบ HR';
      final String blePart = _isBleTemporarilyDisconnected
          ? 'กำลังเชื่อม Movesense ใหม่...'
          : hrPart;
      OvernightPlatform.updateForegroundNotification(
        title: _isLeadOffWarning
            ? '⚠ เตือนสายรัดอกหลุด (${formatDuration(_elapsed)})'
            : 'SomnoSense AI กำลังบันทึก (${formatDuration(_elapsed)})',
        text: '$blePart • คุณภาพ $liveSignalQualityPct% • CSV $_csvRowsWritten แถว',
      );
    }

    notifyListeners();
  }

  SleepSessionSummary stopRecording() {
    _tickTimer?.cancel();
    _tickTimer = null;
    final DateTime endTime = DateTime.now();
    final DateTime startTime = _recordingStart ?? endTime.subtract(_elapsed);
    final Duration finalDuration = endTime.difference(startTime);

    final DeviceModel? closingDev = _activeDeviceModel;
    if (!_ecgSnapshotWrittenToCsv &&
        closingDev != null &&
        closingDev.ecgSamples.length >= 20 &&
        _csvWriter.isOpen) {
      final int start = closingDev.ecgSamples.length > 250
          ? closingDev.ecgSamples.length - 250
          : 0;
      _capturedEcgSnapshot =
          List<double>.from(closingDev.ecgSamples.sublist(start));
      _csvWriter.appendRow(
        tSec: finalDuration.inSeconds,
        now: endTime,
        hrBpm: closingDev.hrBpm > 0 ? closingDev.hrBpm : null,
        rrMs: closingDev.rrMs > 0 ? closingDev.rrMs : null,
        posture: closingDev.posture,
        tempC: closingDev.temperatureCelsius,
        ecgSnapshot: _capturedEcgSnapshot,
      );
      _csvRowsWritten = _csvWriter.rowsWritten;
      _ecgSnapshotWrittenToCsv = true;
    }

    final String? savedPath = _activeCsvPath ?? _csvWriter.filePath;
    final String? savedName = _activeCsvFileName ?? _csvWriter.fileName;
    final int savedRows = _csvRowsWritten;
    final int reconnects = _reconnectCount;

    _isRecording = false;
    _activeDeviceModel = null;
    _isBleTemporarilyDisconnected = false;
    _isLeadOffWarning = false;
    _consecutiveMissingHrSec = 0;

    final SleepAnalyticsResult analytics = SleepAnalyticsEngine.analyze(
      _sessionSamples,
      ecgSnapshot: _capturedEcgSnapshot,
    );

    final int postureTotal =
        _supineCount + _sideCount + _proneCount + _otherPostureCount;
    int supPct = 0;
    int sidePct = 0;
    int pronePct = 0;
    int otherPct = 0;
    if (postureTotal > 0) {
      supPct = ((_supineCount / postureTotal) * 100).round();
      sidePct = ((_sideCount / postureTotal) * 100).round();
      pronePct = ((_proneCount / postureTotal) * 100).round();
      otherPct = (100 - supPct - sidePct - pronePct).clamp(0, 100);
    }

    final double avgHr = _hrCount > 0 ? (_hrSum / _hrCount) : 0.0;
    final double? avgRr = _rrCount > 0 ? (_rrSum / _rrCount) : null;
    final double? hrv = SleepAnalyticsEngine.computeRmssd(_rrHistory);
    final double? avgTemp = _tempCount > 0 ? (_tempSum / _tempCount) : null;

    _lastSummary = SleepSessionSummary(
      patientId: _currentPatientId,
      startTime: startTime,
      endTime: endTime,
      duration: finalDuration,
      isDemo: false,
      isLoadedFromHistory: false,
      hasSpo2Data: false,
      ahi: null,
      apneaEvents: null,
      hypopneaEvents: null,
      odi3: null,
      odi4: null,
      minSpo2: null,
      avgSpo2: null,
      timeBelow90Pct: null,
      avgHr: avgHr,
      minHr: _hrCount > 0 ? _hrMin : 0,
      maxHr: _hrCount > 0 ? _hrMax : 0,
      avgRrMs: avgRr,
      hrvRmssd: hrv,
      avgTempC: avgTemp,
      supinePct: supPct,
      sidePct: sidePct,
      pronePct: pronePct,
      otherPosturePct: otherPct,
      totalSamples: _totalTicks,
      csvFilePath: savedPath,
      csvFileName: savedName,
      csvRowsWritten: savedRows,
      reconnectCount: reconnects,
      analytics: analytics,
    );

    _pendingCloseFuture = _finalizeRecordingAsync();

    onRecordingStopped?.call();
    onRecordingStateChanged?.call();
    notifyListeners();
    return _lastSummary!;
  }

  Future<void> _finalizeRecordingAsync() async {
    try {
      await _csvWriter.close();
      await OvernightPlatform.stopForegroundService();
      _isForegroundServiceActive = false;
      await refreshSavedRecordings();
    } catch (e) {
      debugPrint('_finalizeRecordingAsync error: $e');
    } finally {
      _pendingCloseFuture = null;
      notifyListeners();
    }
  }

  String formatDuration(Duration d) {
    final String h = d.inHours.toString().padLeft(2, '0');
    final String m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final String s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return "$h:$m:$s";
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _csvWriter.close();
    OvernightPlatform.stopForegroundService();
    super.dispose();
  }
}
