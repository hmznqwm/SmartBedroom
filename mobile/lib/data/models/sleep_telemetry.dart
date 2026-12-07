import 'sleep_measurements.dart';

/// Model Telemetri Realtime
class SleepTelemetryData {
  final SleepMeasurements? measurements;
  final bool valid;
  final double temp;
  final double hum;
  final int gasRaw;
  final int gasPpm;
  final bool smokeHazard;
  final int pirCount;
  final int pirState;
  final int soundLevel;
  final double soundDba;
  final int snoreCount;
  final bool preheating;
  final bool relayState;
  final bool lampState;
  final bool autoMode;
  final bool alarmEnabled;
  final int alarmHour;
  final int alarmMinute;
  final bool alarmRinging;
  final bool clockSynced;
  final int? espHour;
  final int? espMinute;
  final String sleepStatus;
  final String status;

  SleepTelemetryData({
    this.measurements,
    required this.valid,
    required this.temp,
    required this.hum,
    required this.gasRaw,
    required this.gasPpm,
    required this.smokeHazard,
    required this.pirCount,
    required this.pirState,
    required this.soundLevel,
    this.soundDba = 0.0,
    required this.snoreCount,
    this.preheating = false,
    required this.relayState,
    required this.lampState,
    required this.autoMode,
    this.alarmEnabled = false,
    this.alarmHour = 6,
    this.alarmMinute = 0,
    this.alarmRinging = false,
    this.clockSynced = false,
    this.espHour,
    this.espMinute,
    required this.sleepStatus,
    required this.status,
  });

  factory SleepTelemetryData.initial() {
    return SleepTelemetryData(
      valid: false,
      temp: 0.0,
      hum: 0.0,
      gasRaw: 0,
      gasPpm: 0,
      smokeHazard: false,
      pirCount: 0,
      pirState: 0,
      soundLevel: 0,
      soundDba: 0.0,
      snoreCount: 0,
      preheating: false,
      relayState: false,
      lampState: false,
      autoMode: false,
      alarmEnabled: false,
      alarmHour: 6,
      alarmMinute: 0,
      alarmRinging: false,
      clockSynced: false,
      espHour: null,
      espMinute: null,
      sleepStatus: 'Memuat status...',
      status: 'Menghubungkan ke ESP32...',
    );
  }

  Map<String, dynamic> toJson() => {
    'valid': valid,
    'temp': temp,
    'hum': hum,
    'gasRaw': gasRaw,
    'gasPpm': gasPpm,
    'smokeHazard': smokeHazard,
    'pirCount': pirCount,
    'pirState': pirState,
    'soundLevel': soundLevel,
    'sound_dba': soundDba,
    'snoreCount': snoreCount,
    'preheating': preheating,
    'relayState': relayState,
    'lampState': lampState,
    'autoMode': autoMode,
    'alarm_enabled': alarmEnabled,
    'alarm_hour': alarmHour,
    'alarm_min': alarmMinute,
    'alarm_ringing': alarmRinging,
    'clock_synced': clockSynced,
    'esp_hour': espHour,
    'esp_min': espMinute,
    'sleepStatus': sleepStatus,
    'status': status,
  };

  factory SleepTelemetryData.fromJson(Map<String, dynamic> json) {
    final bool rState =
        json['relay'] == true ||
        json['relay_state'] == true ||
        json['fan'] == true ||
        json['motor'] == true;

    final bool lState =
        json['lamp'] == true ||
        json['lamp_state'] == true ||
        json['light'] == true;

    final int rawGas =
        (json['gas'] as num?)?.toInt() ??
        (json['gas_raw'] as num?)?.toInt() ??
        (json['smoke_raw'] as num?)?.toInt() ??
        0;

    final int pCount =
        (json['pir_count'] as num?)?.toInt() ??
        (json['pir'] as num?)?.toInt() ??
        0;

    final int sCount =
        (json['snore_count'] as num?)?.toInt() ??
        (json['snore'] as num?)?.toInt() ??
        0;

    final String sStatus =
        json['sleep_status'] ?? json['sleepStatus'] ?? 'Indeks belum tersedia';

    return SleepTelemetryData(
      measurements: SleepMeasurements.fromJson(json),
      valid: json['valid'] ?? true,
      temp: (json['temp'] as num?)?.toDouble() ?? 0.0,
      hum: (json['hum'] as num?)?.toDouble() ?? 0.0,
      gasRaw: rawGas,
      gasPpm: (json['gas_ppm'] as num?)?.toInt() ?? 0,
      smokeHazard: json['smoke_hazard'] == true,
      pirCount: pCount,
      pirState: (json['pir_state'] as num?)?.toInt() ?? 0,
      soundLevel:
          (json['sound'] as num?)?.toInt() ??
          (json['sound_raw'] as num?)?.toInt() ??
          0,
      soundDba: (json['sound_dba'] as num?)?.toDouble() ?? 0.0,
      snoreCount: sCount,
      preheating: json['preheating'] == true,
      relayState: rState,
      lampState: lState,
      autoMode: json['auto'] == true,
      alarmEnabled: json['alarm_enabled'] == true,
      alarmHour: ((json['alarm_hour'] as num?)?.toInt() ?? 6).clamp(0, 23),
      alarmMinute: ((json['alarm_min'] as num?)?.toInt() ?? 0).clamp(0, 59),
      alarmRinging: json['alarm_ringing'] == true,
      clockSynced: json['clock_synced'] == true,
      espHour: (json['esp_hour'] as num?)?.toInt(),
      espMinute: (json['esp_min'] as num?)?.toInt(),
      sleepStatus: sStatus,
      status: json['status'] ?? (rState ? 'Kipas Aktif' : 'Kipas Standby'),
    );
  }
}
