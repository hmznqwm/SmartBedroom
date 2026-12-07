import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_sleep_app/data/models/sleep_telemetry.dart';
import 'package:smart_sleep_app/ui/widgets/alarm_control_card.dart';

void main() {
  test('SleepTelemetryData parses alarm and clock sync fields with defaults', () {
    final defaults = SleepTelemetryData.fromJson({});
    expect(defaults.alarmEnabled, false);
    expect(defaults.alarmHour, 6);
    expect(defaults.alarmMinute, 0);
    expect(defaults.alarmRinging, false);
    expect(defaults.clockSynced, false);
    expect(defaults.espHour, isNull);
    expect(defaults.espMinute, isNull);

    final parsed = SleepTelemetryData.fromJson({
      'valid': true,
      'alarm_enabled': true,
      'alarm_hour': 5,
      'alarm_min': 45,
      'alarm_ringing': true,
      'clock_synced': true,
      'esp_hour': 21,
      'esp_min': 30,
    });
    expect(parsed.alarmEnabled, true);
    expect(parsed.alarmHour, 5);
    expect(parsed.alarmMinute, 45);
    expect(parsed.alarmRinging, true);
    expect(parsed.clockSynced, true);
    expect(parsed.espHour, 21);
    expect(parsed.espMinute, 30);
  });

  testWidgets('AlarmControlCard toggles alarm, shows time, and stops ringing', (
    tester,
  ) async {
    bool? updatedEnabled;
    int? updatedHour;
    int? updatedMinute;
    int stopCalls = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: AlarmControlCard(
              alarmEnabled: false,
              alarmHour: 5,
              alarmMinute: 30,
              alarmRinging: false,
              clockSynced: false,
              espHour: null,
              espMinute: null,
              isConnected: false,
              isLoading: false,
              onUpdateAlarm: (en, h, m) async {
                updatedEnabled = en;
                updatedHour = h;
                updatedMinute = m;
              },
              onStopAlarm: () => stopCalls++,
            ),
          ),
        ),
      ),
    );

    expect(find.text('05:30'), findsOneWidget);
    expect(find.text('Nonaktif'), findsNothing);
    expect(find.text('Aktif'), findsNothing);
    expect(find.text('Hubungkan ke ESP32 untuk sinkron alarm'), findsNothing);
    expect(find.text('Tes'), findsNothing);
    expect(find.text('Matikan Alarm'), findsNothing);

    await tester.tap(find.text('ON'));
    await tester.pumpAndSettle();
    expect(updatedEnabled, true);
    expect(updatedHour, 5);
    expect(updatedMinute, 30);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: AlarmControlCard(
              alarmEnabled: true,
              alarmHour: 5,
              alarmMinute: 30,
              alarmRinging: false,
              clockSynced: true,
              espHour: 22,
              espMinute: 15,
              isConnected: true,
              isLoading: false,
              onUpdateAlarm: (en, h, m) async {
                updatedEnabled = en;
                updatedHour = h;
                updatedMinute = m;
              },
              onStopAlarm: () => stopCalls++,
            ),
          ),
        ),
      ),
    );

    expect(find.textContaining('22:15'), findsOneWidget);
    await tester.tap(find.text('OFF'));
    await tester.pumpAndSettle();
    expect(updatedEnabled, false);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: AlarmControlCard(
              alarmEnabled: true,
              alarmHour: 5,
              alarmMinute: 30,
              alarmRinging: true,
              clockSynced: true,
              espHour: 5,
              espMinute: 30,
              isConnected: true,
              isLoading: false,
              onUpdateAlarm: (en, h, m) async {},
              onStopAlarm: () => stopCalls++,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Berbunyi'), findsNothing);
    await tester.tap(find.text('Matikan Alarm'));
    await tester.pumpAndSettle();
    expect(stopCalls, 1);
    expect(tester.takeException(), isNull);
  });
}
