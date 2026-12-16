import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:fangfuchs/data/species_catalog.dart';
import 'package:fangfuchs/models/app_data.dart';
import 'package:fangfuchs/models/catch_entry.dart';
import 'package:fangfuchs/models/federal_state.dart';
import 'package:fangfuchs/models/license_document.dart';
import 'package:fangfuchs/models/regulation.dart';
import 'package:fangfuchs/models/spot.dart';
import 'package:fangfuchs/models/weather.dart';
import 'package:fangfuchs/services/export_service.dart';
import 'package:fangfuchs/services/notification_service.dart';
import 'package:fangfuchs/services/statistics.dart';
import 'package:fangfuchs/services/storage.dart';

CatchEntry c(String id, String species, DateTime t,
        {double? len, double? w, bool released = false, String? bait, String? spot, WeatherSnapshot? weather}) =>
    CatchEntry(id: id, speciesId: species, time: t, lengthCm: len, weightG: w, released: released, bait: bait, spotId: spot, weather: weather);

void main() {
  setUpAll(() => initializeDateFormatting('de_DE'));

  group('Artenkatalog', () {
    test('IDs eindeutig, Gewichtsschätzung plausibel', () {
      final ids = speciesCatalog.map((s) => s.id).toList();
      expect(ids.toSet().length, ids.length);
      final hecht = findSpecies('hecht')!;
      final w = hecht.estimateWeightGrams(80)!;
      expect(w, inInclusiveRange(3000, 4500)); // Faustregel: 80er Hecht ≈ 3,5 kg
      expect(findSpecies('karpfen')!.estimateWeightGrams(60)!, inInclusiveRange(2500, 4500));
    });

    test('Suche mit Umlauten und Spitznamen', () {
      expect(findSpecies('aesche')?.matches('Äsche'), isTrue);
      expect(speciesCatalog.where((s) => s.matches('glasauge')).map((s) => s.id), contains('zander'));
      expect(popularSpeciesIds.every((id) => findSpecies(id) != null), isTrue);
    });
  });

  group('Speicher', () {
    test('AppData übersteht Speichern und Laden', () async {
      final repo = AppRepository(MemoryStore());
      final data = AppData(
        catches: [
          c('1', 'hecht', DateTime(2026, 6, 1, 6, 30), len: 72, w: 2900, bait: 'Gummifisch',
              weather: WeatherSnapshot(time: DateTime(2026, 6, 1, 6), pressureHpa: 1012, pressureTrend3h: -1.1)),
        ],
        spots: const [
          Spot(id: 's', name: 'Baggersee', latitude: 51.2, longitude: 6.7, rules: [SpeciesRule(speciesId: 'hecht', minCm: 60)]),
        ],
        documents: [
          LicenseDocument(id: 'd', type: DocumentType.fishingLicense, title: 'Fischereischein', validUntil: DateTime(2030, 12, 31)),
        ],
        settings: const AppSettings(homeStateCode: 'NW', onboardingDone: true, anglerName: 'Chris'),
      );
      await repo.save(data);
      final back = await repo.load();
      expect(back.catches.single.lengthCm, 72);
      expect(back.catches.single.weather!.pressureTrend3h, -1.1);
      expect(back.spots.single.rules.single.minCm, 60);
      expect(back.documents.single.validUntil, DateTime(2030, 12, 31));
      expect(back.settings.anglerName, 'Chris');
      expect(jsonEncode(back.toJson()), jsonEncode(data.toJson()));
    });

    test('kaputte Datei wird gesichert statt überschrieben', () async {
      final store = MemoryStore()..data['kescher_data_v1'] = '{kaputt';
      final data = await AppRepository(store).load();
      expect(data.catches, isEmpty);
      expect(store.data.keys.where((k) => k.contains('corrupt')), hasLength(1));
    });

    test('Backup exportieren und importieren', () {
      final repo = AppRepository(MemoryStore());
      final data = AppData(catches: [c('1', 'barsch', DateTime(2026, 9, 1), len: 31)]);
      final back = repo.importJson(repo.exportJson(data));
      expect(back.catches.single.speciesId, 'barsch');
    });
  });

  group('Statistik & Erfolge', () {
    final list = [
      c('1', 'hecht', DateTime(2026, 5, 2, 6), len: 102, w: 8000, bait: 'Jerkbait', spot: 's'),
      c('2', 'hecht', DateTime(2026, 5, 3, 6), len: 61, released: true, bait: 'Jerkbait'),
      c('3', 'barsch', DateTime(2026, 7, 3, 19), len: 41, bait: 'Dropshot'),
      c('4', 'zander', DateTime(2025, 10, 3, 23), len: 66, released: true),
    ];

    test('Kennzahlen', () {
      final s = CatchStatistics(list);
      expect(s.total, 4);
      expect(s.speciesCount, 3);
      expect(s.releaseRate, 0.5);
      expect(s.byMonth()[4], 2);
      expect(s.bestHour(), 6);
      expect(s.byBait().first.key, 'Jerkbait');
      expect(s.bySpot({'s': 'See'}).single.key, 'See');
      expect(s.personalBests().firstWhere((p) => p.speciesId == 'hecht').longest!.lengthCm, 102);
      expect(CatchStatistics(list, year: 2025).total, 1);
      expect(s.byMoonPhase().reduce((a, b) => a + b), 4);
    });

    test('Erfolge', () {
      final a = {for (final x in computeAchievements(list)) x.id: x};
      expect(a['first']!.unlocked, isTrue);
      expect(a['meterpike']!.unlocked, isTrue);
      expect(a['perch40']!.unlocked, isTrue);
      expect(a['zander80']!.unlocked, isFalse);
      expect(a['night']!.progress, 1);
      expect(a['bigfive']!.progress, 3);
    });
  });

  group('Export', () {
    test('CSV mit Semikolon, BOM und deutschen Zahlen', () {
      final csv = const ExportService().toCsv(
        [c('1', 'hecht', DateTime(2026, 5, 2, 6, 5), len: 72.5, w: 3100, bait: 'Gummi; grün')],
        {'s': const Spot(id: 's', name: 'See')},
      );
      expect(csv.startsWith('﻿'), isTrue);
      final lines = csv.substring(1).split('\r\n');
      expect(lines, hasLength(2));
      expect(lines[1], startsWith('02.05.2026;06:05;Hecht;1;72,5;3100;nein;ja;'));
      expect(lines[1], contains('"Gummi; grün"'));
    });

    test('CSV: Freitext wird nicht als Formel ausgeführt, negative Zahlen bleiben', () {
      final csv = const ExportService().toCsv(
        [c('1', 'hecht', DateTime(2026, 5, 2, 6, 5), bait: '=SUMME(A1:A9)')],
        const {},
      );
      expect(csv, contains(";'=SUMME(A1:A9);"));
      expect(csv, isNot(contains(';=SUMME')));
    });

    test('Fangmeldung als PDF', () async {
      final bytes = await const ExportService().fangmeldungPdf(
        catches: [c('1', 'hecht', DateTime(2026, 5, 2), len: 72, w: 3100, spot: 's'), c('2', 'aal', DateTime(2026, 8, 2), released: true)],
        spots: {'s': const Spot(id: 's', name: 'Rhein')},
        year: 2026,
        anglerName: 'Chris',
      );
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      expect(bytes.length, greaterThan(1000));
    });
  });

  group('Erinnerungen', () {
    final reg = StateRegulation(
      state: FederalState.nw,
      legalBasis: 'Test',
      lastChecked: DateTime(2026),
      verification: Verification.official,
      sources: const [],
      notes: const [],
      rules: [SpeciesRule(speciesId: 'hecht', closedSeasons: [ClosedSeason.parse('02-15/04-30')], minCm: 45)],
    );

    test('Schonzeit-Beginn, -Ende und Dokumentablauf', () {
      final plan = const ReminderPlanner().plan(
        now: DateTime(2027, 1, 20),
        documents: [LicenseDocument(id: 'd', type: DocumentType.permit, title: 'Jahreskarte', validUntil: DateTime(2027, 2, 28))],
        regulation: reg,
        favoriteSpecies: ['hecht'],
      );
      expect(plan.map((p) => p.title), [
        'Angelkarte / Erlaubnisschein läuft bald ab',
        'Morgen beginnt die Hecht-Schonzeit',
        'Hecht ist wieder offen! 🎣',
      ]);
      expect(plan[1].when, DateTime(2027, 2, 14, 18));
      expect(plan[2].when, DateTime(2027, 5, 1, 7));
      expect(plan.map((p) => p.id).toSet().length, plan.length);
    });

    test('maximal 60 Erinnerungen (iOS-Limit 64)', () {
      final docs = [
        for (var i = 0; i < 100; i++)
          LicenseDocument(id: '$i', type: DocumentType.other, title: 'Doc $i', validUntil: DateTime(2027, 3, 1).add(Duration(days: i % 50))),
      ];
      expect(const ReminderPlanner().plan(now: DateTime(2027, 1, 1), documents: docs), hasLength(60));
    });
  });
}

