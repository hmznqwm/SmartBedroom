import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_sleep_app/data/models/sleep_history_record.dart';
import 'package:smart_sleep_app/data/models/sleep_measurements.dart';
import 'package:smart_sleep_app/ui/screens/history_tab.dart';

const readings = <String, dynamic>{
  'motion_per_min': 0,
  'se_percent': 85.0,
  'sound_dba': 29.9,
  'temp': 25.8,
  'hum': 50.0,
  'gas_ppm': 100,
};

void main() {
  test('Scores the sensor boundaries using the specified weights', () {
    double? score(Map<String, dynamic> changes) =>
        SleepMeasurements.fromJson({...readings, ...changes}).score;

    expect(score({}), 100);
    expect(score({'motion_per_min': 2}), 86.5);
    expect(score({'motion_per_min': 3}), 68.5);
    expect(score({'sound_dba': 30}), 93);
    expect(score({'sound_dba': 40}), 93);
    expect(score({'sound_dba': 40.1}), 85);
    expect(score({'temp': 25.9}), 94.75);
    expect(score({'temp': 27.1}), 88.75);
    expect(score({'hum': 60}), 97.5);
    expect(score({'gas_ppm': 300}), 96);
    expect(score({'gas_ppm': 301}), 92);
    expect(score({'preheating': true}), isNull);
    expect(score({'score_ready': false}), isNull);
    expect(score({'sound_dba': null, 'sound_raw': 2000}), isNull);
    expect(SleepMeasurements.category(80), 'Indeks tinggi');
    expect(SleepMeasurements.category(60), 'Indeks sedang');
    expect(SleepMeasurements.category(59.99), 'Indeks rendah');
  });

  testWidgets(
    'History fits a narrow screen and summarizes only scored records',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(300, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final completed = SleepHistoryRecord.fromJson({
        'id': 2,
        'dateStr': '2026-11-24',
        'timeStr': '06:00:00',
        'measurements': readings,
      });
      final saved = SleepHistoryRecord.fromMap(completed.toMap());
      expect(saved.measurements?.score, 100);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.8)),
              child: HistoryTab(
                historyList: [
                  saved,
                  SleepHistoryRecord.fromMap({
                    'id': 1,
                    'dateStr': '2026-11-24',
                    'timeStr': '05:00:00',
                  }),
                ],
                onRefresh: () async {},
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('1 dari 2 catatan'), findsOneWidget);
      expect(tester.takeException(), isNull);
      final firstRecord = find.textContaining('06:00:00');
      await tester.scrollUntilVisible(firstRecord, 120);
      await tester.pumpAndSettle();
      await tester.ensureVisible(firstRecord);
      await tester.pumpAndSettle();
      await tester.tap(firstRecord);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('29,9 dBA estimasi'), 80);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'HistoryTab uses flat instrument layout without gradients or circular indicators',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HistoryTab(historyList: const [], onRefresh: () async {}),
          ),
        ),
      );
      expect(find.textContaining('Belum ada catatan'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final scored = SleepHistoryRecord.fromJson({
        'id': 10,
        'dateStr': '2026-11-24',
        'timeStr': '06:30:00',
        'fanActive': false,
        'lampActive': true,
        'measurements': readings,
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HistoryTab(historyList: [scored], onRefresh: () async {}),
          ),
        ),
      );

      expect(find.text('RINGKASAN RIWAYAT'), findsOneWidget);
      expect(find.text('1 rekaman'), findsOneWidget);
      expect(find.text('TERHITUNG'), findsOneWidget);
      expect(find.text('STATUS'), findsOneWidget);

      final containers = tester
          .widgetList<Container>(find.byType(Container))
          .toList();
      for (final c in containers) {
        final dec = c.decoration;
        if (dec is BoxDecoration) {
          expect(dec.gradient, isNull);
          expect(dec.shape, isNot(BoxShape.circle));
        }
      }
      expect(tester.takeException(), isNull);
    },
  );
}
