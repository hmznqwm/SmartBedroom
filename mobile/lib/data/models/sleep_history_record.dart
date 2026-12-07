import 'dart:convert';

import 'sleep_measurements.dart';

/// Model Data Rekaman Riwayat Deteksi Tidur
class SleepHistoryRecord {
  final SleepMeasurements? measurements;
  final int? id;
  final String timestamp;
  final String dateStr;
  final String timeStr;
  final String status;
  final bool isComfortable;
  final int pirCount;
  final int snoreCount;
  final int? soundLevel;
  final double temp;
  final double hum;
  final int gasRaw;
  final bool fanActive;
  final bool lampActive;

  SleepHistoryRecord({
    this.id,
    this.measurements,
    required this.timestamp,
    required this.dateStr,
    required this.timeStr,
    required this.status,
    required this.isComfortable,
    required this.pirCount,
    required this.snoreCount,
    required this.soundLevel,
    required this.temp,
    required this.hum,
    required this.gasRaw,
    required this.fanActive,
    required this.lampActive,
  });

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    'timestamp': timestamp,
    'dateStr': dateStr,
    'timeStr': timeStr,
    'status': status,
    'isComfortable': isComfortable ? 1 : 0,
    'pirCount': pirCount,
    'snoreCount': snoreCount,
    'soundLevel': soundLevel ?? -1,
    'measurements': measurements == null
        ? null
        : jsonEncode(measurements!.toJson()),
    'temp': temp,
    'hum': hum,
    'gasRaw': gasRaw,
    'fanActive': fanActive ? 1 : 0,
    'lampActive': lampActive ? 1 : 0,
  };

  factory SleepHistoryRecord.fromMap(
    Map<String, dynamic> map,
  ) => SleepHistoryRecord(
    id: map['id'] as int?,
    measurements: map['measurements'] is String
        ? SleepMeasurements.fromJson(jsonDecode(map['measurements'] as String))
        : null,
    timestamp: map['timestamp'] ?? '',
    dateStr: map['dateStr'] ?? '',
    timeStr: map['timeStr'] ?? '',
    status: map['status'] ?? '',
    isComfortable: map['isComfortable'] == 1 || map['isComfortable'] == true,
    pirCount: (map['pirCount'] as num?)?.toInt() ?? 0,
    snoreCount: (map['snoreCount'] as num?)?.toInt() ?? 0,
    soundLevel: _readSound(map['soundLevel']),
    temp: (map['temp'] as num?)?.toDouble() ?? 0.0,
    hum: (map['hum'] as num?)?.toDouble() ?? 0.0,
    gasRaw: (map['gasRaw'] as num?)?.toInt() ?? 0,
    fanActive: map['fanActive'] == 1 || map['fanActive'] == true,
    lampActive: map['lampActive'] == 1 || map['lampActive'] == true,
  );

  static int? _readSound(Object? raw) =>
      raw is num && raw >= 0 ? raw.toInt() : null;

  Map<String, dynamic> toJson() => {
    'measurements': measurements?.toJson(),
    if (id != null) 'id': id,
    'timestamp': timestamp,
    'dateStr': dateStr,
    'timeStr': timeStr,
    'status': status,
    'isComfortable': isComfortable,
    'pirCount': pirCount,
    'snoreCount': snoreCount,
    'soundLevel': soundLevel,
    'temp': temp,
    'hum': hum,
    'gasRaw': gasRaw,
    'fanActive': fanActive,
    'lampActive': lampActive,
  };

  factory SleepHistoryRecord.fromJson(Map<String, dynamic> json) =>
      SleepHistoryRecord(
        id: json['id'] as int?,
        measurements: json['measurements'] is Map<String, dynamic>
            ? SleepMeasurements.fromJson(json['measurements'])
            : null,
        timestamp: json['timestamp'] ?? '',
        dateStr: json['dateStr'] ?? '',
        timeStr: json['timeStr'] ?? '',
        status: json['status'] ?? '',
        isComfortable: json['isComfortable'] ?? false,
        pirCount: json['pirCount'] ?? 0,
        snoreCount: json['snoreCount'] ?? 0,
        soundLevel: _readSound(json['soundLevel']),
        temp: (json['temp'] as num?)?.toDouble() ?? 0.0,
        hum: (json['hum'] as num?)?.toDouble() ?? 0.0,
        gasRaw: json['gasRaw'] ?? 0,
        fanActive: json['fanActive'] ?? false,
        lampActive: json['lampActive'] ?? false,
      );
}
