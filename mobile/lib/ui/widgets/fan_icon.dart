import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Ikon Kipas / Baling-Baling Elektrik Proporsional & Bersih
class FanIcon extends StatelessWidget {
  final double size;
  final Color color;

  const FanIcon({super.key, this.size = 26, required this.color});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _FanIconPainter(color: color),
    );
  }
}

class _FanIconPainter extends CustomPainter {
  final Color color;

  _FanIconPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = size.width / 2;

    final Paint bladePaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // 4 bilah baling-baling kipas aerodinamis yang melengkung rapi
    const int bladeCount = 4;
    for (int i = 0; i < bladeCount; i++) {
      final double angle = i * (math.pi / 2);
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);

      final Path bladePath = Path();
      bladePath.moveTo(0, 0);
      bladePath.cubicTo(
        radius * 0.45, -radius * 0.18,
        radius * 0.95, radius * 0.10,
        radius * 0.90, radius * 0.52,
      );
      bladePath.cubicTo(
        radius * 0.60, radius * 0.72,
        radius * 0.20, radius * 0.35,
        0, 0,
      );
      bladePath.close();

      canvas.drawPath(bladePath, bladePaint);
      canvas.restore();
    }

    // Poros tengah kipas (Center Hub)
    final Paint hubOuter = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius * 0.25, hubOuter);

    final Paint hubInner = Paint()
      ..color = color.computeLuminance() > 0.5
          ? const Color(0xFF0A0A0A)
          : Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius * 0.12, hubInner);
  }

  @override
  bool shouldRepaint(covariant _FanIconPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
