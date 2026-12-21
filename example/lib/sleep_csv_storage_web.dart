import 'package:mdsflutter_example/sleep_analytics.dart';

class ParsedCsvFile {
  final String filePath;
  final String fileName;
  final String patientId;
  final DateTime startTime;
  final DateTime endTime;
  final Duration duration;
  final List<TelemetrySample> samples;
  final List<double> ecgSnapshot;

  const ParsedCsvFile({
    required this.filePath,
    required this.fileName,
    required this.patientId,
    required this.startTime,
    required this.endTime,
    required this.duration,
    required this.samples,
    required this.ecgSnapshot,
  });
}

class SavedCsvRecording {
  final String fileName;
  final String filePath;
  final int sizeBytes;
  final DateTime modifiedAt;
  final int rowCount;

  const SavedCsvRecording({
    required this.fileName,
    required this.filePath,
    required this.sizeBytes,
    required this.modifiedAt,
    required this.rowCount,
  });

  String get formattedSize => '$sizeBytes B';
  String get approxDurationLabel => '00:00';
}

/// Web stub (local file streaming is only available on mobile/IO builds).
class SleepCsvWriter {
  String? get filePath => null;
  String? get fileName => null;
  int get rowsWritten => 0;
  bool get isOpen => false;

  Future<String?> open({required String patientId, DateTime? startTime}) async =>
      null;

  void appendRow({
    required int tSec,
    required DateTime now,
    double? hrBpm,
    int? rrMs,
    double? accX,
    double? accY,
    double? accZ,
    double? accMag,
    String posture = '',
    double? tempC,
    List<double>? ecgSnapshot,
  }) {}

  Future<String?> close() async => null;

  static Future<List<SavedCsvRecording>> listSavedRecordings() async =>
      const <SavedCsvRecording>[];

  static Future<bool> deleteRecording(String path) async => false;

  static Future<ParsedCsvFile?> parseCsvFile(String path) async => null;
}
