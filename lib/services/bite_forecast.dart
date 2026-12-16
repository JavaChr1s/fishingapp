import 'dart:math' as math;

import '../models/species.dart';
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
  const BiteForecast({required this.day, required this.hours, required this.astro, this.species});

  final DateTime day;
  final List<HourlyBite> hours;
  final DayAstro astro;

  /// Gesetzt, wenn die Prognose für eine bestimmte Fischart gerechnet wurde.
  final Species? species;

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

  /// Mit [species] und [profile] wird die Prognose auf eine Art zugeschnitten:
  /// Saison, Tageszeit (Dämmerung/Nacht), Temperatur, Licht und wie stark die
  /// Art auf Luftdruck reagiert. [personalPeakHours] sind Stunden, zu denen
  /// der Nutzer diese Art auffällig oft gefangen hat.
  BiteForecast forecast(
    DateTime day,
    double lat,
    double lon, {
    WeatherForecast? weather,
    Species? species,
    SpeciesBiteProfile? profile,
    Set<int> personalPeakHours = const {},
  }) {
    final a = astro.day(day, lat, lon);
    final hours = <HourlyBite>[];
    for (var h = 0; h < 24; h++) {
      final t = DateTime(day.year, day.month, day.day, h, 30);
      hours.add(scoreAt(t, a, weather?.at(t),
          profile: profile, speciesName: species?.name, personalPeakHours: personalPeakHours));
    }
    return BiteForecast(day: a.date, hours: hours, astro: a, species: profile == null ? null : species);
  }

  HourlyBite scoreAt(
    DateTime t,
    DayAstro a,
    WeatherSnapshot? w, {
    SpeciesBiteProfile? profile,
    String? speciesName,
    Set<int> personalPeakHours = const {},
  }) {
    final p = profile;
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
        final pts = (18 * (p?.twilight ?? 1) * (1 - dist / 100)).round();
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
      final scaled = (pts * (p?.pressure ?? 1)).round();
      if (scaled != 0) {
        factors.add(BiteFactor(label, scaled));
        score += scaled;
      }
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

    if (p != null) score += _speciesFactors(t, a, w, p, speciesName ?? 'diese Art', personalPeakHours, factors);

    return HourlyBite(t, score.clamp(0, 100), factors);
  }

  int _speciesFactors(
    DateTime t,
    DayAstro a,
    WeatherSnapshot? w,
    SpeciesBiteProfile p,
    String name,
    Set<int> personalPeakHours,
    List<BiteFactor> factors,
  ) {
    var sum = 0;
    void add(String label, int pts) {
      if (pts == 0) return;
      factors.add(BiteFactor(label, pts));
      sum += pts;
    }

    // Saison: 0..1 je Monat → −12..+12
    final season = p.season[t.month - 1];
    final seasonPts = ((season - 0.5) * 24).round();
    if (seasonPts >= 6) {
      add('Hauptsaison für $name', seasonPts);
    } else if (seasonPts <= -6) {
      add('$name ist jetzt wenig aktiv', seasonPts);
    } else {
      add('Saison für $name', seasonPts);
    }

    // Nacht
    final rise = a.sunrise, set = a.sunset;
    final isNight = rise != null && set != null && (t.isBefore(rise.subtract(const Duration(minutes: 45))) || t.isAfter(set.add(const Duration(minutes: 45))));
    final isDay = rise != null && set != null && t.isAfter(rise.add(const Duration(minutes: 90))) && t.isBefore(set.subtract(const Duration(minutes: 90)));
    if (isNight && p.night != 0) add(p.night > 0 ? 'Nachtaktiv' : 'Nachts kaum aktiv', p.night);

    // Licht: lichtscheue Arten mögen Wolken, meiden pralle Sonne
    final clouds = w?.cloudCover;
    if (p.lightShy && isDay && clouds != null) {
      if (clouds >= 70) add('Bedeckter Himmel', 5);
      if (clouds <= 25) add('Grelle Sonne', -6);
    }

    // Temperatur (Luft als Näherung für das Wasser)
    final temp = w?.temperatureC;
    if (temp != null) {
      final t0 = temp.round();
      if (temp < p.minTempC) {
        add('Zu kalt für $name ($t0 °C Luft)', -math.min(12, ((p.minTempC - temp) * 1.5).round()));
      } else if (temp > p.maxTempC) {
        add('Zu warm für $name ($t0 °C Luft)', -math.min(12, ((temp - p.maxTempC) * 1.5).round()));
      } else {
        add('Temperatur passt ($t0 °C Luft)', 4);
      }
    }

    // Eigene Fänge
    if (personalPeakHours.contains(t.hour)) add('Deine Fänge: oft um ${t.hour} Uhr', 6);

    return sum;
  }
}

/// Wie eine Art auf Saison, Tageszeit, Licht, Temperatur und Luftdruck reagiert.
/// Werte sind Erfahrungswerte aus der Angelliteratur, keine Messung.
class SpeciesBiteProfile {
  const SpeciesBiteProfile({
    required this.season,
    required this.minTempC,
    required this.maxTempC,
    this.twilight = 1,
    this.night = 0,
    this.lightShy = false,
    this.pressure = 1,
  });

  /// Aktivität je Monat (Januar bis Dezember), 0 = kaum, 1 = Hochsaison.
  final List<double> season;

  /// Wohlfühlbereich der Lufttemperatur in °C.
  final double minTempC;
  final double maxTempC;

  /// Faktor für den Dämmerungsbonus (1 = wie allgemein).
  final double twilight;

  /// Punkte nachts (negativ = nachts inaktiv).
  final int night;

  /// Meidet helles Licht, mag trübe Tage.
  final bool lightShy;

  /// Faktor, wie stark Luftdruckänderungen wirken.
  final double pressure;
}

/// Stunden, zu denen der Nutzer eine Art auffällig oft gefangen hat: ab fünf
/// Fängen jede Stunde mit mindestens 20 % der Fänge, dazu ihre Nachbarstunden.
Set<int> personalPeakHours(Iterable<DateTime> catchTimes) {
  final times = catchTimes.toList();
  if (times.length < 5) return const {};
  final counts = <int, int>{};
  for (final t in times) {
    counts[t.hour] = (counts[t.hour] ?? 0) + 1;
  }
  final peaks = <int>{};
  counts.forEach((h, c) {
    if (c / times.length >= 0.2) peaks.addAll([(h + 23) % 24, h, (h + 1) % 24]);
  });
  return peaks;
}
