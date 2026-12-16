import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fangfuchs/data/species_catalog.dart';
import 'package:fangfuchs/models/federal_state.dart';
import 'package:fangfuchs/models/regulation.dart';

/// Prüft alle Regeldateien unter assets/regulations/. Schlägt fehl, sobald eine
/// Datei kaputt ist – so fallen Tippfehler bei Regel-Updates sofort auf.
void main() {
  Map<String, dynamic> raw(FederalState s) =>
      jsonDecode(File('assets/regulations/${s.code}.json').readAsStringSync()) as Map<String, dynamic>;

  test('für jedes Bundesland gibt es genau eine Datei', () {
    final files = Directory('assets/regulations')
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last)
        .where((n) => n.endsWith('.json'))
        .toSet();
    expect(files, {for (final s in FederalState.values) '${s.code}.json'});
  });

  for (final state in FederalState.values) {
    group(state.label, () {
      late StateRegulation reg;
      late Map<String, dynamic> json;

      setUpAll(() {
        json = raw(state);
        reg = StateRegulation.fromJson(json);
      });

      test('Kopfdaten', () {
        expect(json['schemaVersion'], 1);
        expect(reg.state, state);
        expect(reg.legalBasis, isNotEmpty);
        expect(reg.sources, isNotEmpty);
        for (final s in reg.sources) {
          expect(Uri.parse(s.url).isAbsolute, isTrue, reason: s.url);
          expect(s.url, startsWith('https://'), reason: s.url);
        }
        expect(reg.lastChecked.isAfter(DateTime(2025)), isTrue);
        expect(reg.rules.length, greaterThan(15));
      });

      test('alle Arten sind im Katalog', () {
        for (final r in reg.rules) {
          expect(findSpecies(r.speciesId), isNotNull, reason: 'Unbekannte Art "${r.speciesId}" in ${state.code}');
        }
      });

      test('Regeln sind plausibel', () {
        for (final r in reg.rules) {
          final where = '${state.code}/${r.speciesId}';
          if (r.minCm != null) expect(r.minCm, inInclusiveRange(1, 200), reason: where);
          if (r.maxCm != null) expect(r.maxCm, inInclusiveRange(1, 300), reason: where);
          if (r.minCm != null && r.maxCm != null) expect(r.maxCm! > r.minCm!, isTrue, reason: where);
          if (r.dailyLimit != null) expect(r.dailyLimit, inInclusiveRange(1, 50), reason: where);
          if (r.protectedYearRound) {
            expect(r.closedSeasons, isEmpty, reason: '$where: geschützt UND Schonzeit ist widersprüchlich');
          }
          final hasContent = r.protectedYearRound || r.closedSeasons.isNotEmpty || r.minCm != null ||
              r.maxCm != null || r.dailyLimit != null || r.note != null;
          expect(hasContent, isTrue, reason: '$where: leere Regel');
          if (!state.hasCoast) {
            expect(r.water, isNot(WaterType.coastal), reason: '$where: Binnenland ohne Küste');
          }
        }
      });

      test('keine doppelte unbedingte Regel je Art und Gewässer', () {
        final seen = <String>{};
        for (final r in reg.rules.where((r) => !r.isConditional)) {
          final key = '${r.speciesId}|${r.water.key}|${r.closedSeasons.map((s) => s.toJson()).join()}|${r.minCm}';
          expect(seen.add(key), isTrue, reason: 'Doppelte Regel ${state.code}: $key');
        }
      });

      test('Nichtamtliche Länder sind als unsicher gekennzeichnet', () {
        if (reg.verification == Verification.secondary) {
          expect(reg.notes.join(' ').toLowerCase(), anyOf(contains('prüf'), contains('sekundär'), contains('ohne gewähr')));
        }
      });
    });
  }
}
