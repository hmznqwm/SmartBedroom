import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class AlarmControlCard extends StatelessWidget {
  final bool alarmEnabled;
  final int alarmHour;
  final int alarmMinute;
  final bool alarmRinging;
  final bool clockSynced;
  final int? espHour;
  final int? espMinute;
  final bool isConnected;
  final bool isLoading;
  final Future<void> Function(bool enabled, int hour, int minute) onUpdateAlarm;
  final VoidCallback onStopAlarm;

  const AlarmControlCard({
    super.key,
    required this.alarmEnabled,
    required this.alarmHour,
    required this.alarmMinute,
    required this.alarmRinging,
    required this.clockSynced,
    required this.espHour,
    required this.espMinute,
    required this.isConnected,
    required this.isLoading,
    required this.onUpdateAlarm,
    required this.onStopAlarm,
  });

  String _fmt(int hour, int minute) =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final String? syncLabel =
        (isConnected && clockSynced && espHour != null && espMinute != null)
        ? 'Jam ESP32 tersinkron (${_fmt(espHour!, espMinute!)})'
        : (isConnected && clockSynced ? 'Jam ESP32 tersinkron' : null);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: alarmRinging ? AppColors.redBorder : AppColors.slate200,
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.alarm_rounded, size: 15, color: AppColors.blue),
              SizedBox(width: 6),
              Flexible(
                child: Text(
                  'ALARM BANGUN',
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
          const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: isLoading
                        ? null
                        : () async {
                            final picked = await showTimePicker(
                              context: context,
                              initialTime: TimeOfDay(
                                hour: alarmHour,
                                minute: alarmMinute,
                              ),
                              builder: (ctx, child) => MediaQuery(
                                data: MediaQuery.of(
                                  ctx,
                                ).copyWith(alwaysUse24HourFormat: true),
                                child: child!,
                              ),
                            );
                            if (picked != null) {
                              await onUpdateAlarm(
                                true,
                                picked.hour,
                                picked.minute,
                              );
                            }
                          },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.slate50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.slate200),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              _fmt(alarmHour, alarmMinute),
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: AppColors.navy,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            'Ubah',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.blue,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _AlarmPowerToggle(
                  enabled: alarmEnabled,
                  isLoading: isLoading,
                  onChanged: (val) =>
                      onUpdateAlarm(val, alarmHour, alarmMinute),
                ),
              ],
            ),
          ),
          if (syncLabel != null) ...[
            const SizedBox(height: 6),
            Text(
              syncLabel,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: AppColors.slate500,
              ),
            ),
          ],
          if (alarmRinging) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.red,
                  foregroundColor: AppColors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
                onPressed: isLoading ? null : onStopAlarm,
                icon: const Icon(Icons.alarm_off_rounded, size: 18),
                label: const Text(
                  'Matikan Alarm',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AlarmPowerToggle extends StatelessWidget {
  final bool enabled;
  final bool isLoading;
  final ValueChanged<bool> onChanged;

  const _AlarmPowerToggle({
    required this.enabled,
    required this.isLoading,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.slate100,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _AlarmToggleSegment(
            label: 'OFF',
            selected: !enabled,
            activeBg: AppColors.navy,
            onTap: isLoading || !enabled ? null : () => onChanged(false),
          ),
          const SizedBox(width: 2),
          _AlarmToggleSegment(
            label: 'ON',
            selected: enabled,
            activeBg: AppColors.blue,
            onTap: isLoading || enabled ? null : () => onChanged(true),
          ),
        ],
      ),
    );
  }
}

class _AlarmToggleSegment extends StatelessWidget {
  final String label;
  final bool selected;
  final Color activeBg;
  final VoidCallback? onTap;

  const _AlarmToggleSegment({
    required this.label,
    required this.selected,
    required this.activeBg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(7),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? activeBg : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
              color: selected ? AppColors.white : AppColors.slate500,
            ),
          ),
        ),
      ),
    );
  }
}
