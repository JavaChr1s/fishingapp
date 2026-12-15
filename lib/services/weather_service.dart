import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/weather.dart';

/// Wetterdaten von Bright Sky (https://brightsky.dev): kostenlose JSON-API für
/// die offenen Daten des Deutschen Wetterdienstes (DWD). Kein API-Schlüssel nötig.
/// Quellenhinweis in der App: "Wetterdaten: Deutscher Wetterdienst via Bright Sky".
class WeatherService {
  WeatherService({http.Client? client, this.baseUrl = 'https://api.brightsky.dev'})
      : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;

  /// Stündliche Werte von [hoursBack] Stunden vor bis [hoursAhead] nach [now].
  Future<WeatherForecast> hourly(double lat, double lon,
      {DateTime? now, int hoursBack = 6, int hoursAhead = 24 * 7}) async {
    final t = (now ?? DateTime.now()).toUtc();
    final from = t.subtract(Duration(hours: hoursBack));
    final to = t.add(Duration(hours: hoursAhead));
    final uri = Uri.parse('$baseUrl/weather').replace(queryParameters: {
      'lat': lat.toStringAsFixed(4),
      'lon': lon.toStringAsFixed(4),
      'date': from.toIso8601String(),
      'last_date': to.toIso8601String(),
      'tz': 'Europe/Berlin',
    });
    final res = await _client.get(uri).timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) {
      throw WeatherException('Wetterdienst antwortet mit ${res.statusCode}');
    }
    return parseHourly(res.body);
  }

  /// Aktuelles Wetter inkl. 3-h-Luftdrucktrend.
  Future<WeatherSnapshot> current(double lat, double lon, {DateTime? now}) async {
    final t = now ?? DateTime.now();
    final f = await hourly(lat, lon, now: t, hoursBack: 4, hoursAhead: 2);
    final snap = f.at(t);
    if (snap == null) throw const WeatherException('Keine aktuellen Wetterdaten');
    return snap;
  }

  static WeatherForecast parseHourly(String body) {
    final json = jsonDecode(body) as Map<String, dynamic>;
    final records = (json['weather'] as List? ?? const []).cast<Map<String, dynamic>>();
    final raw = <WeatherSnapshot>[
      for (final r in records)
        WeatherSnapshot(
          time: DateTime.parse(r['timestamp'] as String).toLocal(),
          temperatureC: (r['temperature'] as num?)?.toDouble(),
          pressureHpa: (r['pressure_msl'] as num?)?.toDouble(),
          windKmh: (r['wind_speed'] as num?)?.toDouble(),
          windDirectionDeg: (r['wind_direction'] as num?)?.toDouble(),
          cloudCover: (r['cloud_cover'] as num?)?.toDouble(),
          precipitationMm: (r['precipitation'] as num?)?.toDouble(),
          condition: r['condition'] as String?,
          icon: r['icon'] as String?,
        ),
    ]..sort((a, b) => a.time.compareTo(b.time));

    // Luftdrucktrend über 3 Stunden ergänzen
    final withTrend = <WeatherSnapshot>[];
    for (var i = 0; i < raw.length; i++) {
      final cur = raw[i];
      double? trend;
      if (cur.pressureHpa != null) {
        for (var j = i - 1; j >= 0; j--) {
          final diff = cur.time.difference(raw[j].time);
          if (diff >= const Duration(hours: 3)) {
            if (raw[j].pressureHpa != null && diff <= const Duration(hours: 4)) {
              trend = cur.pressureHpa! - raw[j].pressureHpa!;
            }
            break;
          }
        }
      }
      withTrend.add(WeatherSnapshot(
        time: cur.time,
        temperatureC: cur.temperatureC,
        pressureHpa: cur.pressureHpa,
        pressureTrend3h: trend == null ? null : double.parse(trend.toStringAsFixed(1)),
        windKmh: cur.windKmh,
        windDirectionDeg: cur.windDirectionDeg,
        cloudCover: cur.cloudCover,
        precipitationMm: cur.precipitationMm,
        condition: cur.condition,
        icon: cur.icon,
      ));
    }
    return WeatherForecast(withTrend);
  }
}

class WeatherException implements Exception {
  const WeatherException(this.message);
  final String message;
  @override
  String toString() => message;
}
