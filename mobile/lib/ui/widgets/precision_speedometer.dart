import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class PrecisionSpeedometerPainter extends CustomPainter {
  final double value;
  final double min;
  final double max;
  final String unit;
  final List<double> marks;
  final Color activeColor;
  final bool invertedColors;

  PrecisionSpeedometerPainter({
    required this.value,
    required this.min,
    required this.max,
    required this.unit,
    required this.marks,
    required this.activeColor,
    this.invertedColors = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double maxByHeight = math.max(24.0, (size.height - 34.0));
    final double radius = math.min(size.width * 0.38, maxByHeight);
    const double arcStrokeWidth = 11.0;
    final Offset center = Offset(
      size.width / 2,
      (radius + arcStrokeWidth / 2) + 4.0,
    );

    const double startAngle = math.pi;
    const double totalAngle = math.pi;

    final double clampedVal = value.clamp(min, max);
    final double progress = (clampedVal - min) / (max - min);

    final List<Color> segmentColors = invertedColors
        ? const [
            Color(0xFF10B981),
            Color(0xFF84CC16),
            Color(0xFFEAB308),
            Color(0xFFF97316),
            Color(0xFFEF4444),
          ]
        : const [
            Color(0xFFEF4444),
            Color(0xFFF97316),
            Color(0xFFEAB308),
            Color(0xFF84CC16),
            Color(0xFF10B981),
          ];

    final int numSegments = segmentColors.length;
    final double segmentAngle = totalAngle / numSegments;
    const double gapAngle = 0.04;

    // 1. Background arc track
    final Paint trackBg = Paint()
      ..color = AppColors.slate100
      ..style = PaintingStyle.stroke
      ..strokeWidth = arcStrokeWidth;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      totalAngle,
      false,
      trackBg,
    );

    // 2. 5 colored segment blocks
    for (int i = 0; i < numSegments; i++) {
      final double segStart = startAngle + (i * segmentAngle) + (gapAngle / 2);
      final double segSweep = segmentAngle - gapAngle;

      final Paint segPaint = Paint()
        ..color = segmentColors[i]
        ..style = PaintingStyle.stroke
        ..strokeWidth = arcStrokeWidth;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        segStart,
        segSweep,
        false,
        segPaint,
      );
    }

    // 3. Pointer needle
    final double needleAngle = startAngle + (totalAngle * progress);
    final double needleLength = radius - 6.0;

    final double tipX = center.dx + needleLength * math.cos(needleAngle);
    final double tipY = center.dy + needleLength * math.sin(needleAngle);

    const double baseWidth = 4.5;
    final double perpAngle = needleAngle + (math.pi / 2);

    final double p1x = center.dx + baseWidth * math.cos(perpAngle);
    final double p1y = center.dy + baseWidth * math.sin(perpAngle);
    final double p2x = center.dx - baseWidth * math.cos(perpAngle);
    final double p2y = center.dy - baseWidth * math.sin(perpAngle);

    final Path needlePath = Path()
      ..moveTo(p1x, p1y)
      ..lineTo(tipX, tipY)
      ..lineTo(p2x, p2y)
      ..close();

    final Paint shadowPaint = Paint()
      ..color = const Color(0x1A0F172A)
      ..style = PaintingStyle.fill;
    final Path shadowPath = needlePath.shift(const Offset(0, 1.5));
    canvas.drawPath(shadowPath, shadowPaint);

    final Paint needlePaint = Paint()
      ..color = AppColors.navyMid
      ..style = PaintingStyle.fill;
    canvas.drawPath(needlePath, needlePaint);

    // 4. Pivot center circle
    final Paint pivotOuter = Paint()..color = AppColors.navyMid;
    canvas.drawCircle(center, 6.5, pivotOuter);

    final Paint pivotInnerHole = Paint()..color = AppColors.white;
    canvas.drawCircle(center, 2.8, pivotInnerHole);

    // 5. Value & unit text
    final String valString = (max > 100 && value >= 10)
        ? value.round().toString()
        : value.toStringAsFixed(1);

    final valueSpan = TextSpan(
      text: valString,
      style: const TextStyle(
        color: AppColors.navy,
        fontSize: 16,
        fontWeight: FontWeight.bold,
        letterSpacing: -0.5,
      ),
    );
    final valuePainter = TextPainter(
      text: valueSpan,
      textDirection: TextDirection.ltr,
    )..layout();

    final unitSpan = TextSpan(
      text: ' $unit',
      style: const TextStyle(
        color: AppColors.slate500,
        fontSize: 10,
        fontWeight: FontWeight.bold,
      ),
    );
    final unitPainter = TextPainter(
      text: unitSpan,
      textDirection: TextDirection.ltr,
    )..layout();

    final double totalTextWidth = valuePainter.width + unitPainter.width;
    final double textY = center.dy + 7.0;

    valuePainter.paint(
      canvas,
      Offset(center.dx - (totalTextWidth / 2), textY),
    );

    unitPainter.paint(
      canvas,
      Offset(
        center.dx - (totalTextWidth / 2) + valuePainter.width,
        textY + valuePainter.height - unitPainter.height - 1,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant PrecisionSpeedometerPainter oldDelegate) {
    return oldDelegate.value != value ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.invertedColors != invertedColors;
  }
}
