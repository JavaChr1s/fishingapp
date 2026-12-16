import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:fangfuchs/services/weather_service.dart';

String brightSky(List<double> pressures, {DateTime? start}) {
  final s = start ?? DateTime.utc(2026, 12, 15, 6);
  return jsonEncode({
    'weather': [
      for (var i = 0; i < pressures.length; i++)
        {
          'timestamp': s.add(Duration(hours: i)).toIso8601String(),
          'temperature': 4.5 + i,
          'pressure_msl': pressures[i],
          'wind_speed': 12.0,
          'wind_direction': 225,
          'cloud_cover': 75,
          'precipitation': 0.0,
          'condition': 'dry',
          'icon': 'cloudy',
        },
    ],
  });
}

void main() {
  test('Luftdrucktrend über 3 Stunden', () {
    final f = WeatherService.parseHourly(brightSky([1015, 1014.5, 1013.8, 1013.0, 1012.9]));
    expect(f.hours, hasLength(5));
    expect(f.hours[0].pressureTrend3h, isNull);
    expect(f.hours[3].pressureTrend3h, -2.0);
    expect(f.hours[3].pressureTrendLabel, 'stark fallend');
    expect(f.hours[4].pressureTrend3h, closeTo(-1.6, 0.01));
    expect(f.hours[4].pressureTrendLabel, 'fallend');
    expect(f.hours[0].windDirectionLabel, 'SW');
    expect(f.hours[0].conditionLabel, 'Bewölkt');
  });

  test('at() findet nur Werte in der Nähe', () {
    final f = WeatherService.parseHourly(brightSky([1010, 1010, 1010]));
    expect(f.at(DateTime.utc(2026, 12, 15, 7, 20)), isNotNull);
    expect(f.at(DateTime.utc(2026, 12, 16, 7)), isNull);
  });

  test('Service ruft Bright Sky mit Koordinaten ab', () async {
    late Uri called;
    final client = MockClient((req) async {
      called = req.url;
      return http.Response(brightSky([1010, 1011, 1012, 1013, 1014, 1015, 1016]), 200,
          headers: {'content-type': 'application/json'});
    });
    final svc = WeatherService(client: client);
    final w = await svc.current(51.2277, 6.7735, now: DateTime.utc(2026, 12, 15, 10));
    expect(called.host, 'api.brightsky.dev');
    expect(called.queryParameters['lat'], '51.2277');
    expect(w.pressureHpa, 1014);
    expect(w.pressureTrendLabel, 'stark steigend');
  });

  test('Fehler des Wetterdienstes werden gemeldet', () async {
    final svc = WeatherService(client: MockClient((_) async => http.Response('nope', 503)));
    expect(() => svc.hourly(50, 8), throwsA(isA<WeatherException>()));
  });
}
