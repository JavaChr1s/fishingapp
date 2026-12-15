/// Wetter zum Zeitpunkt eines Fangs oder für das Dashboard.
class WeatherSnapshot {
  const WeatherSnapshot({
    required this.time,
    this.temperatureC,
    this.pressureHpa,
    this.pressureTrend3h,
    this.windKmh,
    this.windDirectionDeg,
    this.cloudCover,
    this.precipitationMm,
    this.condition,
    this.icon,
  });

  final DateTime time;
  final double? temperatureC;
  final double? pressureHpa;

  /// Luftdruckänderung der letzten 3 Stunden in hPa.
  final double? pressureTrend3h;
  final double? windKmh;
  final double? windDirectionDeg;
  final double? cloudCover;
  final double? precipitationMm;
  final String? condition;
  final String? icon;

  String get pressureTrendLabel {
    final t = pressureTrend3h;
    if (t == null) return '–';
    if (t <= -2) return 'stark fallend';
    if (t <= -0.6) return 'fallend';
    if (t < 0.6) return 'stabil';
    if (t < 2) return 'steigend';
    return 'stark steigend';
  }

  String get windDirectionLabel {
    final d = windDirectionDeg;
    if (d == null) return '';
    const dirs = ['N', 'NO', 'O', 'SO', 'S', 'SW', 'W', 'NW'];
    return dirs[((d % 360) / 45).round() % 8];
  }

  String get conditionLabel => switch (icon ?? condition) {
        'clear-day' || 'clear-night' || 'dry' => 'Klar',
        'partly-cloudy-day' || 'partly-cloudy-night' => 'Heiter',
        'cloudy' => 'Bewölkt',
        'fog' => 'Nebel',
        'wind' => 'Windig',
        'rain' => 'Regen',
        'sleet' => 'Schneeregen',
        'snow' => 'Schnee',
        'hail' => 'Hagel',
        'thunderstorm' => 'Gewitter',
        null => '–',
        final s => s,
      };

  Map<String, dynamic> toJson() => {
        'time': time.toIso8601String(),
        if (temperatureC != null) 'temperatureC': temperatureC,
        if (pressureHpa != null) 'pressureHpa': pressureHpa,
        if (pressureTrend3h != null) 'pressureTrend3h': pressureTrend3h,
        if (windKmh != null) 'windKmh': windKmh,
        if (windDirectionDeg != null) 'windDirectionDeg': windDirectionDeg,
        if (cloudCover != null) 'cloudCover': cloudCover,
        if (precipitationMm != null) 'precipitationMm': precipitationMm,
        if (condition != null) 'condition': condition,
        if (icon != null) 'icon': icon,
      };

  factory WeatherSnapshot.fromJson(Map<String, dynamic> j) => WeatherSnapshot(
        time: DateTime.parse(j['time'] as String),
        temperatureC: (j['temperatureC'] as num?)?.toDouble(),
        pressureHpa: (j['pressureHpa'] as num?)?.toDouble(),
        pressureTrend3h: (j['pressureTrend3h'] as num?)?.toDouble(),
        windKmh: (j['windKmh'] as num?)?.toDouble(),
        windDirectionDeg: (j['windDirectionDeg'] as num?)?.toDouble(),
        cloudCover: (j['cloudCover'] as num?)?.toDouble(),
        precipitationMm: (j['precipitationMm'] as num?)?.toDouble(),
        condition: j['condition'] as String?,
        icon: j['icon'] as String?,
      );
}

/// Stündliche Vorhersage für Prognose und Luftdruckkurve.
class WeatherForecast {
  const WeatherForecast(this.hours);
  final List<WeatherSnapshot> hours;

  WeatherSnapshot? at(DateTime t) {
    WeatherSnapshot? best;
    var bestDiff = const Duration(days: 999);
    for (final h in hours) {
      final diff = h.time.difference(t).abs();
      if (diff < bestDiff) {
        best = h;
        bestDiff = diff;
      }
    }
    return bestDiff <= const Duration(hours: 2) ? best : null;
  }
}
