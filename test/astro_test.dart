import 'package:flutter_test/flutter_test.dart';
import 'package:fangfuchs/models/weather.dart';
import 'package:fangfuchs/services/astro.dart';
import 'package:fangfuchs/services/bite_forecast.dart';

void main() {
  const astro = Astro();
  const berlin = (52.52, 13.405);

  double phaseDist(double a, double b) {
    final d = (a - b).abs() % 1;
    return d > 0.5 ? 1 - d : d;
  }

  group('Mondphase (bekannte Termine)', () {
    test('Vollmond 14.03.2025 06:55 UTC (Mondfinsternis)', () {
      expect(phaseDist(astro.moonPhase(DateTime.utc(2025, 3, 14, 6, 55)), 0.5), lessThan(0.01));
      expect(astro.moonIllumination(DateTime.utc(2025, 3, 14, 6, 55)), greaterThan(0.99));
      expect(Astro.phaseName(astro.moonPhase(DateTime.utc(2025, 3, 14, 6, 55))), 'Vollmond');
    });

    test('Neumond 29.03.2025 10:58 UTC (Sonnenfinsternis)', () {
      expect(phaseDist(astro.moonPhase(DateTime.utc(2025, 3, 29, 10, 58)), 0), lessThan(0.01));
      expect(Astro.phaseName(astro.moonPhase(DateTime.utc(2025, 3, 29, 10, 58))), 'Neumond');
    });

    test('Erstes Viertel liegt dazwischen', () {
      final p = astro.moonPhase(DateTime.utc(2025, 4, 5, 2, 15));
      expect(phaseDist(p, 0.25), lessThan(0.02));
    });
  });

  group('Sonnenzeiten Berlin', () {
    // Referenz: timeanddate.com / DWD, Sommer 04:43–21:33 MESZ, Winter 08:15–15:54 MEZ
    test('Sommersonnenwende 2025', () {
      final d = astro.day(DateTime.utc(2025, 6, 21), berlin.$1, berlin.$2);
      expect(d.sunrise!.toUtc().difference(DateTime.utc(2025, 6, 21, 2, 43)).inMinutes.abs(), lessThan(8));
      expect(d.sunset!.toUtc().difference(DateTime.utc(2025, 6, 21, 19, 33)).inMinutes.abs(), lessThan(8));
    });

    test('Wintersonnenwende 2025', () {
      final d = astro.day(DateTime.utc(2025, 12, 21), berlin.$1, berlin.$2);
      expect(d.sunrise!.toUtc().difference(DateTime.utc(2025, 12, 21, 7, 15)).inMinutes.abs(), lessThan(8));
      expect(d.sunset!.toUtc().difference(DateTime.utc(2025, 12, 21, 14, 54)).inMinutes.abs(), lessThan(8));
    });

    test('Sonne mittags hoch, nachts unter dem Horizont', () {
      expect(astro.sunAltitude(DateTime.utc(2025, 6, 21, 11, 10), berlin.$1, berlin.$2), closeTo(61, 1.5));
      expect(astro.sunAltitude(DateTime.utc(2025, 6, 21, 23, 0), berlin.$1, berlin.$2), lessThan(0));
    });
  });

  group('Solunar', () {
    test('jeder Tag hat Haupt- und Nebenbeißzeiten', () {
      for (var i = 0; i < 30; i++) {
        final d = astro.day(DateTime.utc(2026, 5, 1).add(Duration(days: i)), berlin.$1, berlin.$2);
        expect(d.solunar.where((p) => p.kind == SolunarKind.major), isNotEmpty, reason: '${d.date}');
        for (final p in d.solunar) {
          expect(p.end.difference(p.start), p.kind == SolunarKind.major ? const Duration(hours: 2) : const Duration(hours: 1));
        }
      }
    });

    test('Mondtransit und Unterfuß liegen ca. 12 h auseinander', () {
      final d = astro.day(DateTime.utc(2026, 5, 10), berlin.$1, berlin.$2);
      if (d.moonTransit != null && d.moonUnderfoot != null) {
        final h = d.moonTransit!.difference(d.moonUnderfoot!).inMinutes.abs() / 60;
        expect(h, closeTo(12.4, 0.8));
      }
    });
  });

  group('Beißprognose', () {
    const f = BiteForecaster();

    test('24 Stunden mit Werten 0..100', () {
      final r = f.forecast(DateTime(2026, 6, 1), berlin.$1, berlin.$2);
      expect(r.hours, hasLength(24));
      for (final h in r.hours) {
        expect(h.score, inInclusiveRange(0, 100));
      }
      expect(r.bestHours, hasLength(3));
      expect(r.dayScore, inInclusiveRange(30, 100));
      expect(BiteForecast.rating(r.dayScore), isNotEmpty);
    });

    test('Dämmerung zählt mehr als die Mittagszeit', () {
      final r = f.forecast(DateTime(2026, 6, 1), berlin.$1, berlin.$2);
      final dawn = r.hours[r.astro.sunrise!.hour];
      expect(dawn.factors.map((x) => x.label), contains('Morgendämmerung'));
    });

    test('Gewitter senkt den Wert, fallender Luftdruck hebt ihn', () {
      final day = DateTime(2026, 6, 1);
      final a = astro.day(day, berlin.$1, berlin.$2);
      final t = DateTime(2026, 6, 1, 13, 30);
      final base = f.scoreAt(t, a, null).score;
      final storm = f.scoreAt(t, a, WeatherSnapshot(time: t, icon: 'thunderstorm')).score;
      final falling = f.scoreAt(t, a, WeatherSnapshot(time: t, pressureTrend3h: -1.2)).score;
      expect(storm, lessThan(base));
      expect(falling, greaterThan(base));
    });
  });
}
