import 'package:flutter/material.dart';

import '../../data/models/sleep_history_record.dart';
import '../../data/models/sleep_measurements.dart';
import '../theme/app_colors.dart';

class HistoryTab extends StatelessWidget {
  final List<SleepHistoryRecord> historyList;
  final Future<void> Function() onRefresh;

  const HistoryTab({
    super.key,
    required this.historyList,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now().toIso8601String().split('T').first;
    final todayRecords = historyList.where((record) => record.dateStr == today);
    final hasToday = todayRecords.isNotEmpty;
    final summaryRecords = hasToday ? todayRecords : historyList;
    final scores = summaryRecords
        .map((record) => record.measurements?.score)
        .whereType<double>()
        .toList();
    final average = scores.isEmpty
        ? null
        : scores.reduce((a, b) => a + b) / scores.length;

    return ColoredBox(
      color: AppColors.slate50,
      child: RefreshIndicator(
        color: AppColors.navy,
        backgroundColor: AppColors.white,
        onRefresh: onRefresh,
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 14),
          itemCount: historyList.isEmpty ? 1 : historyList.length + 1,
          itemBuilder: (context, index) {
            if (historyList.isEmpty) {
              return const _HistoryPanel(
                accentColor: AppColors.slate400,
                child: Padding(
                  padding: EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'RIWAYAT SENSOR',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: AppColors.slate500,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Belum ada catatan. Riwayat akan terisi saat data sensor diterima.',
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.45,
                          color: AppColors.slate700,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            if (index == 0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SummaryHeaderCard(
                    hasToday: hasToday,
                    average: average,
                    scoredCount: scores.length,
                    summaryCount: summaryRecords.length,
                  ),
                  Align(
                    alignment: Alignment.topCenter,
                    child: Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(maxWidth: 640),
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          const Text(
                            'CATATAN SENSOR',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                              color: AppColors.slate600,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.white,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: AppColors.slate200,
                              ),
                            ),
                            child: Text(
                              '${historyList.length} rekaman',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.slate600,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            }

            final record = historyList[index - 1];
            return _HistoryRecordCard(record: record);
          },
        ),
      ),
    );
  }
}

class _SummaryHeaderCard extends StatelessWidget {
  final bool hasToday;
  final double? average;
  final int scoredCount;
  final int summaryCount;

  const _SummaryHeaderCard({
    required this.hasToday,
    required this.average,
    required this.scoredCount,
    required this.summaryCount,
  });

  @override
  Widget build(BuildContext context) {
    final tier = _ScoreTier.fromScore(average);
    final double ratio = average == null ? 0.0 : (average! / 100.0).clamp(0, 1);

    return _HistoryPanel(
      accentColor: tier.accent,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  Text(
                    hasToday ? 'RINGKASAN HARI INI' : 'RINGKASAN RIWAYAT',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                      color: AppColors.slate500,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: tier.badgeBg,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: tier.badgeBorder),
                    ),
                    child: Text(
                      average == null
                          ? 'Menunggu data'
                          : SleepMeasurements.category(average!),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: tier.badgeFg,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 6,
              runSpacing: 2,
              children: [
                Text(
                  average == null ? '—' : _scoreText(average!),
                  style: TextStyle(
                    fontSize: 30,
                    height: 1.05,
                    fontWeight: FontWeight.w800,
                    color: average == null ? AppColors.slate600 : tier.accent,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(bottom: 3),
                  child: Text(
                    '/ 100',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.slate500,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              height: 6,
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.slate200,
                borderRadius: BorderRadius.circular(2),
              ),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: ratio,
                child: Container(
                  decoration: BoxDecoration(
                    color: tier.accent,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.only(top: 10),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.slate200)),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                  final stackVertically =
                      constraints.maxWidth < 250 || textScale > 1.45;
                  final statusCell = _SummaryStatItem(
                    label: 'STATUS',
                    value: average == null
                        ? 'Belum lengkap'
                        : SleepMeasurements.category(average!),
                  );
                  final countCell = _SummaryStatItem(
                    label: 'TERHITUNG',
                    value: '$scoredCount dari $summaryCount catatan',
                  );

                  if (stackVertically) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        statusCell,
                        const SizedBox(height: 8),
                        countCell,
                      ],
                    );
                  }

                  return IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: statusCell),
                        Container(
                          width: 1,
                          margin: const EdgeInsets.symmetric(horizontal: 12),
                          color: AppColors.slate200,
                        ),
                        Expanded(child: countCell),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryStatItem extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryStatItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.7,
            color: AppColors.slate500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: AppColors.navy,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _HistoryRecordCard extends StatelessWidget {
  final SleepHistoryRecord record;

  const _HistoryRecordCard({required this.record});

  @override
  Widget build(BuildContext context) {
    final measurements = record.measurements;
    final score = measurements?.score;
    final sound = measurements?.sound;
    final gas = measurements?.gas;
    final motion = measurements?.motion;
    final rawSound = record.soundLevel;
    final tier = _ScoreTier.fromScore(score);

    final metricItems = <(String, String)>[
      (
        'Gerakan',
        motion == null
            ? '${record.pirCount} (data lama)'
            : '$motion gerakan/menit',
      ),
      ('Tanpa gerakan', _reading(measurements?.efficiency, '%')),
      (
        'Kebisingan',
        sound == null && rawSound != null
            ? '$rawSound ADC'
            : _reading(sound, 'dBA estimasi'),
      ),
      (
        'Suhu',
        _reading(
          measurements?.temperature ??
              (measurements == null ? record.temp : null),
          '°C',
        ),
      ),
      (
        'Kelembapan',
        _reading(
          measurements?.humidity ?? (measurements == null ? record.hum : null),
          '% RH',
        ),
      ),
      (
        'Respons gas',
        gas == null && measurements == null
            ? '${record.gasRaw} ADC'
            : _reading(gas, 'ppm estimasi'),
      ),
    ];

    return _HistoryPanel(
      accentColor: tier.accent,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: PageStorageKey(record.id ?? record.timestamp),
          shape: const Border(),
          collapsedShape: const Border(),
          tilePadding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          title: Text(
            '${record.dateStr}  |  ${record.timeStr}',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: tier.badgeBg,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: tier.badgeBorder),
                  ),
                  child: Text(
                    score == null ? 'Tanpa skor' : '${_scoreText(score)} / 100',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: tier.badgeFg,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                Text(
                  score == null
                      ? 'Skor belum tersedia'
                      : SleepMeasurements.category(score),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.slate600,
                  ),
                ),
              ],
            ),
          ),
          children: [
            Container(height: 1, color: AppColors.slate200),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                final useTwoCols =
                    constraints.maxWidth >= 320 && textScale <= 1.35;

                if (!useTwoCols) {
                  return Column(
                    children: [
                      for (int i = 0; i < metricItems.length; i++) ...[
                        _MetricCell(
                          label: metricItems[i].$1,
                          value: metricItems[i].$2,
                        ),
                        if (i < metricItems.length - 1)
                          const SizedBox(height: 6),
                      ],
                    ],
                  );
                }

                final rows = <Widget>[];
                for (int i = 0; i < metricItems.length; i += 2) {
                  rows.add(
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _MetricCell(
                              label: metricItems[i].$1,
                              value: metricItems[i].$2,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: i + 1 < metricItems.length
                                ? _MetricCell(
                                    label: metricItems[i + 1].$1,
                                    value: metricItems[i + 1].$2,
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ),
                    ),
                  );
                  if (i + 2 < metricItems.length) {
                    rows.add(const SizedBox(height: 8));
                  }
                }
                return Column(children: rows);
              },
            ),
            if (measurements != null) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _ActuatorTag(
                    label: 'Kipas',
                    active: record.fanActive,
                  ),
                  _ActuatorTag(
                    label: 'Lampu',
                    active: record.lampActive,
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MetricCell extends StatelessWidget {
  final String label;
  final String value;

  const _MetricCell({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.slate50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: AppColors.slate500,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActuatorTag extends StatelessWidget {
  final String label;
  final bool active;

  const _ActuatorTag({required this.label, required this.active});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: active ? const Color(0xFFF0FDFA) : AppColors.slate100,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: active ? const Color(0xFF99F6E4) : AppColors.slate200,
        ),
      ),
      child: Text(
        '$label: ${active ? 'Menyala' : 'Mati'}',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: active ? const Color(0xFF0F766E) : AppColors.slate600,
        ),
      ),
    );
  }
}

class _ScoreTier {
  final Color accent;
  final Color badgeBg;
  final Color badgeBorder;
  final Color badgeFg;

  const _ScoreTier({
    required this.accent,
    required this.badgeBg,
    required this.badgeBorder,
    required this.badgeFg,
  });

  factory _ScoreTier.fromScore(double? score) {
    if (score == null) {
      return const _ScoreTier(
        accent: AppColors.slate400,
        badgeBg: AppColors.slate100,
        badgeBorder: AppColors.slate200,
        badgeFg: AppColors.slate600,
      );
    }
    if (score >= 80) {
      return const _ScoreTier(
        accent: Color(0xFF0F766E),
        badgeBg: Color(0xFFF0FDFA),
        badgeBorder: Color(0xFF99F6E4),
        badgeFg: Color(0xFF0F766E),
      );
    }
    if (score >= 60) {
      return const _ScoreTier(
        accent: Color(0xFFB45309),
        badgeBg: Color(0xFFFFFBEB),
        badgeBorder: Color(0xFFFDE68A),
        badgeFg: Color(0xFFB45309),
      );
    }
    return const _ScoreTier(
      accent: Color(0xFFBE123C),
      badgeBg: Color(0xFFFFF1F2),
      badgeBorder: Color(0xFFFECDD3),
      badgeFg: Color(0xFFBE123C),
    );
  }
}

String _reading(double? value, String unit) => value == null
    ? '—'
    : '${value.toStringAsFixed(1).replaceAll('.', ',')} $unit';

String _scoreText(double score) =>
    ((score * 100 + 1e-8).floor() / 100).toString().replaceAll('.', ',');

class _HistoryPanel extends StatelessWidget {
  final Widget child;
  final Color accentColor;

  const _HistoryPanel({required this.child, required this.accentColor});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(maxWidth: 640),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        decoration: BoxDecoration(
          color: AppColors.white,
          border: Border.all(color: AppColors.slate200),
          borderRadius: BorderRadius.circular(12),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(color: accentColor, width: 4),
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
