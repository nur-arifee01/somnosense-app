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
}

class SleepDiaryEntry {
  final String id;
  final DateTime createdAt;
  final String? linkedCsvFileName;
  final int freshnessRating;
  final int awakeningsCount;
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
  static Future<SleepDiaryStoreData> load() async => const SleepDiaryStoreData();
  static Future<void> save(SleepDiaryStoreData data) async {}
}
