import 'package:flutter/material.dart';
import '../../data/models/sleep_telemetry.dart';
import '../theme/app_colors.dart';
import '../widgets/twin_climate_gauges.dart';
import '../widgets/sleep_analytics_row.dart';
import '../widgets/air_quality_card.dart';
import '../widgets/quick_device_controls.dart';
import '../widgets/alarm_control_card.dart';

class MonitoringTab extends StatelessWidget {
  final SleepTelemetryData data;
  final bool isConnected;
  final bool isLoading;
  final AnimationController tempAnimController;
  final Animation<double> tempAnimation;
  final AnimationController humAnimController;
  final Animation<double> humAnimation;
  final AnimationController gasAnimController;
  final Animation<double> gasAnimation;
  final Future<void> Function() onRefresh;
  final ValueChanged<String> onSendCommand;
  final Future<void> Function(bool enabled, int hour, int minute) onUpdateAlarm;
  final VoidCallback onStopAlarm;

  const MonitoringTab({
    super.key,
    required this.data,
    required this.isConnected,
    required this.isLoading,
    required this.tempAnimController,
    required this.tempAnimation,
    required this.humAnimController,
    required this.humAnimation,
    required this.gasAnimController,
    required this.gasAnimation,
    required this.onRefresh,
    required this.onSendCommand,
    required this.onUpdateAlarm,
    required this.onStopAlarm,
  });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: AppColors.navy,
      backgroundColor: AppColors.white,
      onRefresh: onRefresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TwinClimateGauges(
              tempAnimController: tempAnimController,
              tempAnimation: tempAnimation,
              temp: data.temp,
              humAnimController: humAnimController,
              humAnimation: humAnimation,
              hum: data.hum,
              isConnected: isConnected,
            ),
            const SizedBox(height: 8),
            SleepAnalyticsRow(
              pirCount: data.pirCount,
              soundLevel: data.soundLevel,
              soundDba: data.soundDba,
              isConnected: isConnected,
            ),
            const SizedBox(height: 8),
            AirQualityCard(
              gasAnimController: gasAnimController,
              gasAnimation: gasAnimation,
              gasRaw: data.gasRaw,
              gasPpm: data.measurements?.gas ?? data.gasPpm.toDouble(),
              preheating: data.preheating,
              smokeHazard: data.smokeHazard,
              isConnected: isConnected,
            ),
            const SizedBox(height: 8),
            QuickDeviceControls(
              isLampOn: data.lampState,
              isFanOn: data.relayState,
              isFanAutomatic: data.autoMode,
              isLoading: isLoading,
              onSendCommand: onSendCommand,
            ),
            const SizedBox(height: 8),
            AlarmControlCard(
              alarmEnabled: data.alarmEnabled,
              alarmHour: data.alarmHour,
              alarmMinute: data.alarmMinute,
              alarmRinging: data.alarmRinging,
              clockSynced: data.clockSynced,
              espHour: data.espHour,
              espMinute: data.espMinute,
              isConnected: isConnected,
              isLoading: isLoading,
              onUpdateAlarm: onUpdateAlarm,
              onStopAlarm: onStopAlarm,
            ),
          ],
        ),
      ),
    );
  }
}
