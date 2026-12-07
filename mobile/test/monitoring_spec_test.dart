import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_sleep_app/data/models/sleep_telemetry.dart';
import 'package:smart_sleep_app/ui/screens/monitoring_tab.dart';
import 'package:smart_sleep_app/ui/widgets/air_quality_card.dart';
import 'package:smart_sleep_app/ui/widgets/sleep_analytics_row.dart';
import 'package:smart_sleep_app/ui/widgets/twin_climate_gauges.dart';

void main() {
  test('SleepTelemetryData parses TestBuzzerDanLED JSON and computes weighted score', () {
    final telemetry = SleepTelemetryData.fromJson({
      'valid': true,
      'relay': true,
      'lamp': false,
      'buzzer': false,
      'temp': 25.8,
      'hum': 50.0,
      'pir_count': 0,
      'motion_per_min': 0,
      'sound': 152,
      'sound_raw': 152,
      'sound_dba': 26.1,
      'gas': 425,
      'gas_raw': 425,
      'gas_ppm': 78.5,
      'preheating': false,
    });

    expect(telemetry.relayState, true);
    expect(telemetry.soundDba, 26.1);
    expect(telemetry.preheating, false);
    expect(telemetry.measurements?.score, 100.0);
  });

  testWidgets('TwinClimateGauges follows Spesifikasi Monitoring thresholds', (
    tester,
  ) async {
    final vsync = tester;
    final c1 = AnimationController(vsync: vsync, duration: Duration.zero);
    final c2 = AnimationController(vsync: vsync, duration: Duration.zero);
    addTearDown(() {
      c1.dispose();
      c2.dispose();
    });

    Future<void> pumpClimate(double temp, double hum) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TwinClimateGauges(
              tempAnimController: c1,
              tempAnimation: AlwaysStoppedAnimation(temp),
              temp: temp,
              humAnimController: c2,
              humAnimation: AlwaysStoppedAnimation(hum),
              hum: hum,
              isConnected: true,
            ),
          ),
        ),
      );
    }

    await pumpClimate(25.8, 50.0);
    expect(find.text('Nyaman'), findsNWidgets(2));

    await pumpClimate(25.9, 60.0);
    expect(find.text('Kurang nyaman'), findsOneWidget);
    expect(find.text('Cukup nyaman'), findsOneWidget);

    await pumpClimate(27.1, 60.1);
    expect(find.text('Panas'), findsOneWidget);
    expect(find.text('Terlalu lembap'), findsOneWidget);

    await pumpClimate(15.9, 29.9);
    expect(find.text('Terlalu dingin'), findsOneWidget);
    expect(find.text('Terlalu kering'), findsOneWidget);
  });

  testWidgets('SleepAnalyticsRow follows Spesifikasi Monitoring PIR and dBA rules', (
    tester,
  ) async {
    Future<void> pumpAnalytics(int pir, double dba) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SleepAnalyticsRow(
              pirCount: pir,
              soundLevel: 150,
              soundDba: dba,
              isConnected: true,
            ),
          ),
        ),
      );
    }

    await pumpAnalytics(0, 29.9);
    expect(find.text('Tanpa gerakan'), findsOneWidget);
    expect(find.text('Sinyal rendah'), findsOneWidget);
    expect(find.text('29,9 dBA'), findsOneWidget);

    await pumpAnalytics(2, 35.0);
    expect(find.text('Gerakan ringan'), findsOneWidget);
    expect(find.text('Sinyal sedang'), findsOneWidget);

    await pumpAnalytics(3, 40.1);
    expect(find.text('Gerakan sering'), findsOneWidget);
    expect(find.text('Suara tinggi'), findsOneWidget);
  });

  testWidgets('AirQualityCard follows Spesifikasi Monitoring ppm and preheating rules', (
    tester,
  ) async {
    final c = AnimationController(vsync: tester, duration: Duration.zero);
    addTearDown(c.dispose);

    Future<void> pumpAir(double ppm, {bool preheating = false}) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AirQualityCard(
              gasAnimController: c,
              gasAnimation: const AlwaysStoppedAnimation(400),
              gasRaw: 400,
              gasPpm: ppm,
              preheating: preheating,
              smokeHazard: ppm > 100.0 && !preheating,
              isConnected: true,
            ),
          ),
        ),
      );
    }

    await pumpAir(400, preheating: true);
    expect(find.text('Pre-heating'), findsOneWidget);

    await pumpAir(100.0);
    expect(find.text('Respons rendah'), findsOneWidget);

    await pumpAir(200.0);
    expect(find.text('Respons sedang'), findsOneWidget);

    await pumpAir(301.0);
    expect(find.text('Respons tinggi'), findsOneWidget);
  });

  testWidgets(
    'MonitoringTab renders cleanly in monochrome without overflow on narrow screens',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(300, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final c1 = AnimationController(vsync: tester, duration: Duration.zero);
      final c2 = AnimationController(vsync: tester, duration: Duration.zero);
      final c3 = AnimationController(vsync: tester, duration: Duration.zero);
      addTearDown(() {
        c1.dispose();
        c2.dispose();
        c3.dispose();
      });

      final telemetry = SleepTelemetryData.fromJson({
        'valid': true,
        'relay': true,
        'lamp': true,
        'auto_mode': true,
        'alarm_enabled': true,
        'alarm_ringing': true,
        'alarm_hour': 5,
        'alarm_min': 30,
        'clock_synced': true,
        'esp_hour': 5,
        'esp_min': 30,
        'temp': 28.5,
        'hum': 72.0,
        'pir_count': 3,
        'motion_per_min': 3,
        'sound': 220,
        'sound_raw': 220,
        'sound_dba': 42.5,
        'gas': 800,
        'gas_raw': 800,
        'gas_ppm': 320.0,
        'preheating': false,
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.25)),
              child: MonitoringTab(
                data: telemetry,
                isConnected: true,
                isLoading: false,
                tempAnimController: c1,
                tempAnimation: const AlwaysStoppedAnimation(28.5),
                humAnimController: c2,
                humAnimation: const AlwaysStoppedAnimation(72.0),
                gasAnimController: c3,
                gasAnimation: const AlwaysStoppedAnimation(800),
                onRefresh: () async {},
                onSendCommand: (_) {},
                onUpdateAlarm: (enabled, hour, minute) async {},
                onStopAlarm: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('Node ESP32'), findsNothing);
      expect(find.text('ONLINE'), findsNothing);
      expect(find.text('OFFLINE'), findsNothing);
      expect(find.text('INDEKS PROTOTIPE'), findsNothing);
      expect(find.text('Panas'), findsOneWidget);
      expect(find.text('Terlalu lembap'), findsOneWidget);
      expect(find.text('Gerakan sering'), findsOneWidget);
      expect(find.text('Suara tinggi'), findsOneWidget);
      expect(find.text('Respons tinggi'), findsOneWidget);
      expect(find.text('Matikan Alarm'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
