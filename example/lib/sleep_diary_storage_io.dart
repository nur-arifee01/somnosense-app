import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:mdsflutter_example/overnight_platform.dart';

/// Validated 8-item STOP-BANG Obstructive Sleep Apnea (OSA) screening assessment.
class StopBangAssessment {
  final bool snoring;
  final bool tired;
  final bool observed;
  final bool pressure;
  final bool bmiOver35;
  final bool ageOver50;
  final bool neckOver40;
  final bool maleGender;
  final DateTime updatedAt;

  const StopBangAssessment({
    this.snoring = false,
    this.tired = false,
    this.observed = false,
    this.pressure = false,
    this.bmiOver35 = false,
    this.ageOver50 = false,
    this.neckOver40 = false,
    this.maleGender = false,
    required this.updatedAt,
  });

  int get score =>
      (snoring ? 1 : 0) +
      (tired ? 1 : 0) +
      (observed ? 1 : 0) +
      (pressure ? 1 : 0) +
      (bmiOver35 ? 1 : 0) +
      (ageOver50 ? 1 : 0) +
      (neckOver40 ? 1 : 0) +
      (maleGender ? 1 : 0);

  String get riskLevel {
    final int s = score;
    if (s >= 5) return 'ความเสี่ยงสูง (High Risk OSA)';
    if (s >= 3) return 'ความเสี่ยงปานกลาง (Intermediate Risk)';
    return 'ความเสี่ยงต่ำ (Low Risk)';
  }

  String get riskCode {
    final int s = score;
    if (s >= 5) return 'high';
    if (s >= 3) return 'moderate';
    return 'low';
  }

  Map<String, dynamic> toJson() => {
        'snoring': snoring,
        'tired': tired,
        'observed': observed,
        'pressure': pressure,
        'bmiOver35': bmiOver35,
        'ageOver50': ageOver50,
        'neckOver40': neckOver40,
        'maleGender': maleGender,
        'updatedAt': updatedAt.toIso8601String(),
      };

  static StopBangAssessment fromJson(Map<String, dynamic> json) {
    return StopBangAssessment(
      snoring: json['snoring'] == true,
      tired: json['tired'] == true,
      observed: json['observed'] == true,
      pressure: json['pressure'] == true,
      bmiOver35: json['bmiOver35'] == true,
      ageOver50: json['ageOver50'] == true,
      neckOver40: json['neckOver40'] == true,
      maleGender: json['maleGender'] == true,
      updatedAt:
          DateTime.tryParse((json['updatedAt'] ?? '').toString()) ?? DateTime.now(),
    );
  }
}

/// Morning Sleep Diary entry logged alongside overnight Movesense recordings.
class SleepDiaryEntry {
  final String id;
  final DateTime createdAt;
  final String? linkedCsvFileName;
  final int freshnessRating; // 1..5
  final int awakeningsCount; // 0, 1, 2, 3+
  final List<String> symptoms;
  final String note;

  const SleepDiaryEntry({
    required this.id,
    required this.createdAt,
    this.linkedCsvFileName,
    required this.freshnessRating,
    required this.awakeningsCount,
    required this.symptoms,
    required this.note,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'createdAt': createdAt.toIso8601String(),
        'linkedCsvFileName': linkedCsvFileName,
        'freshnessRating': freshnessRating,
        'awakeningsCount': awakeningsCount,
        'symptoms': symptoms,
        'note': note,
      };

  static SleepDiaryEntry fromJson(Map<String, dynamic> json) {
    final rawSymptoms = json['symptoms'];
    return SleepDiaryEntry(
      id: (json['id'] ?? '').toString(),
      createdAt:
          DateTime.tryParse((json['createdAt'] ?? '').toString()) ?? DateTime.now(),
      linkedCsvFileName: json['linkedCsvFileName']?.toString(),
      freshnessRating: (json['freshnessRating'] is num)
          ? (json['freshnessRating'] as num).toInt().clamp(1, 5)
          : 3,
      awakeningsCount: (json['awakeningsCount'] is num)
          ? (json['awakeningsCount'] as num).toInt().clamp(0, 10)
          : 0,
      symptoms: rawSymptoms is List
          ? rawSymptoms.map((e) => e.toString()).toList()
          : const <String>[],
      note: (json['note'] ?? '').toString(),
    );
  }
}

class SleepDiaryStoreData {
  final StopBangAssessment? stopBang;
  final List<SleepDiaryEntry> entries;

  const SleepDiaryStoreData({
    this.stopBang,
    this.entries = const <SleepDiaryEntry>[],
  });
}

class SleepDiaryStorage {
  static Future<File> _resolveFile() async {
    final String? nativeDir = await OvernightPlatform.getRecordingsDir();
    final Directory dir = (nativeDir != null && nativeDir.isNotEmpty)
        ? Directory(nativeDir)
        : Directory('${Directory.systemTemp.path}/somnosense_sleep_csv');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File('${dir.path}${Platform.pathSeparator}sleep_diary_store.json');
  }

  static Future<SleepDiaryStoreData> load() async {
    try {
      final file = await _resolveFile();
      if (!await file.exists()) {
        return const SleepDiaryStoreData();
      }
      final raw = await file.readAsString(encoding: utf8);
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return const SleepDiaryStoreData();
      }
      StopBangAssessment? sb;
      if (decoded['stopBang'] is Map) {
        sb = StopBangAssessment.fromJson(
            Map<String, dynamic>.from(decoded['stopBang'] as Map));
      }
      final List<SleepDiaryEntry> entries = <SleepDiaryEntry>[];
      if (decoded['entries'] is List) {
        for (final item in decoded['entries'] as List) {
          if (item is Map) {
            entries.add(SleepDiaryEntry.fromJson(Map<String, dynamic>.from(item)));
          }
        }
      }
      entries.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return SleepDiaryStoreData(stopBang: sb, entries: entries);
    } catch (e) {
      debugPrint('SleepDiaryStorage.load error: $e');
      return const SleepDiaryStoreData();
    }
  }

  static Future<void> save(SleepDiaryStoreData data) async {
    try {
      final file = await _resolveFile();
      final payload = jsonEncode({
        'stopBang': data.stopBang?.toJson(),
        'entries': data.entries.map((e) => e.toJson()).toList(),
      });
      await file.writeAsString(payload, encoding: utf8, flush: true);
    } catch (e) {
      debugPrint('SleepDiaryStorage.save error: $e');
    }
  }
}
