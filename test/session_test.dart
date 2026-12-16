import 'package:flutter_test/flutter_test.dart';
import 'package:fangfuchs/models/app_data.dart';
import 'package:fangfuchs/models/catch_entry.dart';
import 'package:fangfuchs/models/fishing_session.dart';
import 'package:fangfuchs/models/weather.dart';
import 'package:fangfuchs/services/session_stats.dart';
import 'package:fangfuchs/services/statistics.dart';

CatchEntry fish(String id, DateTime t, {int count = 1, String? spot, String? bait, String species = 'barsch'}) =>
    CatchEntry(id: id, speciesId: species, time: t, count: count, spotId: spot, bait: bait);

FishingSession day(String id, DateTime start, DateTime end, {String? spot, double? trend}) => FishingSession(
      id: id,
      start: start,
      end: end,
      spotId: spot,
      weather: trend == null ? null : WeatherSnapshot(time: start, pressureTrend3h: trend),
    );

void main() {
  final now = DateTime(2026, 12, 16, 12);

  group('Angeltag', () {
    test('übersteht JSON, alte Daten ohne Angeltage laden weiter', () {
      final s = day('a', DateTime(2026, 5, 1, 5), DateTime(2026, 5, 1, 9), spot: 'see', trend: -1.2);
      final data = AppData(sessions: [s], catches: [fish('1', DateTime(2026, 5, 1, 6), count: 4)]);
      final back = AppData.fromJson(data.toJson());
      expect(back.sessions.single.spotId, 'see');
      expect(back.sessions.single.end, DateTime(2026, 5, 1, 9));
      expect(back.sessions.single.weather?.pressureTrend3h, -1.2);
      expect(back.catches.single.count, 4);
      final old = AppData.fromJson({'catches': [fish('2', now).toJson()..remove('count')]});
      expect(old.sessions, isEmpty);
      expect(old.catches.single.count, 1);
    });

    test('Fänge gehören über die Uhrzeit zum Angeltag, Schneidertag erkannt', () {
      final s1 = day('a', DateTime(2026, 5, 1, 5), DateTime(2026, 5, 1, 9));
      final s2 = day('b', DateTime(2026, 5, 2, 17), DateTime(2026, 5, 2, 20));
      final catches = [fish('1', DateTime(2026, 5, 1, 6), count: 3), fish('2', DateTime(2026, 5, 1, 10))];
      final a = SessionSummary(s1, catches, now);
      expect(a.fish, 3);
      expect(a.hours, 4);
      expect(a.fishPerHour, 0.75);
      expect(a.isSkunk, isFalse);
      expect(SessionSummary(s2, catches, now).isSkunk, isTrue);
    });

    test('Laufender Angeltag zählt bis jetzt und ist kein Schneidertag', () {
      final running = FishingSession(id: 'r', start: now.subtract(const Duration(hours: 2)));
      final s = SessionSummary(running, const [], now);
      expect(s.hours, 2);
      expect(s.isSkunk, isFalse);
    });
  });

  group('Anzahl je Eintrag', () {
    test('Statistik zählt Fische, nicht Einträge', () {
      final stats = CatchStatistics([
        fish('1', DateTime(2026, 6, 1, 7), count: 5, bait: 'Spinner'),
        fish('2', DateTime(2026, 6, 1, 8), bait: 'Wurm'),
      ]);
      expect(stats.total, 6);
      expect(stats.byBait().first.key, 'Spinner');
      expect(stats.byBait().first.count, 5);
      expect(stats.byHour()[7], 5);
      expect(stats.personalBests().single.count, 6);
    });
  });

  group('Erfolgsprofil', () {
    // Drei Angeltage am See: morgens gut, abends nichts. Ein Tag an einem anderen Gewässer.
    final sessions = [
      day('m1', DateTime(2026, 6, 1, 5), DateTime(2026, 6, 1, 8), spot: 'see', trend: -1.5),
      day('m2', DateTime(2026, 6, 8, 5), DateTime(2026, 6, 8, 8), spot: 'see', trend: -1.0),
      day('e1', DateTime(2026, 6, 9, 17), DateTime(2026, 6, 9, 20), spot: 'see', trend: 1.0),
      day('x', DateTime(2026, 6, 10, 5), DateTime(2026, 6, 10, 8), spot: 'fluss'),
    ];
    final catches = [
      fish('1', DateTime(2026, 6, 1, 6), spot: 'see', count: 3, bait: 'Gummifisch'),
      fish('2', DateTime(2026, 6, 8, 6), spot: 'see', count: 2, bait: 'Gummifisch'),
      fish('3', DateTime(2026, 6, 10, 6), spot: 'fluss'),
    ];

    test('filtert nach Gewässer und rechnet Fangrate über Zeit am Wasser', () {
      final p = SuccessProfile(sessions: sessions, catches: catches, now: now, spotId: 'see');
      expect(p.sessionCount, 3);
      expect(p.totalHours, 9);
      expect(p.totalFish, 5);
      expect(p.skunkDays, 1);
      expect(p.enoughData, isTrue);
      final morning = p.daypart.buckets[1];
      expect(morning.hours, closeTo(6, 0.01));
      expect(morning.fish, 5);
      expect(p.daypart.best()!.label, startsWith('Morgens'));
      expect(p.pressure.buckets[0].fish, 5); // fallend
      expect(p.pressure.buckets[2].hours, 3); // steigend, ohne Fang
    });

    test('Hinweise nennen das stärkste Muster und den Köder', () {
      final h = SuccessProfile(sessions: sessions, catches: catches, now: now, spotId: 'see').highlights();
      expect(h, isNotEmpty);
      expect(h.any((s) => s.startsWith('Morgens')), isTrue);
      expect(h.any((s) => s.contains('fallendem Luftdruck')), isTrue);
      expect(h.last, contains('Gummifisch'));
    });

    test('ohne genug Angeltage keine Hinweise', () {
      final p = SuccessProfile(sessions: sessions.take(2).toList(), catches: catches, now: now, spotId: 'see');
      expect(p.enoughData, isFalse);
      expect(p.highlights(), isEmpty);
    });

    test('Tageszeit-Abschnitte und Mondgruppen', () {
      expect(SuccessProfile.daypartIndex(23), 0);
      expect(SuccessProfile.daypartIndex(3), 0);
      expect(SuccessProfile.daypartIndex(4), 1);
      expect(SuccessProfile.daypartIndex(16), 4);
      expect(SuccessProfile.moonIndex(0.02), 0);
      expect(SuccessProfile.moonIndex(0.5), 2);
      expect(SuccessProfile.moonIndex(0.97), 0);
    });
  });
}
