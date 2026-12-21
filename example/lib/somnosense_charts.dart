import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:mdsflutter_example/sleep_analytics.dart';
import 'package:mdsflutter_example/somnosense_theme.dart';

/// Draws the mini coral ECG sparkline inside the Heart Rate card on Night Mode.
/// Uses real Movesense [samples] when available, or a subtle flat/demo baseline.
class EcgSparklinePainter extends CustomPainter {
  final List<double> samples;
  final bool showDemoWave;

  const EcgSparklinePainter({
    required this.samples,
    this.showDemoWave = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Paint stroke = Paint()
      ..color = SomnoColors.coral
      ..strokeWidth = 1.65
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final Path path = Path();

    if (samples.length >= 10) {
      final int start = samples.length > 100 ? samples.length - 100 : 0;
      final List<double> view = samples.sublist(start);
      double minV = view.first;
      double maxV = view.first;
      for (final v in view) {
        if (v < minV) minV = v;
        if (v > maxV) maxV = v;
      }
      double range = maxV - minV;
      if (range < 50) range = 50;

      for (int i = 0; i < view.length; i++) {
        final double x = (i / (view.length - 1)) * size.width;
        final double norm = (view[i] - minV) / range;
        final double y = size.height - 3 - norm * (size.height - 6);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, stroke);
      return;
    }

    if (showDemoWave) {
      // Crisp synthetic QRS wave matching the SomnoSense mockup
      const List<List<double>> beat = [
        [0, 0.58],
        [0.14, 0.58],
        [0.19, 0.51],
        [0.25, 0.58],
        [0.33, 0.58],
        [0.37, 0.66],
        [0.43, 0.10],
        [0.48, 0.88],
        [0.54, 0.58],
        [0.64, 0.58],
        [0.72, 0.43],
        [0.80, 0.58],
        [1.0, 0.58],
      ];
      const int cycles = 4;
      final double cycleW = size.width / cycles;
      for (int c = 0; c < cycles; c++) {
        final double ox = c * cycleW;
        for (int i = 0; i < beat.length; i++) {
          final double x = ox + beat[i][0] * cycleW;
          final double y = beat[i][1] * size.height;
          if (c == 0 && i == 0) {
            path.moveTo(x, y);
          } else {
            path.lineTo(x, y);
          }
        }
      }
      canvas.drawPath(path, stroke);
    } else {
      // Calm waiting dashed baseline when ECG isn't streaming yet
      final Paint idlePaint = Paint()
        ..color = const Color(0x55FB7185)
        ..strokeWidth = 1.4
        ..style = PaintingStyle.stroke;
      final double midY = size.height * 0.55;
      double x = 0;
      while (x < size.width) {
        canvas.drawLine(
          Offset(x, midY),
          Offset(math.min(x + 6, size.width), midY),
          idlePaint,
        );
        x += 10;
      }
    }
  }

  @override
  bool shouldRepaint(covariant EcgSparklinePainter oldDelegate) => true;
}

/// Draws the dark Night Mode trend chart (supports SpO2 70..100 with 90% threshold,
/// live Movesense ECG waveform, or live Movesense HR trend).
class NightTrendChartPainter extends CustomPainter {
  final List<double> values;
  final double minVal;
  final double maxVal;
  final double? thresholdValue;
  final Color lineColor;
  final List<double> yTicks;
  final List<String> xLabels;
  final String emptyMessage;

  const NightTrendChartPainter({
    required this.values,
    required this.minVal,
    required this.maxVal,
    required this.lineColor,
    required this.yTicks,
    required this.xLabels,
    this.thresholdValue,
    this.emptyMessage = "รอรับสัญญาณจากอุปกรณ์...",
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double padL = 32;
    const double padR = 8;
    const double padT = 10;
    const double padB = 22;
    final double plotW = size.width - padL - padR;
    final double plotH = size.height - padT - padB;
    if (plotW <= 10 || plotH <= 10) return;

    double yMap(double v) {
      final double clamped = v.clamp(minVal, maxVal);
      return padT + ((maxVal - clamped) / (maxVal - minVal)) * plotH;
    }

    // Horizontal gridlines & Y-axis ticks
    for (final tick in yTicks) {
      final double y = yMap(tick);
      final bool isThresh =
          thresholdValue != null && (tick - thresholdValue!).abs() < 0.01;

      if (isThresh) {
        final Paint dashPaint = Paint()
          ..color = SomnoColors.coral
          ..strokeWidth = 1.2;
        double x = padL;
        while (x < size.width - padR) {
          canvas.drawLine(
            Offset(x, y),
            Offset(math.min(x + 5, size.width - padR), y),
            dashPaint,
          );
          x += 8;
        }
      } else {
        final Paint gridPaint = Paint()
          ..color = const Color(0x2494A3B8)
          ..strokeWidth = 0.9;
        canvas.drawLine(Offset(padL, y), Offset(size.width - padR, y), gridPaint);
      }

      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: tick.round().toString(),
          style: TextStyle(
            color: isThresh ? SomnoColors.coral : SomnoColors.nightSubtle,
            fontSize: 10,
            fontWeight: FontWeight.w600,
            fontFamily: 'monospace',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(padL - tp.width - 6, y - tp.height / 2));
    }

    // X-axis labels
    if (xLabels.length >= 2) {
      for (int i = 0; i < xLabels.length; i++) {
        final double frac = i / (xLabels.length - 1);
        final double x = padL + frac * plotW;
        final TextPainter tp = TextPainter(
          text: TextSpan(
            text: xLabels[i],
            style: const TextStyle(
              color: SomnoColors.nightSubtle,
              fontSize: 10,
              fontFamily: 'monospace',
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        double dx = x - tp.width / 2;
        if (i == 0) dx = padL;
        if (i == xLabels.length - 1) dx = size.width - padR - tp.width;
        tp.paint(canvas, Offset(dx, size.height - tp.height - 2));
      }
    }

    // Empty state
    if (values.length < 2) {
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: emptyMessage,
          style: const TextStyle(
            color: SomnoColors.nightMuted,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(padL + (plotW - tp.width) / 2, padT + (plotH - tp.height) / 2),
      );
      return;
    }

    // Shaded rose bands where values drop below threshold (e.g. SpO2 < 90%)
    if (thresholdValue != null) {
      final Paint bandPaint = Paint()..color = const Color(0x1DF43F5E);
      bool inDip = false;
      double startX = padL;
      for (int i = 0; i < values.length; i++) {
        final double x = padL + (i / (values.length - 1)) * plotW;
        if (values[i] < thresholdValue! && !inDip) {
          inDip = true;
          startX = x;
        } else if ((values[i] >= thresholdValue! || i == values.length - 1) &&
            inDip) {
          inDip = false;
          canvas.drawRect(
            Rect.fromLTWH(startX, padT, math.max(2, x - startX), plotH),
            bandPaint,
          );
        }
      }
    }

    // Main polyline & vertical gradient fill
    final Path linePath = Path();
    for (int i = 0; i < values.length; i++) {
      final double x = padL + (i / (values.length - 1)) * plotW;
      final double y = yMap(values[i]);
      if (i == 0) {
        linePath.moveTo(x, y);
      } else {
        linePath.lineTo(x, y);
      }
    }

    final Path areaPath = Path.from(linePath)
      ..lineTo(size.width - padR, padT + plotH)
      ..lineTo(padL, padT + plotH)
      ..close();

    final Paint fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color.fromRGBO(
            (lineColor.r * 255).round(),
            (lineColor.g * 255).round(),
            (lineColor.b * 255).round(),
            0.34,
          ),
          Color.fromRGBO(
            (lineColor.r * 255).round(),
            (lineColor.g * 255).round(),
            (lineColor.b * 255).round(),
            0.02,
          ),
        ],
      ).createShader(Rect.fromLTWH(padL, padT, plotW, plotH));

    canvas.drawPath(areaPath, fillPaint);

    final Paint linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(linePath, linePaint);
  }

  @override
  bool shouldRepaint(covariant NightTrendChartPainter oldDelegate) => true;
}

/// Draws the 4-zone AASM Semi-Circular AHI Gauge matching Phone 3 of SomnoSense AI.
class AhiSemiGaugePainter extends CustomPainter {
  final double? ahi;

  const AhiSemiGaugePainter({required this.ahi});

  @override
  void paint(Canvas canvas, Size size) {
    final double cx = size.width / 2;
    final double cy = size.height - 14;
    final double radius = math.min(size.width / 2 - 28, size.height - 28);
    final Rect rect = Rect.fromCircle(center: Offset(cx, cy), radius: radius);

    int activeIdx = -1;
    if (ahi != null) {
      if (ahi! < 5) {
        activeIdx = 0;
      } else if (ahi! < 15) {
        activeIdx = 1;
      } else if (ahi! < 30) {
        activeIdx = 2;
      } else {
        activeIdx = 3;
      }
    }

    const List<List<dynamic>> segments = [
      [180.0, 30.0, Color(0xFF10B981)], // Normal <5
      [215.0, 41.0, Color(0xFFFACC15)], // Mild 5-14
      [261.0, 51.0, Color(0xFFF97316)], // Moderate 15-29
      [317.0, 43.0, Color(0xFFEF4444)], // Severe >=30
    ];

    for (int i = 0; i < segments.length; i++) {
      final double startDeg = segments[i][0] as double;
      final double sweepDeg = segments[i][1] as double;
      final Color baseColor = segments[i][2] as Color;
      final bool isActive = i == activeIdx;

      final Paint arcPaint = Paint()
        ..color = isActive
            ? baseColor
            : Color.fromRGBO(
                (baseColor.r * 255).round(),
                (baseColor.g * 255).round(),
                (baseColor.b * 255).round(),
                0.28,
              )
        ..strokeWidth = 13
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        rect,
        startDeg * math.pi / 180.0,
        sweepDeg * math.pi / 180.0,
        false,
        arcPaint,
      );
    }

    // Indicator dot along the gauge arc when AHI is available
    if (ahi != null) {
      final double clamped = ahi!.clamp(0.0, 40.0);
      double deg;
      if (clamped < 5) {
        deg = 180 + (clamped / 5.0) * 30;
      } else if (clamped < 15) {
        deg = 215 + ((clamped - 5) / 10.0) * 41;
      } else if (clamped < 30) {
        deg = 261 + ((clamped - 15) / 15.0) * 51;
      } else {
        deg = 317 + ((clamped - 30) / 10.0) * 43;
      }
      final double rad = deg * math.pi / 180.0;
      final Offset pos = Offset(
        cx + radius * math.cos(rad),
        cy + radius * math.sin(rad),
      );
      final Color ringColor = activeIdx >= 0
          ? (segments[activeIdx][2] as Color)
          : SomnoColors.amber;

      canvas.drawCircle(pos, 9, Paint()..color = Colors.white);
      canvas.drawCircle(
        pos,
        9,
        Paint()
          ..color = ringColor
          ..strokeWidth = 3.5
          ..style = PaintingStyle.stroke,
      );
    }

    // Scale labels: 0, 15, 30+
    void drawLabel(String text, Offset pos, {bool center = true}) {
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: text,
          style: const TextStyle(
            color: Color(0xFF94A3B8),
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            fontFamily: 'monospace',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(
          center ? pos.dx - tp.width / 2 : pos.dx,
          pos.dy - tp.height / 2,
        ),
      );
    }

    drawLabel("0", Offset(cx - radius - 18, cy + 2));
    drawLabel("15", Offset(cx, cy - radius - 16));
    drawLabel("30+", Offset(cx + radius + 21, cy + 2));
  }

  @override
  bool shouldRepaint(covariant AhiSemiGaugePainter oldDelegate) =>
      oldDelegate.ahi != ahi;
}


/// Light-theme clinical trend chart for viewing full-night HR, Chest ACC, or ECG
/// inside the mobile Sleep Report tab (both live-finished and historical CSV files).
class ReportLineChartPainter extends CustomPainter {
  final List<double> values;
  final Color lineColor;
  final List<String> xLabels;
  final String unitSuffix;
  final double? fixedMin;
  final double? fixedMax;
  final String emptyMessage;

  const ReportLineChartPainter({
    required this.values,
    required this.lineColor,
    this.xLabels = const <String>[],
    this.unitSuffix = '',
    this.fixedMin,
    this.fixedMax,
    this.emptyMessage = 'ยังไม่มีข้อมูลสัญญาณในช่วงนี้',
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double padL = 36;
    const double padR = 10;
    const double padT = 10;
    const double padB = 22;
    final double plotW = size.width - padL - padR;
    final double plotH = size.height - padT - padB;
    if (plotW <= 10 || plotH <= 10) return;

    if (values.length < 2) {
      final tp = TextPainter(
        text: TextSpan(
          text: emptyMessage,
          style: const TextStyle(
            fontSize: 11.5,
            color: SomnoColors.textMuted,
            fontWeight: FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
      )..layout(maxWidth: plotW);
      tp.paint(
        canvas,
        Offset(padL + (plotW - tp.width) / 2, padT + (plotH - tp.height) / 2),
      );
      return;
    }

    double minV = fixedMin ?? values.first;
    double maxV = fixedMax ?? values.first;
    if (fixedMin == null || fixedMax == null) {
      for (final v in values) {
        if (fixedMin == null && v < minV) minV = v;
        if (fixedMax == null && v > maxV) maxV = v;
      }
      final double span = maxV - minV;
      if (span < 4) {
        minV -= 2;
        maxV += 2;
      } else {
        minV -= span * 0.08;
        maxV += span * 0.08;
      }
    }

    double yMap(double v) {
      final double c = v.clamp(minV, maxV);
      return padT + ((maxV - c) / (maxV - minV)) * plotH;
    }

    final gridPaint = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..strokeWidth = 0.8;

    final ticks = [maxV, (maxV + minV) / 2, minV];
    for (final t in ticks) {
      final double y = yMap(t);
      canvas.drawLine(Offset(padL, y), Offset(padL + plotW, y), gridPaint);
      final tp = TextPainter(
        text: TextSpan(
          text: '${t.round()}$unitSuffix',
          style: const TextStyle(
            fontSize: 9.5,
            color: SomnoColors.textMuted,
            fontFamily: 'monospace',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(padL - tp.width - 5, y - tp.height / 2));
    }

    final Path linePath = Path();
    final Path fillPath = Path();
    for (int i = 0; i < values.length; i++) {
      final double x = padL + (i / (values.length - 1)) * plotW;
      final double y = yMap(values[i]);
      if (i == 0) {
        linePath.moveTo(x, y);
        fillPath.moveTo(x, padT + plotH);
        fillPath.lineTo(x, y);
      } else {
        linePath.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }
    fillPath.lineTo(padL + plotW, padT + plotH);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withValues(alpha: 0.22),
          lineColor.withValues(alpha: 0.01),
        ],
      ).createShader(Rect.fromLTWH(padL, padT, plotW, plotH));
    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(linePath, strokePaint);

    if (xLabels.isNotEmpty) {
      for (int i = 0; i < xLabels.length; i++) {
        final double frac =
            xLabels.length == 1 ? 0.5 : i / (xLabels.length - 1);
        final tp = TextPainter(
          text: TextSpan(
            text: xLabels[i],
            style: const TextStyle(
              fontSize: 9.5,
              color: SomnoColors.textMuted,
              fontFamily: 'monospace',
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final double x =
            (padL + frac * plotW - tp.width / 2).clamp(padL, size.width - tp.width);
        tp.paint(canvas, Offset(x, padT + plotH + 5));
      }
    }
  }

  @override
  bool shouldRepaint(covariant ReportLineChartPainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.lineColor != lineColor;
}

/// Color-coded stepped Sleep Hypnogram (Awake / REM-like / Light / Deep)
/// derived from Chest ACC actigraphy + autonomic HR/HRV epochs.
class SleepHypnogramPainter extends CustomPainter {
  final List<SleepHypnogramEpoch> epochs;

  const SleepHypnogramPainter({required this.epochs});

  static Color colorForStage(int code) {
    switch (code) {
      case 0:
        return SomnoColors.amber; // Awake / Active
      case 1:
        return SomnoColors.sky; // REM-like / Variable
      case 2:
        return SomnoColors.indigoLight; // Light
      case 3:
      default:
        return SomnoColors.indigoDeep; // Deep / Restful
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    const double padL = 44;
    const double padR = 8;
    const double padT = 8;
    const double padB = 22;
    final double plotW = size.width - padL - padR;
    final double plotH = size.height - padT - padB;
    if (plotW <= 10 || plotH <= 10) return;

    const List<String> stageLabels = ['ตื่น', 'REM', 'หลับตื้น', 'หลับลึก'];
    final double rowH = plotH / 4.0;

    final gridPaint = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..strokeWidth = 0.7;

    for (int r = 0; r < 4; r++) {
      final double yCenter = padT + r * rowH + rowH / 2;
      canvas.drawLine(
        Offset(padL, padT + (r + 1) * rowH),
        Offset(padL + plotW, padT + (r + 1) * rowH),
        gridPaint,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: stageLabels[r],
          style: const TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w600,
            color: SomnoColors.textMuted,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(padL - tp.width - 6, yCenter - tp.height / 2));
    }

    if (epochs.isEmpty) {
      final tp = TextPainter(
        text: const TextSpan(
          text: 'ต้องบันทึกต่อเนื่องเพื่อสร้าง Hypnogram',
          style: TextStyle(fontSize: 11, color: SomnoColors.textMuted),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(padL + (plotW - tp.width) / 2, padT + (plotH - tp.height) / 2),
      );
      return;
    }

    final double barW = plotW / epochs.length;
    for (int i = 0; i < epochs.length; i++) {
      final int st = epochs[i].stageCode.clamp(0, 3);
      final double x = padL + i * barW;
      final double top = padT + st * rowH + 3;
      final double h = math.max(6.0, rowH - 6);
      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, top, math.max(barW + 0.4, 2.0), h),
        const Radius.circular(2.5),
      );
      canvas.drawRRect(rrect, Paint()..color = colorForStage(st));
    }

    // X-axis start / mid / end time labels
    final indices = epochs.length >= 3
        ? [0, epochs.length ~/ 2, epochs.length - 1]
        : [0];
    for (int k = 0; k < indices.length; k++) {
      final ep = epochs[indices[k]];
      final String lbl = ep.label.length >= 5 ? ep.label.substring(0, 5) : ep.label;
      final double frac =
          indices.length == 1 ? 0.0 : k / (indices.length - 1);
      final tp = TextPainter(
        text: TextSpan(
          text: lbl,
          style: const TextStyle(
            fontSize: 9.5,
            color: SomnoColors.textMuted,
            fontFamily: 'monospace',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final double x =
          (padL + frac * plotW - tp.width / 2).clamp(padL, size.width - tp.width);
      tp.paint(canvas, Offset(x, padT + plotH + 5));
    }
  }

  @override
  bool shouldRepaint(covariant SleepHypnogramPainter oldDelegate) =>
      oldDelegate.epochs != epochs;
}
