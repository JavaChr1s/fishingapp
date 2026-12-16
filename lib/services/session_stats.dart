import '../models/catch_entry.dart';
import '../models/fishing_session.dart';
import 'astro.dart';
import 'statistics.dart';

/// Kennzahlen eines einzelnen Angeltags.
class SessionSummary {
  SessionSummary(this.session, List<CatchEntry> allCatches, DateTime now)
      : duration = session.duration(now),
        catches = allCatches.where((c) => session.contains(c.time, now)).toList();

  final FishingSession session;
  final Duration duration;
  final List<CatchEntry> catches;

  int get fish => catches.fold(0, (sum, c) => sum + c.count);
  double get hours => duration.inMinutes / 60;
  double get fishPerHour => hours <= 0 ? 0 : fish / hours;

  /// Schneidertag: beendet und kein Fisch.
  bool get isSkunk => !session.isRunning && fish == 0;
}

/// Ein Abschnitt eines Faktors, z. B. „Morgens“ beim Faktor Tageszeit.
class FactorBucket {
  FactorBucket(this.label);
  final String label;
  double hours = 0;
  int fish = 0;
  double get rate => hours <= 0 ? 0 : fish / hours;
}

class ProfileFactor {
  const ProfileFactor(this.title, this.buckets);
  final String title;
  final List<FactorBucket> buckets;

  /// Abschnitt mit der höchsten Fangrate, wenn er auf mindestens [minHours] Stunden beruht.
  FactorBucket? best({double minHours = 2}) {
    FactorBucket? b;
    for (final x in buckets) {
      if (x.hours < minHours || x.fish == 0) continue;
      if (b == null || x.rate > b.rate) b = x;
    }
    return b;
  }
}

/// Persönliches Erfolgsprofil: Unter welchen Bedingungen fängst du (an einem Gewässer) am besten?
///
/// Die Fangrate je Bedingung wird über die Zeit am Wasser berechnet. Dadurch
/// zählen auch Stunden und Tage ohne Fang: Wer abends oft angelt, fängt dort
/// nicht automatisch „besser“. Alles wird auf dem Gerät berechnet.
class SuccessProfile {
  SuccessProfile({
    required List<FishingSession> sessions,
    required List<CatchEntry> catches,
    required DateTime now,
    this.spotId,
  })  : sessions = [
          for (final s in sessions)
            if (spotId == null || s.spotId == spotId) s,
        ],
        catches = [
          for (final c in catches)
            if (spotId == null || c.spotId == spotId) c,
        ] {
    summaries = [for (final s in this.sessions) SessionSummary(s, catches, now)];
    _build(now);
  }

  /// Ab so vielen Angeltagen und Stunden lohnt sich eine Aussage.
  static const minSessions = 3;
  static const minHours = 6.0;

  final String? spotId;
  final List<FishingSession> sessions;

  /// Fänge (am Gewässer), auch ohne Angeltag.
  final List<CatchEntry> catches;
  late final List<SessionSummary> summaries;

  late final ProfileFactor daypart;
  late final ProfileFactor pressure;
  late final ProfileFactor moon;
  late final ProfileFactor season;

  int get sessionCount => summaries.length;
  double get totalHours => summaries.fold(0.0, (sum, s) => sum + s.hours);
  int get totalFish => summaries.fold(0, (sum, s) => sum + s.fish);
  int get skunkDays => summaries.where((s) => s.isSkunk).length;
  double get fishPerHour => totalHours <= 0 ? 0 : totalFish / totalHours;
  bool get enoughData => sessionCount >= minSessions && totalHours >= minHours;

  static const dayparts = ['Nachts (21–4 Uhr)', 'Morgens (4–8 Uhr)', 'Vormittags (8–12 Uhr)', 'Mittags (12–16 Uhr)', 'Abends (16–21 Uhr)'];

  static int daypartIndex(int hour) {
    if (hour >= 21 || hour < 4) return 0;
    if (hour < 8) return 1;
    if (hour < 12) return 2;
    if (hour < 16) return 3;
    return 4;
  }

  static const pressureLabels = ['fallend', 'stabil', 'steigend'];

  static int? pressureIndex(double? trend) {
    if (trend == null) return null;
    if (trend <= -0.6) return 0;
    if (trend < 0.6) return 1;
    return 2;
  }

  static const moonLabels = ['um Neumond', 'zunehmend', 'um Vollmond', 'abnehmend'];

  static int moonIndex(double phase) => (((phase * 4) + 0.5).floor()) % 4;

  static const seasonLabels = ['Frühling', 'Sommer', 'Herbst', 'Winter'];

  static int seasonIndex(int month) => switch (month) {
        3 || 4 || 5 => 0,
        6 || 7 || 8 => 1,
        9 || 10 || 11 => 2,
        _ => 3,
      };

  void _build(DateTime now) {
    final dp = [for (final l in dayparts) FactorBucket(l)];
    final pr = [for (final l in pressureLabels) FactorBucket(l)];
    final mo = [for (final l in moonLabels) FactorBucket(l)];
    final se = [for (final l in seasonLabels) FactorBucket(l)];
    const astro = Astro();
    for (final s in summaries) {
      // Tageszeit: Zeit am Wasser in Viertelstunden auf die Abschnitte verteilen.
      final end = s.session.end ?? now;
      var t = s.session.start;
      while (t.isBefore(end)) {
        final next = t.add(const Duration(minutes: 15));
        final slice = (next.isAfter(end) ? end : next).difference(t).inSeconds / 3600;
        dp[daypartIndex(t.hour)].hours += slice;
        t = next;
      }
      for (final c in s.catches) {
        dp[daypartIndex(c.time.hour)].fish += c.count;
      }
      // Bedingungen beim Start gelten für den ganzen Angeltag.
      final p = pressureIndex(s.session.weather?.pressureTrend3h);
      if (p != null) {
        pr[p].hours += s.hours;
        pr[p].fish += s.fish;
      }
      final mid = s.session.start.add(Duration(minutes: s.duration.inMinutes ~/ 2));
      final m = mo[moonIndex(astro.moonPhase(mid))];
      m.hours += s.hours;
      m.fish += s.fish;
      final sea = se[seasonIndex(s.session.start.month)];
      sea.hours += s.hours;
      sea.fish += s.fish;
    }
    daypart = ProfileFactor('Tageszeit', dp);
    pressure = ProfileFactor('Luftdruck beim Start', pr);
    moon = ProfileFactor('Mond', mo);
    season = ProfileFactor('Jahreszeit', se);
  }

  List<ProfileFactor> get factors => [daypart, pressure, moon, season];

  /// Fängigste Köder, Methoden und Windrichtungen aus den Fängen selbst.
  CatchStatistics get catchStats => CatchStatistics(catches);

  List<CountEntry<String>> byWind() => [
        for (final e in _count(catches
            .where((c) => c.weather?.windDirectionDeg != null)
            .map((c) => ('Wind aus ${c.weather!.windDirectionLabel}', c.count))))
          e,
      ];

  /// Lufttemperatur, bei der die mittlere Hälfte der Fische gefangen wurde.
  (double, double)? temperatureRange() {
    final temps = <double>[
      for (final c in catches)
        if (c.weather?.temperatureC != null)
          for (var i = 0; i < c.count; i++) c.weather!.temperatureC!,
    ]..sort();
    if (temps.length < 4) return null;
    return (temps[(temps.length * 0.25).floor()], temps[((temps.length - 1) * 0.75).ceil()]);
  }

  /// Kurze Sätze für die auffälligsten Muster, stärkstes zuerst.
  List<String> highlights() {
    if (!enoughData || fishPerHour <= 0) return const [];
    final found = <(double, String)>[];
    for (final f in factors) {
      final b = f.best();
      if (b == null || b.fish < 2) continue;
      // Nur zeigen, wenn mindestens zwei Abschnitte genug Zeit haben (sonst gibt es nichts zu vergleichen).
      if (f.buckets.where((x) => x.hours >= 2).length < 2) continue;
      final factor = b.rate / fishPerHour;
      if (factor < 1.3) continue;
      final label = switch (f) {
        _ when identical(f, pressure) => 'Bei ${_lower(b.label)} Luftdruck',
        _ when identical(f, moon) => 'Mit Mond ${b.label}',
        _ when identical(f, season) => 'Im ${b.label}',
        _ => b.label,
      };
      found.add((factor, '$label fängst du ${_rate(b.rate)} Fische pro Stunde, ${_times(factor)} so viel wie im Schnitt.'));
    }
    found.sort((a, b) => b.$1.compareTo(a.$1));
    final bait = catchStats.byBait();
    final out = [for (final f in found) f.$2];
    if (bait.isNotEmpty && bait.first.count >= 3) {
      out.add('Dein fängigster Köder hier: ${bait.first.key} (${bait.first.count} Fische).');
    }
    return out;
  }

  static String _lower(String s) => s == 'stabil' ? 'stabilem' : (s == 'fallend' ? 'fallendem' : 'steigendem');

  static String _rate(double r) => r.toStringAsFixed(r >= 10 ? 0 : 1).replaceAll('.', ',');

  static String _times(double f) {
    if (f >= 1.9) return '${f.toStringAsFixed(f >= 10 ? 0 : 1).replaceAll('.', ',').replaceAll(RegExp(r',0$'), '')}-mal';
    return '${((f - 1) * 100).round()} % mehr als';
  }

  static List<CountEntry<String>> _count(Iterable<(String, int)> keys) {
    final map = <String, int>{};
    for (final (k, n) in keys) {
      map[k] = (map[k] ?? 0) + n;
    }
    final list = [for (final e in map.entries) CountEntry(e.key, e.value)];
    list.sort((a, b) => b.count.compareTo(a.count));
    return list;
  }
}
