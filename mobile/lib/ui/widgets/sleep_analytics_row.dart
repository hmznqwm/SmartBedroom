import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class SleepAnalyticsRow extends StatelessWidget {
  final int pirCount;
  final int soundLevel;
  final double soundDba;
  final bool isConnected;

  const SleepAnalyticsRow({
    super.key,
    required this.pirCount,
    required this.soundLevel,
    this.soundDba = 0.0,
    required this.isConnected,
  });

  @override
  Widget build(BuildContext context) {
    final String soundValueText = soundDba > 0.0
        ? '${soundDba.toStringAsFixed(1).replaceAll('.', ',')} dBA'
        : '$soundLevel ADC';

    final (pirLabel, pirFg, pirBg) = !isConnected
        ? ('Tidak Aktif', AppColors.slate500, AppColors.slate100)
        : (pirCount == 0
              ? ('Tanpa gerakan', AppColors.green, AppColors.greenSoft)
              : (pirCount <= 2
                    ? ('Gerakan ringan', AppColors.amber, AppColors.amberSoft)
                    : ('Gerakan sering', AppColors.red, AppColors.redSoft)));

    final bool soundOffline =
        !isConnected || (soundDba <= 0.0 && soundLevel <= 0);
    final (soundLabel, soundFg, soundBg) = soundOffline
        ? ('Tidak Aktif', AppColors.slate500, AppColors.slate100)
        : (soundDba > 40.0
              ? ('Suara tinggi', AppColors.red, AppColors.redSoft)
              : (soundDba >= 30.0
                    ? ('Sinyal sedang', AppColors.amber, AppColors.amberSoft)
                    : ('Sinyal rendah', AppColors.green, AppColors.greenSoft)));

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _MetricTile(
              title: 'GERAKAN (PIR)',
              value: '$pirCount Kali',
              badgeLabel: pirLabel,
              badgeFg: pirFg,
              badgeBg: pirBg,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _MetricTile(
              title: 'SUARA (FC-04)',
              value: soundValueText,
              badgeLabel: soundLabel,
              badgeFg: soundFg,
              badgeBg: soundBg,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String title;
  final String value;
  final String badgeLabel;
  final Color badgeFg;
  final Color badgeBg;

  const _MetricTile({
    required this.title,
    required this.value,
    required this.badgeLabel,
    required this.badgeFg,
    required this.badgeBg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: AppColors.slate500,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.navy,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              badgeLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: badgeFg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
