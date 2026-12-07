/// Sensor values used for the weighted sleep index in history.
class SleepMeasurements {
  final int? motion;
  final double? efficiency;
  final double? sound;
  final double? temperature;
  final double? humidity;
  final double? gas;
  final bool preheating;
  final bool scoreReady;

  SleepMeasurements.fromJson(Map<String, dynamic> json)
    : motion = (json['motion_per_min'] as num?)?.toInt(),
      efficiency = (json['se_percent'] as num?)?.toDouble(),
      sound = (json['sound_dba'] as num?)?.toDouble(),
      temperature = (json['temp'] as num?)?.toDouble(),
      humidity = (json['hum'] as num?)?.toDouble(),
      gas = (json['gas_ppm'] as num?)?.toDouble(),
      preheating = json['preheating'] == true,
      scoreReady = json['score_ready'] != false;

  Map<String, dynamic> toJson() => {
    'motion_per_min': motion,
    'se_percent': efficiency,
    'sound_dba': sound,
    'temp': temperature,
    'hum': humidity,
    'gas_ppm': gas,
    'preheating': preheating,
    'score_ready': scoreReady,
  };

  double? get score {
    final m = motion;
    final s = sound;
    final t = temperature;
    final h = humidity;
    final g = gas;
    if (!scoreReady ||
        preheating ||
        m == null ||
        s == null ||
        t == null ||
        h == null ||
        g == null ||
        m < 0 ||
        s < 0 ||
        h < 0 ||
        h > 100 ||
        g < 10 ||
        ![s, t, h, g].every((v) => v.isFinite)) {
      return null;
    }

    // Use the current one-minute PIR count. The share of motionless minutes is shown separately.
    final motionScore = m == 0 ? 100 : (m <= 2 ? 70 : 30);
    final soundScore = s < 30 ? 100 : (s <= 40 ? 65 : 25);
    final tempScore = t >= 18 && t <= 25.8
        ? 100
        : (t >= 16 && t <= 27 ? 65 : 25);
    final humidityScore = h >= 30 && h <= 50
        ? 100
        : (h > 50 && h <= 60 ? 75 : 25);
    final gasScore = g <= 100 ? 100 : (g <= 300 ? 60 : 20);
    return (45 * motionScore +
            20 * soundScore +
            15 * tempScore +
            10 * humidityScore +
            10 * gasScore) /
        100;
  }

  static String category(double score) {
    if (score >= 80) return 'Indeks tinggi';
    if (score >= 60) return 'Indeks sedang';
    return 'Indeks rendah';
  }
}
