import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'precision_speedometer.dart';

class TwinClimateGauges extends StatelessWidget {
  final AnimationController tempAnimController;
  final Animation<double> tempAnimation;
  final double temp;
  final AnimationController humAnimController;
  final Animation<double> humAnimation;
  final double hum;
  final bool isConnected;

  const TwinClimateGauges({
    super.key,
    required this.tempAnimController,
    required this.tempAnimation,
    required this.temp,
    required this.humAnimController,
    required this.humAnimation,
    required this.hum,
    required this.isConnected,
  });

  @override
  Widget build(BuildContext context) {
    final tempStatus = _resolveTempStatus();
    final humStatus = _resolveHumStatus();

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _GaugeCard(
              title: 'SUHU KAMAR',
              controller: tempAnimController,
              animation: tempAnimation,
              value: temp,
              min: 0.0,
              max: 50.0,
              unit: '°C',
              marks: const [0, 10, 20, 30, 40, 50],
              activeColor: (temp > 27.0 || temp < 16.0)
                  ? AppColors.red
                  : (temp >= 18.0 && temp <= 25.8
                        ? AppColors.green
                        : AppColors.amber),
              label: tempStatus.$1,
              fgColor: tempStatus.$2,
              bgColor: tempStatus.$3,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _GaugeCard(
              title: 'KELEMBAPAN',
              controller: humAnimController,
              animation: humAnimation,
              value: hum,
              min: 0.0,
              max: 100.0,
              unit: '%',
              marks: const [0, 20, 40, 60, 80, 100],
              activeColor: (hum > 60.0 || hum < 30.0)
                  ? AppColors.red
                  : (hum <= 50.0 ? AppColors.green : AppColors.amber),
              label: humStatus.$1,
              fgColor: humStatus.$2,
              bgColor: humStatus.$3,
            ),
          ),
        ],
      ),
    );
  }

  (String, Color, Color) _resolveTempStatus() {
    if (!isConnected || temp <= 0.0) {
      return ('Tidak Aktif', AppColors.slate500, AppColors.slate100);
    }
    if (temp > 27.0) return ('Panas', AppColors.red, AppColors.redSoft);
    if (temp < 16.0) {
      return ('Terlalu dingin', AppColors.blue, AppColors.blueSoft);
    }
    if (temp >= 18.0 && temp <= 25.8) {
      return ('Nyaman', AppColors.green, AppColors.greenSoft);
    }
    return ('Kurang nyaman', AppColors.amber, AppColors.amberSoft);
  }

  (String, Color, Color) _resolveHumStatus() {
    if (!isConnected || hum <= 0.0) {
      return ('Tidak Aktif', AppColors.slate500, AppColors.slate100);
    }
    if (hum > 60.0) {
      return ('Terlalu lembap', AppColors.red, AppColors.redSoft);
    }
    if (hum < 30.0) {
      return ('Terlalu kering', AppColors.red, AppColors.redSoft);
    }
    if (hum <= 50.0) return ('Nyaman', AppColors.green, AppColors.greenSoft);
    return ('Cukup nyaman', AppColors.amber, AppColors.amberSoft);
  }
}

class _GaugeCard extends StatelessWidget {
  final String title;
  final AnimationController controller;
  final Animation<double> animation;
  final double value;
  final double min;
  final double max;
  final String unit;
  final List<double> marks;
  final Color activeColor;
  final String label;
  final Color fgColor;
  final Color bgColor;

  const _GaugeCard({
    required this.title,
    required this.controller,
    required this.animation,
    required this.value,
    required this.min,
    required this.max,
    required this.unit,
    required this.marks,
    required this.activeColor,
    required this.label,
    required this.fgColor,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.slate200),
        boxShadow: const [
          BoxShadow(
            color: Color(0x060F172A),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: AppColors.slate500,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 3),
          AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              final double currentVal = controller.isAnimating
                  ? animation.value
                  : value;

              return ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 142),
                child: SizedBox(
                  width: double.infinity,
                  height: 92,
                  child: CustomPaint(
                    painter: PrecisionSpeedometerPainter(
                      value: currentVal,
                      min: min,
                      max: max,
                      unit: unit,
                      marks: marks,
                      activeColor: activeColor,
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: fgColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
