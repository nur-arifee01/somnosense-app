import 'package:flutter/material.dart';
import 'package:mdsflutter_example/DeviceModel.dart';
import 'package:mdsflutter_example/overnight_platform.dart';
import 'package:mdsflutter_example/sleep_analytics.dart';
import 'package:mdsflutter_example/sleep_diary_storage.dart';
import 'package:mdsflutter_example/sleep_session_model.dart';
import 'package:mdsflutter_example/somnosense_charts.dart';
import 'package:mdsflutter_example/somnosense_theme.dart';

// ============================================================================
// 1. PRE-SLEEP SIGNAL QUALITY CHECK CARD (WatchPAT / Movesense Pre-Test Gate)
// ============================================================================
class PreSleepSignalCheckCard extends StatelessWidget {
  final bool isBleConnected;
  final DeviceModel? deviceModel;
  final SleepSessionModel session;

  const PreSleepSignalCheckCard({
    super.key,
    required this.isBleConnected,
    required this.deviceModel,
    required this.session,
  });

  @override
  Widget build(BuildContext context) {
    final bool hasHrSignal = deviceModel != null && deviceModel!.hrBpm > 0;
    final int bat = deviceModel?.batteryPercent ?? -1;
    final bool batOk = isBleConnected && (bat < 0 || bat >= 50);
    final bool bgOk = session.isIgnoringBatteryOptimizations;

    final int passed = (isBleConnected ? 1 : 0) +
        (hasHrSignal ? 1 : 0) +
        (batOk ? 1 : 0) +
        (bgOk ? 1 : 0);

    final bool allGood = passed == 4;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: SomnoColors.lightCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                allGood ? Icons.verified_rounded : Icons.fact_check_outlined,
                size: 17,
                color: allGood ? SomnoColors.emerald : SomnoColors.indigo,
              ),
              const SizedBox(width: 7),
              const Expanded(
                child: Text(
                  "เช็กคุณภาพสัญญาณก่อนเข้านอน",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: SomnoColors.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: allGood
                      ? const Color(0xFFECFDF5)
                      : const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: allGood
                        ? const Color(0xFFA7F3D0)
                        : const Color(0xFFFDE68A),
                  ),
                ),
                child: Text(
                  "ผ่าน $passed/4 จุด",
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: allGood
                        ? SomnoColors.emeraldDark
                        : const Color(0xFFB45309),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _PreCheckItem(
            ok: isBleConnected,
            title: "เชื่อมต่อสายรัดอก Movesense PSG",
            detail: isBleConnected
                ? "เชื่อมต่อ BLE แล้ว (${deviceModel?.serial ?? 'พร้อมใช้งาน'})"
                : "แตะการ์ด Movesense PSG ด้านบนเพื่อสแกนและเชื่อมต่อ",
          ),
          const SizedBox(height: 7),
          _PreCheckItem(
            ok: hasHrSignal,
            title: "ขั้วอิเล็กโทรด ECG แนบผิวสนิท (ตรวจจับชีพจรจริง)",
            detail: hasHrSignal
                ? "จับสัญญาณได้แล้ว: ${deviceModel!.hrBpm.round()} bpm • ท่า: ${deviceModel!.posture.isNotEmpty ? deviceModel!.posture : 'กำลังอ่าน'}"
                : (isBleConnected
                    ? "ยังไม่พบสัญญาณ HR — ชุบน้ำหมาดๆ ที่สายคาดแล้วกดปุ่มทดสอบด้านล่าง"
                    : "รอเชื่อมต่อ Movesense ก่อนทดสอบสัญญาณ"),
          ),
          const SizedBox(height: 7),
          _PreCheckItem(
            ok: batOk,
            title: "แบตเตอรี่ Movesense (ถ่าน CR2025)",
            detail: !isBleConnected
                ? "รออ่านระดับแบตเตอรี่"
                : (bat >= 0
                    ? (bat >= 50
                        ? "แบต $bat% (เพียงพอสำหรับ 8 ชม.)"
                        : "แบตเหลือ $bat% — แนะนำเปลี่ยนถ่านใหม่ก่อนนอน")
                    : "กำลังอ่านระดับแบตเตอรี่..."),
          ),
          const SizedBox(height: 7),
          _PreCheckItem(
            ok: bgOk,
            title: OvernightPlatform.isIosNative
                ? "ระบบรันเบื้องหลัง iOS (Bluetooth Background)"
                : "ระบบรันเบื้องหลัง Android (ไม่ตัดแอปตอนล็อกจอ)",
            detail: OvernightPlatform.isIosNative
                ? (bgOk
                    ? "โหมดประหยัดพลังงานปิดอยู่ พร้อมบันทึก BLE ขณะล็อกจอ 8 ชม."
                    : "กำลังเปิด Low Power Mode — แนะนำปิดใน Settings > Battery ก่อนนอน")
                : (bgOk
                    ? "ปิดโหมดประหยัดแบตแอปแล้ว พร้อมบันทึก 8 ชม."
                    : "ยังไม่ได้อนุญาต — กดปุ่ม 'ปิดโหมดประหยัดแบตแอป' ด้านล่าง"),
          ),
          if (isBleConnected && !hasHrSignal) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  final d = deviceModel;
                  if (d == null) return;
                  if (!d.hrSubscribed) d.subscribeToHr();
                  if (!d.accelerometerSubscribed) d.subscribeToAccelerometer();
                  d.getBatteryLevel();
                  d.getTemperature();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        "กำลังทดสอบอ่านชีพจรและท่านอนจากสายรัดอก... รอ 3–5 วินาทีครับ",
                      ),
                      duration: Duration(seconds: 3),
                    ),
                  );
                },
                icon: const Icon(Icons.monitor_heart_outlined, size: 16),
                label: const Text(
                  "ทดสอบสัญญาณขั้ว ECG / ชีพจรก่อนนอน",
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: SomnoColors.indigo,
                  side: const BorderSide(color: Color(0xFFC7D2FE)),
                  backgroundColor: const Color(0xFFF5F7FF),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PreCheckItem extends StatelessWidget {
  final bool ok;
  final String title;
  final String detail;

  const _PreCheckItem({
    required this.ok,
    required this.title,
    required this.detail,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
          size: 17,
          color: ok ? SomnoColors.emerald : SomnoColors.amber,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: SomnoColors.textPrimary,
                ),
              ),
              Text(
                detail,
                style: const TextStyle(
                  fontSize: 11,
                  color: SomnoColors.textMuted,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// 2. DEEP CLINICAL SLEEP ANALYTICS PANEL (Charts, Hypnogram, Signal Quality,
//    Respiratory Rate, Sleep Efficiency, HR Arousals, Positional Comparison)
// ============================================================================
class ReportAnalyticsPanel extends StatefulWidget {
  final SleepSessionSummary summary;

  const ReportAnalyticsPanel({super.key, required this.summary});

  @override
  State<ReportAnalyticsPanel> createState() => _ReportAnalyticsPanelState();
}

class _ReportAnalyticsPanelState extends State<ReportAnalyticsPanel> {
  // 0 = Hypnogram, 1 = HR Trend, 2 = Chest ACC, 3 = ECG Snapshot
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final SleepAnalyticsResult a = widget.summary.analytics;
    final bool goodSig = a.signalQualityPct >= 90;
    final bool okSig = a.signalQualityPct >= 75;

    final Color sigBg = goodSig
        ? const Color(0xFFECFDF5)
        : (okSig ? const Color(0xFFFFFBEB) : const Color(0xFFFEF2F2));
    final Color sigBorder = goodSig
        ? const Color(0xFFA7F3D0)
        : (okSig ? const Color(0xFFFDE68A) : const Color(0xFFFECACA));
    final Color sigColor = goodSig
        ? SomnoColors.emeraldDark
        : (okSig ? const Color(0xFFB45309) : const Color(0xFFB91C1C));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // A. Signal Quality % Clinical Banner (WatchPAT standard)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: sigBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: sigBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.signal_cellular_alt_rounded,
                      size: 17, color: sigColor),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      "คุณภาพสัญญาณตลอดคืน: ${a.signalQualityPct}%",
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: sigColor,
                      ),
                    ),
                  ),
                  Text(
                    a.signalQualityGrade,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: sigColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                "HR สมบูรณ์ ${a.validHrSamples}/${a.totalSamples} วิ • ACC สมบูรณ์ ${a.validAccSamples}/${a.totalSamples} วิ${a.disconnectSamples > 0 ? ' • ขาดสัญญาณ ${a.disconnectSamples} วิ' : ''}",
                style: TextStyle(
                  fontSize: 11,
                  color: sigColor.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 11),

        // B. Movesense AI / Signal Processing Deep Metrics (2x2 Grid)
        Row(
          children: [
            Expanded(
              child: _ClinicalMiniCard(
                title: "คะแนนคุณภาพการนอน",
                value: "${a.sleepQualityScore}/100",
                sub: "Sleep Efficiency ${a.sleepEfficiencyPct}%",
                dotColor: SomnoColors.indigo,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ClinicalMiniCard(
                title: "อัตราการหายใจ (ประมาณ)",
                value: a.estRespRateBpm != null
                    ? "${a.estRespRateBpm} /นาที"
                    : "รอช่วงนิ่ง",
                sub: a.estRespRateBpm != null
                    ? "สกัดจาก Chest ACC + RSA"
                    : "ต้องนิ่งต่อเนื่อง ≥ 30 วิ",
                dotColor: SomnoColors.teal,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _ClinicalMiniCard(
                title: "HR Arousals (ชีพจรกระชาก)",
                value: widget.summary.totalSamples >= 120
                    ? "${a.hrArousalPerHour} /ชม."
                    : "${a.hrArousalCount} ครั้ง",
                sub: "พบ ${a.hrArousalCount} ครั้ง (HR พุ่ง ≥+10 bpm)",
                dotColor: SomnoColors.coral,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ClinicalMiniCard(
                title: "การพลิกตัว & อุณหภูมิ",
                value: "${a.postureChanges} ครั้ง",
                sub: widget.summary.avgTempC != null
                    ? "อุณหภูมิเฉลี่ย ${widget.summary.avgTempC!.toStringAsFixed(1)} °C"
                    : "Movement ${a.movementIndex} m/s²",
                dotColor: SomnoColors.amber,
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // C. Interactive In-App Full-Night Charts Card (Hypnogram / HR / ACC / ECG)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: SomnoColors.lightCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      "กราฟวิเคราะห์ตลอดคืน (จากไฟล์จริง)",
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: SomnoColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _LightChartChip(
                      label: "Hypnogram",
                      active: _tab == 0,
                      onTap: () => setState(() => _tab = 0),
                    ),
                    const SizedBox(width: 6),
                    _LightChartChip(
                      label: "แนวโน้ม HR",
                      active: _tab == 1,
                      onTap: () => setState(() => _tab = 1),
                    ),
                    const SizedBox(width: 6),
                    _LightChartChip(
                      label: "ทรวงอก ACC",
                      active: _tab == 2,
                      onTap: () => setState(() => _tab = 2),
                    ),
                    const SizedBox(width: 6),
                    _LightChartChip(
                      label: "คลื่น ECG (${a.ecgSnapshot.length})",
                      active: _tab == 3,
                      onTap: () => setState(() => _tab = 3),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 164,
                child: _buildActiveChart(a),
              ),
              if (_tab == 0) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    _LegendDot(color: SomnoColors.indigoDeep, text: "หลับลึก ${a.deepPct}%"),
                    _LegendDot(color: SomnoColors.indigoLight, text: "หลับตื้น ${a.lightPct}%"),
                    _LegendDot(color: SomnoColors.sky, text: "REM-like ${a.remPct}%"),
                    _LegendDot(color: SomnoColors.amber, text: "ตื่น/ขยับ ${a.awakePct}%"),
                  ],
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 12),

        // D. Positional Comparison Card (Supine vs Side vs Prone)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: SomnoColors.lightCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.accessibility_new_rounded,
                      size: 17, color: SomnoColors.indigo),
                  SizedBox(width: 7),
                  Text(
                    "เปรียบเทียบตามท่านอน (Positional Analysis)",
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: SomnoColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _PostureColumn(m: a.supineMetrics, accent: SomnoColors.indigo)),
                  const SizedBox(width: 8),
                  Expanded(child: _PostureColumn(m: a.sideMetrics, accent: SomnoColors.teal)),
                  const SizedBox(width: 8),
                  Expanded(child: _PostureColumn(m: a.proneMetrics, accent: SomnoColors.amber)),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: SomnoColors.borderLight),
                ),
                child: Text(
                  a.positionalInsight,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: SomnoColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActiveChart(SleepAnalyticsResult a) {
    if (_tab == 0) {
      return CustomPaint(painter: SleepHypnogramPainter(epochs: a.hypnogram));
    }
    if (_tab == 1) {
      return CustomPaint(
        painter: ReportLineChartPainter(
          values: a.hrSeries,
          lineColor: SomnoColors.coral,
          xLabels: a.timeLabels,
          emptyMessage: 'ไม่มีข้อมูลอัตราการเต้นหัวใจ',
        ),
      );
    }
    if (_tab == 2) {
      return CustomPaint(
        painter: ReportLineChartPainter(
          values: a.accMagSeries,
          lineColor: SomnoColors.teal,
          xLabels: a.timeLabels,
          fixedMin: 7,
          fixedMax: 13,
          emptyMessage: 'ไม่มีข้อมูลการเคลื่อนไหวทรวงอก (ACC)',
        ),
      );
    }
    return CustomPaint(
      painter: ReportLineChartPainter(
        values: a.ecgSnapshot,
        lineColor: SomnoColors.crimson,
        xLabels: const ['0 วิ', '1 วิ', '2 วิ'],
        emptyMessage: 'ไฟล์นี้ไม่มีตัวอย่างคลื่น ECG ที่บันทึกไว้',
      ),
    );
  }
}

class _ClinicalMiniCard extends StatelessWidget {
  final String title;
  final String value;
  final String sub;
  final Color dotColor;

  const _ClinicalMiniCard({
    required this.title,
    required this.value,
    required this.sub,
    required this.dotColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: SomnoColors.lightCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: SomnoColors.textMuted,
                  ),
                ),
              ),
              Container(
                width: 7,
                height: 7,
                decoration:
                    BoxDecoration(color: dotColor, shape: BoxShape.circle),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            value,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: SomnoColors.textPrimary,
              fontFamily: 'monospace',
            ),
          ),
          const SizedBox(height: 3),
          Text(
            sub,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              color: SomnoColors.textMuted,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _LightChartChip extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _LightChartChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? SomnoColors.indigo : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : SomnoColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String text;
  const _LegendDot({required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: SomnoColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _PostureColumn extends StatelessWidget {
  final PostureMetrics m;
  final Color accent;

  const _PostureColumn({required this.m, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: SomnoColors.bgLight,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: SomnoColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            m.label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            "${m.pct}%",
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              fontFamily: 'monospace',
              color: SomnoColors.textPrimary,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            m.avgHr != null ? "HR ${m.avgHr} bpm" : "HR --",
            style: const TextStyle(fontSize: 10, color: SomnoColors.textSecondary),
          ),
          Text(
            m.hrvRmssd != null ? "HRV ${m.hrvRmssd!.round()} ms" : "HRV --",
            style: const TextStyle(fontSize: 10, color: SomnoColors.textMuted),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 3. STOP-BANG QUESTIONNAIRE & SLEEP DIARY CARD + DIALOGS
// ============================================================================
class StopBangAndDiaryCard extends StatelessWidget {
  final SleepSessionModel session;
  final String? linkedCsvFileName;

  const StopBangAndDiaryCard({
    super.key,
    required this.session,
    this.linkedCsvFileName,
  });

  @override
  Widget build(BuildContext context) {
    final StopBangAssessment? sb = session.stopBangAssessment;
    final SleepDiaryEntry? diary = session.diaryForCsv(linkedCsvFileName);

    Color sbBg = const Color(0xFFF1F5F9);
    Color sbText = SomnoColors.textSecondary;
    if (sb != null) {
      if (sb.riskCode == 'high') {
        sbBg = const Color(0xFFFEF2F2);
        sbText = const Color(0xFFB91C1C);
      } else if (sb.riskCode == 'moderate') {
        sbBg = const Color(0xFFFFFBEB);
        sbText = const Color(0xFFB45309);
      } else {
        sbBg = const Color(0xFFECFDF5);
        sbText = SomnoColors.emeraldDark;
      }
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: SomnoColors.lightCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.assignment_outlined, size: 17, color: SomnoColors.indigo),
              SizedBox(width: 7),
              Expanded(
                child: Text(
                  "แบบประเมิน STOP-BANG & บันทึกการนอน",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: SomnoColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // STOP-BANG Row
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: sbBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: SomnoColors.borderLight),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "แบบคัดกรองภาวะหยุดหายใจขณะหลับ (STOP-BANG)",
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: SomnoColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        sb != null
                            ? "คะแนน ${sb.score}/8 • ${sb.riskLevel}"
                            : "ยังไม่ได้ทำแบบประเมิน (8 ข้อ • ใช้เวลา 30 วินาที)",
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: sbText,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () => showStopBangDialog(context, session),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: SomnoColors.indigo,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                  child: Text(
                    sb != null ? "แก้ไข" : "ทำแบบประเมิน",
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 9),

          // Morning Sleep Diary Row
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: SomnoColors.bgLight,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: SomnoColors.borderLight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "บันทึกอาการหลังตื่น (Sleep Diary)",
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: SomnoColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            diary != null
                                ? "ความสดชื่น ${'★' * diary.freshnessRating}${'☆' * (5 - diary.freshnessRating)} • ตื่นกลางดึก ${diary.awakeningsCount} ครั้ง"
                                : "จดความสดชื่น อาการกรน หรือจำนวนครั้งที่ตื่นกลางดึก",
                            style: const TextStyle(
                              fontSize: 11,
                              color: SomnoColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () => showSleepDiaryDialog(
                        context,
                        session,
                        linkedCsvFileName: linkedCsvFileName,
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: SomnoColors.indigo,
                        side: const BorderSide(color: Color(0xFFC7D2FE)),
                        padding:
                            const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
                      ),
                      child: const Text(
                        "จดบันทึก",
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                if (diary != null &&
                    (diary.symptoms.isNotEmpty || diary.note.isNotEmpty)) ...[
                  const SizedBox(height: 6),
                  if (diary.symptoms.isNotEmpty)
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: diary.symptoms
                          .map((s) => Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                      color: SomnoColors.borderLight),
                                ),
                                child: Text(
                                  s,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: SomnoColors.textSecondary,
                                  ),
                                ),
                              ))
                          .toList(),
                    ),
                  if (diary.note.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      "หมายเหตุ: ${diary.note}",
                      style: const TextStyle(
                        fontSize: 11,
                        color: SomnoColors.textMuted,
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showStopBangDialog(
  BuildContext context,
  SleepSessionModel session,
) async {
  final existing = session.stopBangAssessment;
  bool snoring = existing?.snoring ?? false;
  bool tired = existing?.tired ?? false;
  bool observed = existing?.observed ?? false;
  bool pressure = existing?.pressure ?? false;
  bool bmi = existing?.bmiOver35 ?? false;
  bool age = existing?.ageOver50 ?? false;
  bool neck = existing?.neckOver40 ?? false;
  bool male = existing?.maleGender ?? false;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setState) {
        final int score = (snoring ? 1 : 0) +
            (tired ? 1 : 0) +
            (observed ? 1 : 0) +
            (pressure ? 1 : 0) +
            (bmi ? 1 : 0) +
            (age ? 1 : 0) +
            (neck ? 1 : 0) +
            (male ? 1 : 0);
        final String risk = score >= 5
            ? 'ความเสี่ยงสูง (High Risk OSA)'
            : (score >= 3 ? 'ความเสี่ยงปานกลาง' : 'ความเสี่ยงต่ำ (Low Risk)');

        Widget item(String code, String text, bool val, ValueChanged<bool> cb) {
          return CheckboxListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            activeColor: SomnoColors.indigo,
            value: val,
            onChanged: (v) => setState(() => cb(v ?? false)),
            title: RichText(
              text: TextSpan(
                style: const TextStyle(
                  fontSize: 12.5,
                  color: SomnoColors.textPrimary,
                  height: 1.35,
                ),
                children: [
                  TextSpan(
                    text: '$code: ',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: SomnoColors.indigo,
                    ),
                  ),
                  TextSpan(text: text),
                ],
              ),
            ),
          );
        }

        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "แบบประเมิน STOP-BANG (8 ข้อ)",
                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                "คะแนนปัจจุบัน: $score/8 • $risk",
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: score >= 5
                      ? SomnoColors.crimson
                      : (score >= 3 ? SomnoColors.amber : SomnoColors.emeraldDark),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  item('S', 'นอนกรนเสียงดัง (ดังกว่าเสียงพูดหรือได้ยินทะลุประตู)', snoring, (v) => snoring = v),
                  item('T', 'รู้สึกเหนื่อย เพลีย หรือหลับในตอนกลางวันบ่อยๆ', tired, (v) => tired = v),
                  item('O', 'มีคนเคยสังเกตเห็นว่าหยุดหายใจหรือสำลักขณะหลับ', observed, (v) => observed = v),
                  item('P', 'มีความดันโลหิตสูง หรือกำลังกินยารักษาความดัน', pressure, (v) => pressure = v),
                  item('B', 'ดัชนีมวลกาย (BMI) มากกว่า 35 kg/m²', bmi, (v) => bmi = v),
                  item('A', 'อายุมากกว่า 50 ปี', age, (v) => age = v),
                  item('N', 'รอบคอใหญ่มากกว่า 40 ซม.', neck, (v) => neck = v),
                  item('G', 'เพศชาย', male, (v) => male = v),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("ยกเลิก"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: SomnoColors.indigo,
                foregroundColor: Colors.white,
                elevation: 0,
              ),
              onPressed: () async {
                await session.saveStopBang(StopBangAssessment(
                  snoring: snoring,
                  tired: tired,
                  observed: observed,
                  pressure: pressure,
                  bmiOver35: bmi,
                  ageOver50: age,
                  neckOver40: neck,
                  maleGender: male,
                  updatedAt: DateTime.now(),
                ));
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text("บันทึกผล"),
            ),
          ],
        );
      },
    ),
  );
}

Future<void> showSleepDiaryDialog(
  BuildContext context,
  SleepSessionModel session, {
  String? linkedCsvFileName,
}) async {
  int freshness = 4;
  int awakenings = 0;
  final Set<String> selectedSymptoms = <String>{};
  final TextEditingController noteCtrl = TextEditingController();

  const List<String> allSymptoms = [
    'นอนกรน',
    'คอแห้ง / ปากแห้งตอนเช้า',
    'ปวดหัวตอนเช้า',
    'ตื่นกลางดึกเข้าห้องน้ำ',
    'สะดุ้งตื่น / หายใจไม่อิ่ม',
    'ง่วงกลางวัน',
  ];

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setState) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text(
            "บันทึกการนอนหลังตื่น (Sleep Diary)",
            style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "ความสดชื่นหลังตื่นนอน (1–5 ดาว):",
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: List.generate(5, (i) {
                      final int star = i + 1;
                      return IconButton(
                        onPressed: () => setState(() => freshness = star),
                        icon: Icon(
                          star <= freshness
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          color: SomnoColors.amberBright,
                          size: 30,
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    "จำนวนครั้งที่ตื่นกลางดึก:",
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [0, 1, 2, 3, 4].map((cnt) {
                      final bool sel = awakenings == cnt;
                      return ChoiceChip(
                        label: Text(cnt == 4 ? "4+ ครั้ง" : "$cnt ครั้ง"),
                        selected: sel,
                        selectedColor: const Color(0xFFEEF2FF),
                        onSelected: (_) => setState(() => awakenings = cnt),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    "อาการที่พบเมื่อคืน / ตอนเช้า:",
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: allSymptoms.map((sym) {
                      final bool sel = selectedSymptoms.contains(sym);
                      return FilterChip(
                        label: Text(sym, style: const TextStyle(fontSize: 11.5)),
                        selected: sel,
                        selectedColor: const Color(0xFFEEF2FF),
                        onSelected: (v) {
                          setState(() {
                            if (v) {
                              selectedSymptoms.add(sym);
                            } else {
                              selectedSymptoms.remove(sym);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      hintText: "หมายเหตุเพิ่มเติม (เช่น ดื่มกาแฟ, นอนดึก, คัดจมูก)",
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("ยกเลิก"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: SomnoColors.indigo,
                foregroundColor: Colors.white,
                elevation: 0,
              ),
              onPressed: () async {
                await session.addSleepDiaryEntry(SleepDiaryEntry(
                  id: 'diary_${DateTime.now().millisecondsSinceEpoch}',
                  createdAt: DateTime.now(),
                  linkedCsvFileName: linkedCsvFileName,
                  freshnessRating: freshness,
                  awakeningsCount: awakenings,
                  symptoms: selectedSymptoms.toList(),
                  note: noteCtrl.text.trim(),
                ));
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text("บันทึก"),
            ),
          ],
        );
      },
    ),
  );
}
