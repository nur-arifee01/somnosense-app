import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:mdsflutter_example/overnight_platform.dart';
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

  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    final double kb = sizeBytes / 1024.0;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
    return '${(kb / 1024.0).toStringAsFixed(2)} MB';
  }

  String get approxDurationLabel {
    if (rowCount <= 0) return '00:00';
    final int h = rowCount ~/ 3600;
    final int m = (rowCount % 3600) ~/ 60;
    final int s = rowCount % 60;
    if (h > 0) {
      return '${h} ชม. ${m.toString().padLeft(2, '0')} น.';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')} น.';
  }
}

/// Crash-safe streaming 1-Hz CSV writer for overnight 8+ hour Movesense recordings.
/// Writes UTF-8 with BOM so both Microsoft Excel (Thai text) and SomnoSense Web Dashboard
/// import the file cleanly.
class SleepCsvWriter {
  static const String csvHeader =
      't_sec,timestamp,hr_bpm,rr_ms,accX,accY,accZ,accMag,posture,temp_c,recorded_at,ecg_snapshot';

  File? _file;
  IOSink? _sink;
  int _rowsWritten = 0;
  int _rowsSinceFlush = 0;
  bool _isOpen = false;
  Future<void>? _pendingFlush;

  String? get filePath => _file?.path;
  String? get fileName =>
      _file?.uri.pathSegments.isNotEmpty == true ? _file!.uri.pathSegments.last : null;
  int get rowsWritten => _rowsWritten;
  bool get isOpen => _isOpen;

  static Future<Directory> _resolveDir() async {
    final String? nativeDir = await OvernightPlatform.getRecordingsDir();
    if (nativeDir != null && nativeDir.isNotEmpty) {
      final d = Directory(nativeDir);
      if (!await d.exists()) {
        await d.create(recursive: true);
      }
      return d;
    }
    final fallback = Directory('${Directory.systemTemp.path}/somnosense_sleep_csv');
    if (!await fallback.exists()) {
      await fallback.create(recursive: true);
    }
    return fallback;
  }

  static String _sanitizeTag(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    if (cleaned.isEmpty) return 'sleep';
    return cleaned.length > 24 ? cleaned.substring(0, 24) : cleaned;
  }

  static String _escapeCsv(String val) {
    if (val.contains(',') || val.contains('"') || val.contains('\n')) {
      return '"${val.replaceAll('"', '""')}"';
    }
    return val;
  }

  Future<String?> open({required String patientId, DateTime? startTime}) async {
    await close();
    try {
      final dir = await _resolveDir();
      final now = startTime ?? DateTime.now();
      final String stamp =
          '${now.year.toString().padLeft(4, '0')}'
          '${now.month.toString().padLeft(2, '0')}'
          '${now.day.toString().padLeft(2, '0')}_'
          '${now.hour.toString().padLeft(2, '0')}'
          '${now.minute.toString().padLeft(2, '0')}'
          '${now.second.toString().padLeft(2, '0')}';
      final String tag = _sanitizeTag(patientId);
      final String name = 'somnosense_${tag}_$stamp.csv';

      final file = File('${dir.path}${Platform.pathSeparator}$name');
      final sink = file.openWrite(mode: FileMode.writeOnly, encoding: utf8);
      // UTF-8 BOM for clean Thai posture rendering in Excel + standard CSV header
      sink.write('\uFEFF$csvHeader\n');
      await sink.flush();

      _file = file;
      _sink = sink;
      _rowsWritten = 0;
      _rowsSinceFlush = 0;
      _isOpen = true;
      return file.path;
    } catch (e) {
      debugPrint('SleepCsvWriter.open error: $e');
      _isOpen = false;
      return null;
    }
  }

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
  }) {
    if (!_isOpen || _sink == null) return;

    final String ts =
        '${now.hour.toString().padLeft(2, '0')}:'
        '${now.minute.toString().padLeft(2, '0')}:'
        '${now.second.toString().padLeft(2, '0')}';
    final String iso = now.toIso8601String().split('.').first;
    final String hrStr =
        (hrBpm != null && hrBpm > 0) ? hrBpm.toStringAsFixed(1) : '';
    final String rrStr = (rrMs != null && rrMs > 0) ? rrMs.toString() : '';
    final String axStr = accX != null ? accX.toStringAsFixed(3) : '';
    final String ayStr = accY != null ? accY.toStringAsFixed(3) : '';
    final String azStr = accZ != null ? accZ.toStringAsFixed(3) : '';
    final String magStr =
        (accMag != null && accMag > 0.01) ? accMag.toStringAsFixed(3) : '';
    final String tempStr =
        (tempC != null && tempC > 10) ? tempC.toStringAsFixed(1) : '';
    final String ecgStr = (ecgSnapshot != null && ecgSnapshot.isNotEmpty)
        ? ecgSnapshot.map((v) => v.toStringAsFixed(1)).join(';')
        : '';

    final String line =
        '$tSec,$ts,$hrStr,$rrStr,$axStr,$ayStr,$azStr,$magStr,'
        '${_escapeCsv(posture)},$tempStr,$iso,$ecgStr\n';

    try {
      _sink!.write(line);
      _rowsWritten++;
      _rowsSinceFlush++;
      // Flush to flash every 10 seconds so even an overnight phone crash keeps almost all data
      if (_rowsSinceFlush >= 10 && _pendingFlush == null) {
        _rowsSinceFlush = 0;
        _pendingFlush = _sink!.flush().catchError((_) {}).whenComplete(() {
          _pendingFlush = null;
        });
      }
    } catch (e) {
      debugPrint('SleepCsvWriter.appendRow error: $e');
    }
  }

  Future<String?> close() async {
    final String? path = _file?.path;
    _isOpen = false;
    final sink = _sink;
    _sink = null;
    if (sink != null) {
      try {
        if (_pendingFlush != null) {
          await _pendingFlush;
        }
        await sink.flush();
        await sink.close();
      } catch (e) {
        debugPrint('SleepCsvWriter.close error: $e');
      }
    }
    return path;
  }

  static Future<List<SavedCsvRecording>> listSavedRecordings() async {
    try {
      final dir = await _resolveDir();
      if (!await dir.exists()) return const <SavedCsvRecording>[];

      final List<File> csvFiles = <File>[];
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is File && entity.path.toLowerCase().endsWith('.csv')) {
          csvFiles.add(entity);
        }
      }

      final List<SavedCsvRecording> results = <SavedCsvRecording>[];
      for (final f in csvFiles) {
        try {
          final stat = await f.stat();
          final int lineCount = await _countDataRows(f);
          final name = f.uri.pathSegments.isNotEmpty
              ? f.uri.pathSegments.last
              : f.path.split(Platform.pathSeparator).last;
          results.add(SavedCsvRecording(
            fileName: name,
            filePath: f.path,
            sizeBytes: stat.size,
            modifiedAt: stat.modified,
            rowCount: lineCount,
          ));
        } catch (_) {}
      }

      results.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
      return results;
    } catch (e) {
      debugPrint('listSavedRecordings error: $e');
      return const <SavedCsvRecording>[];
    }
  }

  static Future<int> _countDataRows(File f) async {
    int newlines = 0;
    try {
      await for (final chunk in f.openRead()) {
        for (int i = 0; i < chunk.length; i++) {
          if (chunk[i] == 10) newlines++;
        }
      }
    } catch (_) {
      return 0;
    }
    // Subtract 1 for the CSV header row
    return newlines > 1 ? newlines - 1 : 0;
  }

  static Future<bool> deleteRecording(String path) async {
    try {
      final f = File(path);
      if (await f.exists()) {
        await f.delete();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('deleteRecording error: $e');
      return false;
    }
  }

  static List<String> _splitCsvLine(String line) {
    final List<String> out = <String>[];
    final StringBuffer cur = StringBuffer();
    bool inQuotes = false;
    for (int i = 0; i < line.length; i++) {
      final String ch = line[i];
      if (ch == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          cur.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (ch == ',' && !inQuotes) {
        out.add(cur.toString().trim());
        cur.clear();
      } else {
        cur.write(ch);
      }
    }
    out.add(cur.toString().trim());
    return out;
  }

  static Future<ParsedCsvFile?> parseCsvFile(String path) async {
    try {
      final file = File(path);
      if (!await file.exists()) return null;
      final stat = await file.stat();
      final String name = file.uri.pathSegments.isNotEmpty
          ? file.uri.pathSegments.last
          : path.split(Platform.pathSeparator).last;

      // Extract patient ID from filename pattern: somnosense_<tag>_YYYYMMDD_HHMMSS.csv
      String patientId = name.replaceAll(RegExp(r'\.csv$', caseSensitive: false), '');
      final match = RegExp(r'^somnosense_(.+)_\d{8}_\d{6}$').firstMatch(patientId);
      if (match != null && match.group(1) != null) {
        patientId = match.group(1)!;
      }

      final List<TelemetrySample> samples = <TelemetrySample>[];
      List<double> ecgSnapshot = <double>[];
      DateTime? firstRecorded;
      DateTime? lastRecorded;

      List<String>? headers;
      Map<String, int> colIdx = <String, int>{};

      int idxOf(List<String> keys) {
        for (final k in keys) {
          if (colIdx.containsKey(k)) return colIdx[k]!;
        }
        return -1;
      }

      double? parseD(List<String> cols, int idx) {
        if (idx < 0 || idx >= cols.length) return null;
        final s = cols[idx].trim();
        if (s.isEmpty || s == '-') return null;
        return double.tryParse(s);
      }

      int? parseI(List<String> cols, int idx) {
        final d = parseD(cols, idx);
        return d?.round();
      }

      int rowIdx = 0;
      await for (final rawLine in file
          .openRead()
          .transform(utf8.decoder)
          .transform(const LineSplitter())) {
        final String line = rawLine.replaceFirst('\uFEFF', '').trim();
        if (line.isEmpty) continue;
        if (headers == null) {
          headers = _splitCsvLine(line).map((h) => h.toLowerCase()).toList();
          for (int i = 0; i < headers.length; i++) {
            colIdx[headers[i]] = i;
          }
          continue;
        }

        final cols = _splitCsvLine(line);
        final int iT = idxOf(['t_sec', 't', 'elapsed', 'seconds']);
        final int iTs = idxOf(['timestamp', 'ts', 'time']);
        final int iHr = idxOf(['hr_bpm', 'hr', 'heart_rate', 'bpm']);
        final int iRr = idxOf(['rr_ms', 'rr', 'rr_interval']);
        final int iAx = idxOf(['accx', 'acc_x', 'x']);
        final int iAy = idxOf(['accy', 'acc_y', 'y']);
        final int iAz = idxOf(['accz', 'acc_z', 'z']);
        final int iMag = idxOf(['accmag', 'acc_mag', 'chest_acc']);
        final int iPost = idxOf(['posture', 'sleep_posture']);
        final int iTemp = idxOf(['temp_c', 'temp', 'temperature']);
        final int iRec = idxOf(['recorded_at']);
        final int iEcg = idxOf(['ecg_snapshot']);

        final int tSec = parseI(cols, iT) ?? rowIdx;
        final String ts = (iTs >= 0 && iTs < cols.length && cols[iTs].isNotEmpty)
            ? cols[iTs]
            : '${(rowIdx ~/ 3600).toString().padLeft(2, '0')}:${((rowIdx % 3600) ~/ 60).toString().padLeft(2, '0')}:${(rowIdx % 60).toString().padLeft(2, '0')}';
        final double? hr = parseD(cols, iHr);
        final int? rr = parseI(cols, iRr);
        final double? ax = parseD(cols, iAx);
        final double? ay = parseD(cols, iAy);
        final double? az = parseD(cols, iAz);
        double? mag = parseD(cols, iMag);
        if (mag == null && (ax != null || ay != null || az != null)) {
          final dx = ax ?? 0.0;
          final dy = ay ?? 0.0;
          final dz = az ?? 0.0;
          final double sq = dx * dx + dy * dy + dz * dz;
          mag = sq > 0 ? double.parse(math.sqrt(sq).toStringAsFixed(3)) : null;
        }
        final String posture = (iPost >= 0 && iPost < cols.length) ? cols[iPost] : '';
        final double? tempC = parseD(cols, iTemp);

        DateTime? recDt;
        if (iRec >= 0 && iRec < cols.length && cols[iRec].isNotEmpty) {
          recDt = DateTime.tryParse(cols[iRec]);
          if (recDt != null) {
            firstRecorded ??= recDt;
            lastRecorded = recDt;
          }
        }

        if (iEcg >= 0 && iEcg < cols.length && cols[iEcg].isNotEmpty) {
          final parsed = cols[iEcg]
              .split(RegExp(r'[;| ]+'))
              .map((tok) => double.tryParse(tok.trim()))
              .whereType<double>()
              .toList();
          if (parsed.length >= 20) {
            ecgSnapshot = parsed.length > 250
                ? parsed.sublist(parsed.length - 250)
                : parsed;
          }
        }

        samples.add(TelemetrySample(
          tSec: tSec,
          ts: ts,
          hr: (hr != null && hr > 0) ? hr : null,
          rr: (rr != null && rr > 0) ? rr : null,
          accX: ax,
          accY: ay,
          accZ: az,
          accMag: (mag != null && mag > 0.01) ? mag : null,
          posture: posture,
          tempC: (tempC != null && tempC > 10) ? tempC : null,
          recordedAt: recDt,
        ));
        rowIdx++;
      }

      if (samples.isEmpty) return null;

      final int durSec = samples.length > 1
          ? (samples.last.tSec - samples.first.tSec).abs()
          : samples.length;
      final Duration duration =
          Duration(seconds: durSec > samples.length ? durSec : samples.length);
      final DateTime endTime = lastRecorded ?? stat.modified;
      final DateTime startTime = firstRecorded ?? endTime.subtract(duration);

      return ParsedCsvFile(
        filePath: path,
        fileName: name,
        patientId: patientId,
        startTime: startTime,
        endTime: endTime,
        duration: duration,
        samples: samples,
        ecgSnapshot: ecgSnapshot,
      );
    } catch (e) {
      debugPrint('parseCsvFile error: $e');
      return null;
    }
  }
}
