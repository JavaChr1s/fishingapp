import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fangfuchs/data/bite_profiles.dart';
import 'package:fangfuchs/data/species_catalog.dart';
import 'package:fangfuchs/models/species.dart';
import 'package:fangfuchs/models/weather.dart';
import 'package:fangfuchs/services/bite_forecast.dart';
import 'package:fangfuchs/services/fish_recognition.dart';

void main() {
  const berlin = (52.52, 13.405);
  const f = BiteForecaster();

  group('Beißprognose je Art', () {
    test('Profile haben 12 Monatswerte zwischen 0 und 1 und gültige Temperaturen', () {
      for (final e in speciesBiteProfiles.entries) {
        expect(findSpecies(e.key), isNotNull, reason: e.key);
        expect(e.value.season, hasLength(12), reason: e.key);
        expect(e.value.season.every((v) => v >= 0 && v <= 1), isTrue, reason: e.key);
        expect(e.value.minTempC, lessThan(e.value.maxTempC), reason: e.key);
      }
    });

    test('Geschützte Arten, Neunaugen und Krebse bekommen keine Prognose', () {
      for (final s in speciesCatalog) {
        if (s.group == SpeciesGroup.protectedSmall || s.group == SpeciesGroup.lamprey || s.group == SpeciesGroup.crayfish) {
          expect(biteProfileFor(s.id), isNull, reason: s.id);
        }
      }
      expect(biteProfileFor('hecht'), isNotNull);
      expect(biteProfileFor('nase'), isNotNull, reason: 'Fallback über die Gruppe');
    });

    test('Aal beißt im Sommer nachts besser als mittags, im Januar kaum', () {
      final aal = findSpecies('aal')!;
      final summer = f.forecast(DateTime(2026, 7, 15), berlin.$1, berlin.$2,
          species: aal, profile: biteProfileFor('aal'));
      expect(summer.species?.id, 'aal');
      expect(summer.hours[1].score, greaterThan(summer.hours[13].score));
      expect(summer.hours[1].factors.map((x) => x.label), contains('Nachtaktiv'));

      final winter = f.forecast(DateTime(2026, 1, 15), berlin.$1, berlin.$2,
          species: aal, profile: biteProfileFor('aal'));
      expect(winter.dayScore, lessThan(summer.dayScore));
    });

    test('Quappe ist im Winter stärker als im Sommer, Hecht im Herbst', () {
      int day(String id, DateTime d) =>
          f.forecast(d, berlin.$1, berlin.$2, species: findSpecies(id), profile: biteProfileFor(id)).dayScore;
      expect(day('quappe', DateTime(2026, 12, 20)), greaterThan(day('quappe', DateTime(2026, 7, 20))));
      expect(day('hecht', DateTime(2026, 10, 20)), greaterThan(day('hecht', DateTime(2026, 7, 20))));
    });

    test('Temperatur außerhalb des Wohlfühlbereichs kostet Punkte', () {
      final w = WeatherForecast([
        for (var h = 0; h < 24; h++)
          WeatherSnapshot(time: DateTime(2026, 8, 1, h), temperatureC: 33, cloudCover: 10),
      ]);
      final r = f.forecast(DateTime(2026, 8, 1), berlin.$1, berlin.$2,
          weather: w, species: findSpecies('bachforelle'), profile: biteProfileFor('bachforelle'));
      final labels = r.hours[14].factors.map((x) => x.label).join(' | ');
      expect(labels, contains('Zu warm für Bachforelle'));
      expect(labels, contains('Grelle Sonne'));
    });

    test('Ohne Profil bleibt die allgemeine Prognose unverändert', () {
      final a = f.forecast(DateTime(2026, 5, 1), berlin.$1, berlin.$2);
      final b = f.forecast(DateTime(2026, 5, 1), berlin.$1, berlin.$2, species: findSpecies('hecht'));
      expect(b.species, isNull);
      expect([for (final h in b.hours) h.score], [for (final h in a.hours) h.score]);
    });

    test('Beste Stunde ab jetzt und Gewitterwarnung', () {
      final day = DateTime(2026, 8, 1);
      final w = WeatherForecast([
        for (var h = 0; h < 24; h++)
          WeatherSnapshot(time: DateTime(2026, 8, 1, h), icon: h == 10 ? 'thunderstorm' : 'cloudy'),
      ]);
      final r = f.forecast(day, berlin.$1, berlin.$2, weather: w);
      final best = r.bestHour(fromHour: 15);
      expect(best.time.hour, greaterThanOrEqualTo(15));
      expect(r.hours.skip(15).every((h) => h.score <= best.score), isTrue);
      expect(r.bestHour(fromHour: 23).time.hour, 23);
      expect(r.hasThunderstorm(), isTrue);
      expect(r.hasThunderstorm(fromHour: 15), isFalse);
    });

    test('Eigene Fangzeiten: Spitzenstunden ab fünf Fängen', () {
      expect(personalPeakHours([DateTime(2026, 1, 1, 6)]), isEmpty);
      final peaks = personalPeakHours([
        for (var i = 0; i < 4; i++) DateTime(2026, 5, i + 1, 6, 15),
        DateTime(2026, 5, 9, 14),
        DateTime(2026, 5, 10, 22),
      ]);
      expect(peaks, {5, 6, 7});
      final r = f.forecast(DateTime(2026, 5, 20), berlin.$1, berlin.$2,
          species: findSpecies('zander'), profile: biteProfileFor('zander'), personalPeakHours: peaks);
      expect(r.hours[6].factors.map((x) => x.label), contains('Deine Fänge: oft um 6 Uhr'));
    });
  });

  group('Fischerkennung', () {
    test('Antwort wird auf den Katalog abgebildet, Unbekanntes verworfen', () {
      final r = parseRecognition({
        'containsFish': true,
        'candidates': [
          {'id': 'zander', 'confidence': 20, 'reason': 'Glasaugen'},
          {'id': 'hecht', 'confidence': 85, 'reason': 'Entenschnabel'},
          {'id': 'Esox lucius', 'confidence': 50},
          {'id': 'piranha', 'confidence': 99},
          {'id': 'Rutte', 'confidence': -5},
        ],
      }, speciesCatalog);
      expect(r.containsFish, isTrue);
      expect({for (final s in r.suggestions) s.species.id}, {'hecht', 'zander', 'quappe'});
      expect(r.suggestions.first.species.id, 'hecht');
      expect(r.suggestions.first.reason, 'Entenschnabel');
      expect(r.suggestions.firstWhere((s) => s.species.id == 'quappe').confidence, 0);
    });

    test('Kein Fisch auf dem Foto → keine Vorschläge', () {
      final r = parseRecognition({
        'containsFish': false,
        'candidates': [
          {'id': 'hecht', 'confidence': 10},
        ],
      }, speciesCatalog);
      expect(r.isEmpty, isTrue);
      expect(parseRecognition(const {}, speciesCatalog).containsFish, isFalse);
    });

    test('Status und Kanal-Aufruf', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      const channel = MethodChannel('de.fangfuchs/fish_id');
      Map<Object?, Object?>? args;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'availability') return 'appleIntelligenceNotEnabled';
        args = call.arguments as Map<Object?, Object?>;
        return {
          'containsFish': true,
          'candidates': [
            {'id': 'karpfen', 'confidence': 77, 'reason': 'Barteln'},
          ],
        };
      });
      addTearDown(() =>
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final rec = AppleFishRecognizer();
      final status = await rec.status();
      expect(status, FishRecognitionStatus.appleIntelligenceNotEnabled);
      expect(status.worthShowing, isTrue);
      expect(status.hint, contains('Apple Intelligence'));

      final r = await rec.identify('/tmp/fang.jpg');
      expect(args!['path'], '/tmp/fang.jpg');
      expect((args!['species'] as List).length, speciesCatalog.length);
      expect(r.suggestions.single.species.id, 'karpfen');

      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(await rec.status(), FishRecognitionStatus.unsupported);
    });
  });
}
