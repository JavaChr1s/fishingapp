import 'dart:math' as math;

import '../models/weather.dart';
import 'astro.dart';

class BiteFactor {
  const BiteFactor(this.label, this.points);
  final String label;
  final int points;
}

class HourlyBite {
  const HourlyBite(this.time, this.score, this.factors);
  final DateTime time;
  final int score;
  final List<BiteFactor> factors;
}

class BiteForecast {
  const BiteForecast({required this.day, required this.hours, required this.astro});

  final DateTime day;
  final List<HourlyBite> hours;
  final DayAstro astro;

  /// Tageswert 0..100: Mittel der drei besten Stunden.
  int get dayScore {
    if (hours.isEmpty) return 0;
    final sorted = [...hours.map((h) => h.score)]..sort((a, b) => b.compareTo(a));
    final top = sorted.take(3);
    return (top.reduce((a, b) => a + b) / top.length).round();
  }

  List<HourlyBite> get bestHours {
    final sorted = [...hours]..sort((a, b) => b.score.compareTo(a.score));
    return sorted.take(3).toList()..sort((a, b) => a.time.compareTo(b.time));
  }

  static String rating(int score) {
    if (score >= 80) return 'Top-Tag';
    if (score >= 65) return 'Gut';
    if (score >= 50) return 'Mittel';
    if (score >= 35) return 'Mäßig';
    return 'Schwierig';
  }
}

/// Einfacher, nachvollziehbarer Beißindex aus Solunar-Zeiten, Mondphase,
/// Dämmerung und Luftdrucktrend. Er ist eine Faustregel, keine Wissenschaft –
/// in der App wird jeder Faktor offen angezeigt.
class BiteForecaster {
  const BiteForecaster({this.astro = const Astro()});

  final Astro astro;

  BiteForecast forecast(DateTime day, double lat, double lon, {WeatherForecast? weather}) {
    final a = astro.day(day, lat, lon);
    final hours = <HourlyBite>[];
    for (var h = 0; h < 24; h++) {
      final t = DateTime(day.year, day.month, day.day, h, 30);
      hours.add(scoreAt(t, a, weather?.at(t)));
    }
    return BiteForecast(day: a.date, hours: hours, astro: a);
  }

  HourlyBite scoreAt(DateTime t, DayAstro a, WeatherSnapshot? w) {
    final factors = <BiteFactor>[];
    var score = 30;

    // Solunar-Perioden
    for (final p in a.solunar) {
      final distMin = t.difference(p.center).inMinutes.abs();
      final reach = p.kind == SolunarKind.major ? 90 : 60;
      if (distMin <= reach) {
        final max = p.kind == SolunarKind.major ? 28 : 14;
        final pts = (max * (1 - distMin / reach)).round();
        if (pts > 0) {
          factors.add(BiteFactor(p.kind == SolunarKind.major ? 'Hauptbeißzeit (${p.label})' : 'Nebenbeißzeit (${p.label})', pts));
          score += pts;
        }
      }
    }

    // Mondphase: Neu- und Vollmond gelten als stärker
    final phaseDist = math.min((a.moonPhase - 0).abs(), math.min((a.moonPhase - 0.5).abs(), (a.moonPhase - 1).abs()));
    if (phaseDist < 0.1) {
      final pts = (10 * (1 - phaseDist / 0.1)).round();
      if (pts > 0) {
        factors.add(BiteFactor(a.moonPhaseName, pts));
        score += pts;
      }
    }

    // Dämmerung
    for (final (label, edge) in [('Morgendämmerung', a.sunrise), ('Abenddämmerung', a.sunset)]) {
      if (edge == null) continue;
      final dist = t.difference(edge).inMinutes.abs();
      if (dist <= 100) {
        final pts = (18 * (1 - dist / 100)).round();
        if (pts > 0) {
          factors.add(BiteFactor(label, pts));
          score += pts;
        }
      }
    }

    // Luftdruck
    final trend = w?.pressureTrend3h;
    if (trend != null) {
      final (label, pts) = switch (trend) {
        <= -2.0 => ('Luftdruck fällt stark', -4),
        <= -0.6 => ('Luftdruck fällt langsam', 10),
        < 0.6 => ('Luftdruck stabil', 5),
        < 2.0 => ('Luftdruck steigt', -4),
        _ => ('Luftdruck steigt stark', -10),
      };
      factors.add(BiteFactor(label, pts));
      score += pts;
    }
    final wind = w?.windKmh;
    if (wind != null) {
      if (wind > 45) {
        factors.add(const BiteFactor('Sturm', -12));
        score -= 12;
      } else if (wind >= 8 && wind <= 25) {
        factors.add(const BiteFactor('Leichte Brise', 4));
        score += 4;
      }
    }
    if (w?.icon == 'thunderstorm') {
      factors.add(const BiteFactor('Gewitter – Sicherheit geht vor', -20));
      score -= 20;
    }

    return HourlyBite(t, score.clamp(0, 100), factors);
  }
}
