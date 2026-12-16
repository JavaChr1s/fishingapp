import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fangfuchs/models/federal_state.dart';
import 'package:fangfuchs/models/regulation.dart';
import 'package:fangfuchs/services/rule_checker.dart';

StateRegulation load(String code) => StateRegulation.fromJson(
    jsonDecode(File('assets/regulations/$code.json').readAsStringSync()) as Map<String, dynamic>);

void main() {
  const checker = RuleChecker();
  late StateRegulation nw;

  setUpAll(() => nw = load('NW'));

  group('NRW (amtlich geprüft)', () {
    test('Hecht in der Schonzeit muss zurück', () {
      final r = checker.check(speciesId: 'hecht', date: DateTime(2027, 3, 10), lengthCm: 80, regulation: nw);
      expect(r.status, CheckStatus.mustRelease);
      expect(r.violations.single.title, 'Schonzeit bis 30.04.2027');
    });

    test('Maßiger Hecht im Juni darf mit', () {
      final r = checker.check(speciesId: 'hecht', date: DateTime(2027, 6, 10), lengthCm: 62, regulation: nw);
      expect(r.status, CheckStatus.allowed);
      expect(r.headline, 'Entnahme erlaubt');
    });

    test('Untermaßiger Zander', () {
      final r = checker.check(speciesId: 'zander', date: DateTime(2027, 8, 1), lengthCm: 39.5, regulation: nw);
      expect(r.status, CheckStatus.mustRelease);
      expect(r.violations.single.title, contains('Untermaßig'));
    });

    test('ohne Länge: Hinweis auf Mindestmaß, keine Sperre', () {
      final r = checker.check(speciesId: 'zander', date: DateTime(2027, 8, 1), regulation: nw);
      expect(r.status, CheckStatus.caution);
      expect(r.findings.map((f) => f.title), contains('Mindestmaß 40 cm – bitte messen'));
    });

    test('Übersicht ohne Fang: Mindestmaß allein ist keine Einschränkung', () {
      final r = checker.check(speciesId: 'zander', date: DateTime(2027, 8, 1), regulation: nw, askForLength: false);
      expect(r.status, CheckStatus.allowed);
    });

    test('Lachs ist ganzjährig geschont', () {
      final r = checker.check(speciesId: 'lachs', date: DateTime(2027, 8, 1), lengthCm: 70, regulation: nw);
      expect(r.status, CheckStatus.mustRelease);
      expect(r.violations.first.title, 'Ganzjährig geschont');
    });

    test('Aal im Winter: nur Rhein-Sonderregel → Hinweis statt Verbot', () {
      final r = checker.check(speciesId: 'aal', date: DateTime(2027, 1, 10), lengthCm: 60, regulation: nw);
      expect(r.status, CheckStatus.caution);
      expect(r.findings.first.title, contains('Rheinhauptstrom'));
    });

    test('Schonzeit kündigt sich an', () {
      final r = checker.check(speciesId: 'hecht', date: DateTime(2027, 2, 5), lengthCm: 70, regulation: nw);
      expect(r.status, CheckStatus.allowed);
      expect(r.findings.map((f) => f.title), contains('Schonzeit beginnt in 10 Tagen'));
    });

    test('Art ohne Regel', () {
      final r = checker.check(speciesId: 'rotauge', date: DateTime(2027, 6, 1), regulation: nw);
      expect(r.status, anyOf(CheckStatus.noRules, CheckStatus.allowed));
    });
  });

  group('Gewässerregeln', () {
    const club = [SpeciesRule(speciesId: 'hecht', minCm: 60, dailyLimit: 1)];

    test('strengeres Vereinsmaß greift zusätzlich', () {
      final r = checker.check(
          speciesId: 'hecht', date: DateTime(2027, 6, 10), lengthCm: 55, regulation: nw, waterRules: club, waterName: 'Baggersee');
      expect(r.status, CheckStatus.mustRelease);
      expect(r.violations.single.detail, contains('Gewässerregel Baggersee'));
    });

    test('Tageslimit', () {
      final ok = checker.check(speciesId: 'hecht', date: DateTime(2027, 6, 10), lengthCm: 70, regulation: nw, waterRules: club);
      expect(ok.status, CheckStatus.allowed);
      final full = checker.check(
          speciesId: 'hecht', date: DateTime(2027, 6, 10), lengthCm: 70, regulation: nw, waterRules: club, keptTodaySameSpecies: 1);
      expect(full.status, CheckStatus.mustRelease);
      expect(full.violations.single.title, 'Tageslimit erreicht (1 Stück)');
    });

    test('ohne Bundesland zählen nur Gewässerregeln', () {
      final r = checker.check(speciesId: 'hecht', date: DateTime(2027, 6, 10), lengthCm: 50, waterRules: club);
      expect(r.status, CheckStatus.mustRelease);
    });
  });

  group('Entnahmefenster & unsichere Regeln', () {
    final reg = StateRegulation(
      state: FederalState.nw,
      legalBasis: 'Test',
      lastChecked: DateTime(2026),
      verification: Verification.secondary,
      sources: const [],
      notes: const [],
      rules: const [
        SpeciesRule(speciesId: 'hecht', minCm: 50, maxCm: 90),
        SpeciesRule(speciesId: 'zander', minCm: 45, uncertain: true),
        SpeciesRule(speciesId: 'dorsch', minCm: 38, water: WaterType.coastal),
      ],
    );

    test('Übermaß', () {
      final r = checker.check(speciesId: 'hecht', date: DateTime(2027, 6, 10), lengthCm: 95, regulation: reg);
      expect(r.status, CheckStatus.mustRelease);
      expect(r.violations.single.title, contains('Entnahmefenster'));
    });

    test('unsichere Regel → bitte prüfen', () {
      final r = checker.check(speciesId: 'zander', date: DateTime(2027, 6, 10), lengthCm: 50, regulation: reg);
      expect(r.status, CheckStatus.caution);
    });

    test('Küstenregel gilt nicht im Binnengewässer', () {
      final inland = checker.check(speciesId: 'dorsch', date: DateTime(2027, 6, 10), lengthCm: 30, regulation: reg, water: WaterType.inland);
      expect(inland.status, CheckStatus.noRules);
      final coast = checker.check(speciesId: 'dorsch', date: DateTime(2027, 6, 10), lengthCm: 30, regulation: reg, water: WaterType.coastal);
      expect(coast.status, CheckStatus.mustRelease);
    });
  });

  group('SeasonOverview', () {
    test('NRW im März: Hecht geschont, Lachs geschützt, Zander offen', () {
      final list = const SeasonOverview().forDay(nw, DateTime(2027, 3, 10));
      SpeciesDayStatus of(String id) => list.firstWhere((s) => s.speciesId == id);
      expect(of('hecht').status, SeasonStatus.closed);
      expect(of('hecht').closedUntil, DateTime(2027, 4, 30));
      expect(of('lachs').status, SeasonStatus.protectedYearRound);
      expect(of('zander').status, SeasonStatus.open);
      expect(of('zander').nextClosedStart, DateTime(2027, 4, 1));
      expect(of('zander').minCm, 40);
    });
  });

  group('alle Bundesländer', () {
    test('jede Regel lässt sich an jedem Tag des Jahres prüfen', () {
      for (final code in ['BW', 'BY', 'BE', 'BB', 'HB', 'HH', 'HE', 'MV', 'NI', 'NW', 'RP', 'SL', 'SN', 'ST', 'SH', 'TH']) {
        final reg = load(code);
        for (var d = DateTime(2028); d.year == 2028; d = d.add(const Duration(days: 7))) {
          for (final id in reg.speciesIds) {
            final r = checker.check(speciesId: id, date: d, lengthCm: 30, regulation: reg);
            expect(r.findings, isNotEmpty);
          }
          expect(const SeasonOverview().forDay(reg, d), isNotEmpty);
        }
      }
    });
  });
}
