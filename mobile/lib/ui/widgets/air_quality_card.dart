import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'precision_speedometer.dart';

class AirQualityCard extends StatelessWidget {
  final AnimationController gasAnimController;
  final Animation<double> gasAnimation;
  final int gasRaw;
  final double gasPpm;
  final bool preheating;
  final bool smokeHazard;
  final bool isConnected;

  const AirQualityCard({
    super.key,
    required this.gasAnimController,
    required this.gasAnimation,
    required this.gasRaw,
    this.gasPpm = 0.0,
    this.preheating = false,
    required this.smokeHazard,
    required this.isConnected,
  });

  @override
  Widget build(BuildContext context) {
    final bool isHazard = !preheating && (smokeHazard || gasPpm > 100.0);
    final bool isOffline = !isConnected || gasRaw <= 0;

    final (gasLabel, gasFg, gasBg) = isOffline
        ? ('Tidak Aktif', AppColors.slate500, AppColors.slate100)
        : (preheating
              ? ('Pre-heating', AppColors.amber, AppColors.amberSoft)
              : (gasPpm > 300.0
                    ? ('Respons tinggi', AppColors.red, AppColors.redSoft)
                    : (gasPpm > 100.0
                          ? ('Respons sedang', AppColors.amber, AppColors.amberSoft)
                          : ('Respons rendah', AppColors.green, AppColors.greenSoft))));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isHazard ? AppColors.redBorder : AppColors.slate200,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x060F172A),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: Row(
                  children: [
                    Icon(
                      Icons.air_rounded,
                      size: 15,
                      color: AppColors.slate600,
                    ),
                    SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'KUALITAS UDARA (MQ-135)',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppColors.slate500,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: gasBg,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  gasLabel,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: gasFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          AnimatedBuilder(
            animation: gasAnimController,
            builder: (context, _) {
              final double currentVal = gasAnimController.isAnimating
                  ? gasAnimation.value
                  : gasRaw.toDouble();

              return SizedBox(
                width: 145,
                height: 100,
                child: CustomPaint(
                  painter: PrecisionSpeedometerPainter(
                    value: currentVal,
                    min: 0.0,
                    max: 4095.0,
                    unit: 'ADC',
                    marks: const [0, 1000, 2000, 3000, 4000],
                    activeColor: isHazard
                        ? const Color(0xFFE11D48)
                        : const Color(0xFF10B981),
                    invertedColors: true,
                  ),
                ),
              );
            },
          ),
          if (isConnected && gasPpm > 0)
            Text(
              'Estimasi: ${gasPpm.toStringAsFixed(1).replaceAll('.', ',')} ppm',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.slate600,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
        ],
      ),
    );
  }
}
