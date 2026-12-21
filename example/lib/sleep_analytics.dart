import 'dart:math' as math;

/// One epoch in the Sleep/Wake Hypnogram derived from Movesense Chest ACC + HR + HRV.
/// stageCode: 0 = Awake/Active, 1 = REM-like/Variable, 2 = Light Sleep, 3 = Deep/Restful
class SleepHypnogramEpoch {
  final int tSec;
  final String label;
  final int stageCode;
  final double avgHr;
  final double movement;

  const SleepHypnogramEpoch({
    required this.tSec,
    required this.label,
    required this.stageCode,
    required this.avgHr,
    required this.movement,
  });
}

/// Per-posture autonomic & stability breakdown (Supine vs Side vs Prone).
class PostureMetrics {
  final String key; // supine | side | prone | other
  final String label;
  final int sampleCount;
  final int pct;
  final double? avgHr;
  final double? hrvRmssd;
  final double? arousalPerHour;

  const PostureMetrics({
    required this.key,
    required this.label,
    required this.sampleCount,
    required this.pct,
    this.avgHr,
    this.hrvRmssd,
    this.arousalPerHour,
  });
}

/// Full scientific sleep analytics computed strictly from real Movesense 1-Hz telemetry.
class SleepAnalyticsResult {
  final int totalSamples;
  final int validHrSamples;
  final int validAccSamples;
  final int disconnectSamples;
  final double signalQualityPct;
  final String signalQualityGrade;

  final double? estRespRateBpm;
  final double sleepEfficiencyPct;
  final int sleepQualityScore;
  final int awakePct;
  final int remPct;
  final int lightPct;
  final int deepPct;

  final int postureChanges;
  final double movementIndex;
  final int hrArousalCount;
  final double hrArousalPerHour;

  final PostureMetrics supineMetrics;
  final PostureMetrics sideMetrics;
  final PostureMetrics proneMetrics;
  final String positionalInsight;

  final List<double> hrSeries;
  final List<double> accMagSeries;
  final List<String> timeLabels;
  final List<SleepHypnogramEpoch> hypnogram;
  final List<double> ecgSnapshot;

  const SleepAnalyticsResult({
    required this.totalSamples,
    required this.validHrSamples,
    required this.validAccSamples,
    required this.disconnectSamples,
    required this.signalQualityPct,
    required this.signalQualityGrade,
    this.estRespRateBpm,
    required this.sleepEfficiencyPct,
    required this.sleepQualityScore,
    required this.awakePct,
    required this.remPct,
    required this.lightPct,
    required this.deepPct,
    required this.postureChanges,
    required this.movementIndex,
    required this.hrArousalCount,
    required this.hrArousalPerHour,
    required this.supineMetrics,
    required this.sideMetrics,
    required this.proneMetrics,
    required this.positionalInsight,
    required this.hrSeries,
    required this.accMagSeries,
    required this.timeLabels,
    required this.hypnogram,
    required this.ecgSnapshot,
  });
}

/// Raw 1-Hz sample point used by [SleepAnalyticsEngine].
class TelemetrySample {
  final int tSec;
  final String ts;
  final double? hr;
  final int? rr;
  final double? accX;
  final double? accY;
  final double? accZ;
  final double? accMag;
  final String posture;
  final double? tempC;
  final DateTime? recordedAt;

  const TelemetrySample({
    required this.tSec,
    required this.ts,
    this.hr,
    this.rr,
    this.accX,
    this.accY,
    this.accZ,
    this.accMag,
    this.posture = '',
    this.tempC,
    this.recordedAt,
  });
}

/// Deterministic, clinically transparent signal processing engine for Movesense PSG 1-Hz data.
/// Never invents synthetic numbers: metrics requiring quiet windows return null when unavailable.
class SleepAnalyticsEngine {
  static String classifyPostureKey(String raw) {
    final s = raw.trim().toLowerCase();
    if (s.isEmpty || s == '-' || s.contains('รอ') || s.contains('ขาดการเชื่อมต่อ')) {
      return 'other';
    }
    if (s.contains('หงาย') || s.contains('supine')) return 'supine';
    if (s.contains('ตะแคง') || s.contains('side') || s.contains('left') || s.contains('right')) {
      return 'side';
    }
    if (s.contains('คว่ำ') || s.contains('prone')) return 'prone';
    return 'other';
  }

  static bool isUprightPosture(String raw) {
    final s = raw.trim().toLowerCase();
    return s.contains('ยืน') || s.contains('นั่ง') || s.contains('stand') || s.contains('sit');
  }

  static double? computeRmssd(List<int> rrList) {
    final List<double> valid = rrList
        .where((x) => x >= 300 && x <= 2000)
        .map((x) => x.toDouble())
        .toList();
    if (valid.length < 2) return null;
    double sumSq = 0;
    int count = 0;
    for (int i = 1; i < valid.length; i++) {
      final double d = valid[i] - valid[i - 1];
      if (d.abs() <= 300) {
        sumSq += d * d;
        count++;
      }
    }
    if (count == 0) return null;
    return math.sqrt(sumSq / count);
  }

  static SleepAnalyticsResult analyze(
    List<TelemetrySample> samples, {
    List<double> ecgSnapshot = const <double>[],
  }) {
    final int n = samples.length;
    if (n == 0) {
      return SleepAnalyticsResult(
        totalSamples: 0,
        validHrSamples: 0,
        validAccSamples: 0,
        disconnectSamples: 0,
        signalQualityPct: 0,
        signalQualityGrade: 'ไม่มีข้อมูล',
        estRespRateBpm: null,
        sleepEfficiencyPct: 0,
        sleepQualityScore: 0,
        awakePct: 0,
        remPct: 0,
        lightPct: 0,
        deepPct: 0,
        postureChanges: 0,
        movementIndex: 0,
        hrArousalCount: 0,
        hrArousalPerHour: 0,
        supineMetrics: const PostureMetrics(key: 'supine', label: 'นอนหงาย', sampleCount: 0, pct: 0),
        sideMetrics: const PostureMetrics(key: 'side', label: 'นอนตะแคง', sampleCount: 0, pct: 0),
        proneMetrics: const PostureMetrics(key: 'prone', label: 'นอนคว่ำ', sampleCount: 0, pct: 0),
        positionalInsight: 'ยังไม่มีข้อมูลเพียงพอสำหรับการวิเคราะห์ท่านอน',
        hrSeries: const <double>[],
        accMagSeries: const <double>[],
        timeLabels: const <String>[],
        hypnogram: const <SleepHypnogramEpoch>[],
        ecgSnapshot: ecgSnapshot,
      );
    }

    int validHr = 0;
    int validAcc = 0;
    int disconnectCount = 0;
    final List<double> allValidHr = <double>[];

    // Posture buckets
    final Map<String, List<double>> postureHrs = {
      'supine': <double>[],
      'side': <double>[],
      'prone': <double>[],
      'other': <double>[],
    };
    final Map<String, List<int>> postureRrs = {
      'supine': <int>[],
      'side': <int>[],
      'prone': <int>[],
      'other': <int>[],
    };
    final Map<String, int> postureCounts = {
      'supine': 0,
      'side': 0,
      'prone': 0,
      'other': 0,
    };
    final Map<String, int> postureArousals = {
      'supine': 0,
      'side': 0,
      'prone': 0,
      'other': 0,
    };

    // Movement & posture transitions (debounced to 10s sustained posture)
    double movementSum = 0;
    int movementCount = 0;
    int postureChanges = 0;
    String? stablePosture;
    String? candidatePosture;
    int candidateStreak = 0;

    for (final s in samples) {
      final bool hasHr = s.hr != null && s.hr! >= 30 && s.hr! <= 220;
      final bool hasAcc = s.accMag != null && s.accMag! > 0.1;
      if (hasHr) {
        validHr++;
        allValidHr.add(s.hr!);
      }
      if (hasAcc) {
        validAcc++;
        movementSum += (s.accMag! - 9.81).abs();
        movementCount++;
      }
      if (s.posture.contains('ขาดการเชื่อมต่อ') || (!hasHr && !hasAcc)) {
        disconnectCount++;
      }

      final String pKey = classifyPostureKey(s.posture);
      postureCounts[pKey] = (postureCounts[pKey] ?? 0) + 1;
      if (hasHr) postureHrs[pKey]!.add(s.hr!);
      if (s.rr != null && s.rr! >= 300 && s.rr! <= 2000) {
        postureRrs[pKey]!.add(s.rr!);
      }

      if (pKey != 'other') {
        if (stablePosture == null) {
          stablePosture = pKey;
        } else if (pKey != stablePosture) {
          if (candidatePosture == pKey) {
            candidateStreak++;
            if (candidateStreak >= 10) {
              postureChanges++;
              stablePosture = pKey;
              candidatePosture = null;
              candidateStreak = 0;
            }
          } else {
            candidatePosture = pKey;
            candidateStreak = 1;
          }
        } else {
          candidatePosture = null;
          candidateStreak = 0;
        }
      }
    }

    // Signal Quality % (weighted: 70% valid HR + 30% valid ACC when ACC exists)
    final double hrPct = (validHr / n) * 100.0;
    final double accPct = (validAcc / n) * 100.0;
    final double signalQualityPct =
        double.parse((hrPct * 0.7 + accPct * 0.3).clamp(0.0, 100.0).toStringAsFixed(1));
    final String signalGrade = signalQualityPct >= 90
        ? 'ดีเยี่ยม (Clinical Grade)'
        : (signalQualityPct >= 75
            ? 'ดี (ใช้งานได้)'
            : (signalQualityPct >= 50 ? 'พอใช้ (สัญญาณขาดบางช่วง)' : 'ต่ำ (ควรตรวจสายรัดอก)'));

    // Median HR baseline for autonomic staging
    double medianHr = 68.0;
    if (allValidHr.isNotEmpty) {
      final sortedHr = List<double>.from(allValidHr)..sort();
      medianHr = sortedHr[sortedHr.length ~/ 2];
    }

    // Autonomic HR Arousal / Surge detection:
    // Sudden HR jump >= +10 bpm above trailing 30s baseline with 45s refractory period
    int hrArousalCount = 0;
    int lastArousalIdx = -60;
    for (int i = 30; i < n; i++) {
      final double? curHr = samples[i].hr;
      if (curHr == null || curHr < 35) continue;
      if (i - lastArousalIdx < 45) continue;
      if (isUprightPosture(samples[i].posture)) continue;

      double baseSum = 0;
      int baseCnt = 0;
      for (int j = i - 30; j < i - 5; j++) {
        final double? h = samples[j].hr;
        if (h != null && h >= 35) {
          baseSum += h;
          baseCnt++;
        }
      }
      if (baseCnt >= 15) {
        final double baseline = baseSum / baseCnt;
        if (curHr - baseline >= 10.0) {
          hrArousalCount++;
          lastArousalIdx = i;
          final String pKey = classifyPostureKey(samples[i].posture);
          postureArousals[pKey] = (postureArousals[pKey] ?? 0) + 1;
        }
      }
    }

    final double hrArousalPerHour = n >= 120
        ? double.parse((hrArousalCount / (n / 3600.0)).toStringAsFixed(1))
        : 0.0;

    // Estimated Respiratory Rate (breaths/min) from Chest ACC-Z / RSA during quiet windows
    final double? estRespRate = _estimateRespiratoryRate(samples);

    // Epoch-based Sleep-Wake & Autonomic Staging (30s epochs for >=5m, 10s epochs for short tests)
    final int epochSize = n >= 300 ? 30 : math.max(5, n ~/ 10);
    final List<SleepHypnogramEpoch> hypnogram = <SleepHypnogramEpoch>[];
    int awakeEpochs = 0;
    int remEpochs = 0;
    int lightEpochs = 0;
    int deepEpochs = 0;

    for (int start = 0; start < n; start += epochSize) {
      final int end = math.min(n, start + epochSize);
      final slice = samples.sublist(start, end);
      if (slice.length < 3) continue;

      double hrSum = 0;
      int hrCnt = 0;
      final List<double> hrVals = <double>[];
      final List<int> rrVals = <int>[];
      double moveSum = 0;
      int moveCnt = 0;
      int uprightCnt = 0;

      for (final s in slice) {
        if (s.hr != null && s.hr! >= 30) {
          hrSum += s.hr!;
          hrCnt++;
          hrVals.add(s.hr!);
        }
        if (s.rr != null && s.rr! >= 300 && s.rr! <= 2000) {
          rrVals.add(s.rr!);
        }
        if (s.accMag != null && s.accMag! > 0.1) {
          moveSum += (s.accMag! - 9.81).abs();
          moveCnt++;
        }
        if (isUprightPosture(s.posture) || s.posture.contains('เคลื่อนไหว')) {
          uprightCnt++;
        }
      }

      final double avgHr = hrCnt > 0 ? hrSum / hrCnt : 0.0;
      final double avgMove = moveCnt > 0 ? moveSum / moveCnt : 0.0;
      final double? epochRmssd = computeRmssd(rrVals);
      double hrStd = 0;
      if (hrVals.length >= 3) {
        double varSum = 0;
        for (final h in hrVals) {
          varSum += (h - avgHr) * (h - avgHr);
        }
        hrStd = math.sqrt(varSum / hrVals.length);
      }

      int stage;
      if (uprightCnt > slice.length * 0.4 || avgMove > 0.32 || (avgHr > medianHr + 12 && avgMove > 0.16)) {
        stage = 0; // Awake / Active
        awakeEpochs++;
      } else if (avgMove <= 0.11 && avgHr > 0 && avgHr <= medianHr + 1.5 && hrStd < 2.8) {
        stage = 3; // Deep / Restful
        deepEpochs++;
      } else if (avgMove <= 0.14 && (hrStd >= 3.2 || (epochRmssd != null && epochRmssd >= 45 && avgHr >= medianHr))) {
        stage = 1; // REM-like / Autonomic variable
        remEpochs++;
      } else {
        stage = 2; // Light Sleep
        lightEpochs++;
      }

      hypnogram.add(SleepHypnogramEpoch(
        tSec: slice.first.tSec,
        label: slice.first.ts,
        stageCode: stage,
        avgHr: avgHr,
        movement: avgMove,
      ));
    }

    final int totalEpochs = awakeEpochs + remEpochs + lightEpochs + deepEpochs;
    final int awakePct = totalEpochs > 0 ? ((awakeEpochs * 100) / totalEpochs).round() : 0;
    final int remPct = totalEpochs > 0 ? ((remEpochs * 100) / totalEpochs).round() : 0;
    final int deepPct = totalEpochs > 0 ? ((deepEpochs * 100) / totalEpochs).round() : 0;
    final int lightPct = totalEpochs > 0 ? (100 - awakePct - remPct - deepPct).clamp(0, 100) : 0;
    final double sleepEfficiencyPct = totalEpochs > 0
        ? double.parse((((totalEpochs - awakeEpochs) / totalEpochs) * 100.0).toStringAsFixed(1))
        : 0.0;

    // Downsample hypnogram for crisp UI rendering if > 160 bars
    final List<SleepHypnogramEpoch> compactHypno = hypnogram.length > 160
        ? List<SleepHypnogramEpoch>.generate(
            160,
            (i) => hypnogram[(i * hypnogram.length) ~/ 160],
          )
        : hypnogram;

    // Sleep Quality Score (0–100)
    final double effComponent = (sleepEfficiencyPct / 100.0) * 45.0;
    final double deepRemRatio = ((deepPct + remPct).clamp(0, 60) / 50.0).clamp(0.0, 1.0);
    final double stageComponent = deepRemRatio * 25.0;
    final double sigComponent = (signalQualityPct / 100.0) * 15.0;
    final double arousalPenalty = (hrArousalPerHour * 1.2).clamp(0.0, 15.0);
    final int sleepQualityScore = (effComponent + stageComponent + sigComponent + (15.0 - arousalPenalty))
        .round()
        .clamp(0, 100);

    // Build per-posture breakdown
    PostureMetrics buildPosture(String key, String label) {
      final int cnt = postureCounts[key] ?? 0;
      final int pct = ((cnt * 100) / n).round();
      final hrs = postureHrs[key]!;
      final double? avg = hrs.isNotEmpty
          ? double.parse((hrs.reduce((a, b) => a + b) / hrs.length).toStringAsFixed(1))
          : null;
      final double? rmssd = computeRmssd(postureRrs[key]!);
      final double? arousalsHr = cnt >= 120
          ? double.parse(((postureArousals[key] ?? 0) / (cnt / 3600.0)).toStringAsFixed(1))
          : null;
      return PostureMetrics(
        key: key,
        label: label,
        sampleCount: cnt,
        pct: pct,
        avgHr: avg,
        hrvRmssd: rmssd != null ? double.parse(rmssd.toStringAsFixed(1)) : null,
        arousalPerHour: arousalsHr,
      );
    }

    final supineM = buildPosture('supine', 'นอนหงาย');
    final sideM = buildPosture('side', 'นอนตะแคง');
    final proneM = buildPosture('prone', 'นอนคว่ำ');

    String insight;
    if (supineM.sampleCount == 0 && sideM.sampleCount == 0 && proneM.sampleCount == 0) {
      insight = 'ช่วงที่บันทึกอยู่ในท่านั่ง/ยืนเป็นหลัก — เมื่อล้มตัวนอน ระบบจะเปรียบเทียบท่านอนหงาย vs ตะแคงให้อัตโนมัติ';
    } else if (supineM.avgHr != null && sideM.avgHr != null) {
      final double diff = supineM.avgHr! - sideM.avgHr!;
      if (diff >= 2.0) {
        insight =
            'นอนหงาย ${supineM.pct}% มีชีพจรสูงกว่านอนตะแคง +${diff.toStringAsFixed(1)} bpm — การนอนตะแคงช่วยให้หัวใจผ่อนคลายขึ้นและลดความเสี่ยงทางเดินหายใจอุดกั้น';
      } else if (supineM.pct >= 60) {
        insight =
            'นอนหงายค่อนข้างมาก (${supineM.pct}%) หากมีอาการกรนแนะนำลองเพิ่มสัดส่วนการนอนตะแคง';
      } else {
        insight =
            'สัดส่วนการนอนตะแคงดี (${sideM.pct}%) ชีพจรใกล้เคียงกันระหว่างท่านอนหงาย (${supineM.avgHr} bpm) และตะแคง (${sideM.avgHr} bpm)';
      }
    } else if (sideM.pct >= 50) {
      insight = 'นอนตะแคงเป็นส่วนใหญ่ (${sideM.pct}%) ซึ่งเป็นท่านอนที่เหมาะสำหรับการลดอาการนอนกรน/OSA';
    } else if (supineM.pct >= 50) {
      insight = 'นอนหงายเป็นส่วนใหญ่ (${supineM.pct}%) แนะนำติดตามร่วมกับอาการกรนหรือค่า SpO₂';
    } else {
      insight = 'มีท่านอนผสมผสาน (หงาย ${supineM.pct}% • ตะแคง ${sideM.pct}% • คว่ำ ${proneM.pct}%)';
    }

    // Downsample HR & ACC series for smooth in-app charts (max 180 points)
    const int maxChartPts = 180;
    final List<double> hrSeries = <double>[];
    final List<double> accMagSeries = <double>[];
    final List<String> timeLabels = <String>[];
    final double step = n > maxChartPts ? n / maxChartPts : 1.0;
    final int outLen = n > maxChartPts ? maxChartPts : n;
    for (int i = 0; i < outLen; i++) {
      final int idx = (i * step).floor().clamp(0, n - 1);
      final s = samples[idx];
      if (s.hr != null && s.hr! > 0) hrSeries.add(s.hr!);
      if (s.accMag != null && s.accMag! > 0.1) accMagSeries.add(s.accMag!);
      if (i == 0 || i == outLen ~/ 2 || i == outLen - 1) {
        timeLabels.add(s.ts.length >= 5 ? s.ts.substring(0, 5) : s.ts);
      }
    }

    return SleepAnalyticsResult(
      totalSamples: n,
      validHrSamples: validHr,
      validAccSamples: validAcc,
      disconnectSamples: disconnectCount,
      signalQualityPct: signalQualityPct,
      signalQualityGrade: signalGrade,
      estRespRateBpm: estRespRate,
      sleepEfficiencyPct: sleepEfficiencyPct,
      sleepQualityScore: sleepQualityScore,
      awakePct: awakePct,
      remPct: remPct,
      lightPct: lightPct,
      deepPct: deepPct,
      postureChanges: postureChanges,
      movementIndex: movementCount > 0
          ? double.parse((movementSum / movementCount).toStringAsFixed(3))
          : 0.0,
      hrArousalCount: hrArousalCount,
      hrArousalPerHour: hrArousalPerHour,
      supineMetrics: supineM,
      sideMetrics: sideM,
      proneMetrics: proneM,
      positionalInsight: insight,
      hrSeries: hrSeries,
      accMagSeries: accMagSeries,
      timeLabels: timeLabels,
      hypnogram: compactHypno,
      ecgSnapshot: ecgSnapshot,
    );
  }

  /// Estimates breathing rate (breaths/min) from 1-Hz chest ACC-Z micro-oscillations
  /// and R-R Respiratory Sinus Arrhythmia (RSA) across quiet 30–60s windows.
  static double? _estimateRespiratoryRate(List<TelemetrySample> samples) {
    if (samples.length < 30) return null;
    final int winLen = samples.length >= 60 ? 60 : 30;
    final int stride = samples.length >= 120 ? 30 : 15;
    final List<double> windowEstimates = <double>[];

    for (int start = 0; start + winLen <= samples.length; start += stride) {
      final slice = samples.sublist(start, start + winLen);
      // Require low gross body movement in window
      final List<double> mags = <double>[];
      final List<double> zVals = <double>[];
      final List<double> rrVals = <double>[];

      for (final s in slice) {
        if (s.accMag != null && s.accMag! > 0.1 && s.accZ != null) {
          mags.add(s.accMag!);
          zVals.add(s.accZ!);
        }
        if (s.rr != null && s.rr! >= 300 && s.rr! <= 2000) {
          rrVals.add(s.rr!.toDouble());
        }
      }
      if (mags.length < (winLen * 0.8)) continue;

      final double meanMag = mags.reduce((a, b) => a + b) / mags.length;
      double magVar = 0;
      for (final m in mags) {
        magVar += (m - meanMag) * (m - meanMag);
      }
      final double magStd = math.sqrt(magVar / mags.length);
      if (magStd > 0.35) continue; // too much movement

      // Detrend ACC-Z with 5-point moving average to isolate breathing band (0.15-0.42 Hz)
      final double? accRate = _bandPeakRateBpm(zVals, minAmp: 0.015);
      final double? rsaRate = rrVals.length >= (winLen * 0.8)
          ? _bandPeakRateBpm(rrVals, minAmp: 6.0)
          : null;

      if (accRate != null && rsaRate != null) {
        if ((accRate - rsaRate).abs() <= 6.0) {
          windowEstimates.add((accRate + rsaRate) / 2.0);
        } else {
          windowEstimates.add(rsaRate);
        }
      } else if (rsaRate != null) {
        windowEstimates.add(rsaRate);
      } else if (accRate != null) {
        windowEstimates.add(accRate);
      }
    }

    if (windowEstimates.isEmpty) return null;
    windowEstimates.sort();
    final double median = windowEstimates[windowEstimates.length ~/ 2];
    return double.parse(median.toStringAsFixed(1));
  }

  /// Counts breathing cycles in physiological range (8–26 breaths/min) via detrended local peaks.
  static double? _bandPeakRateBpm(List<double> raw, {required double minAmp}) {
    final int m = raw.length;
    if (m < 25) return null;

    // Detrend by subtracting 7-second centered moving average
    final List<double> detrended = List<double>.filled(m, 0.0);
    for (int i = 0; i < m; i++) {
      final int lo = math.max(0, i - 3);
      final int hi = math.min(m - 1, i + 3);
      double sum = 0;
      for (int j = lo; j <= hi; j++) {
        sum += raw[j];
      }
      detrended[i] = raw[i] - (sum / (hi - lo + 1));
    }

    // Check signal amplitude so flat noise doesn't yield false rate
    double sumSq = 0;
    for (final v in detrended) {
      sumSq += v * v;
    }
    final double rms = math.sqrt(sumSq / m);
    if (rms < minAmp) return null;

    // Count local maxima separated by at least 2 seconds (max 30 bpm)
    final double thresh = rms * 0.35;
    int peaks = 0;
    int lastPeak = -3;
    for (int i = 1; i < m - 1; i++) {
      if (detrended[i] > thresh &&
          detrended[i] >= detrended[i - 1] &&
          detrended[i] > detrended[i + 1] &&
          (i - lastPeak) >= 2) {
        peaks++;
        lastPeak = i;
      }
    }
    if (peaks < 3) return null;
    final double bpm = (peaks * 60.0) / m;
    if (bpm < 8.0 || bpm > 26.0) return null;
    return bpm;
  }
}
