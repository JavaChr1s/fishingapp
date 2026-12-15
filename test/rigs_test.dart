import 'package:flutter_test/flutter_test.dart';
import 'package:kescher/data/rigs_catalog.dart';
import 'package:kescher/data/species_catalog.dart';

void main() {
  test('Montagen sind vollständig und eindeutig', () {
    final ids = <String>{};
    for (final r in rigCatalog) {
      expect(ids.add(r.id), isTrue, reason: 'doppelt: ${r.id}');
      expect(r.parts, isNotEmpty, reason: r.id);
      expect(r.steps, isNotEmpty, reason: r.id);
      expect(r.whenToUse, isNotEmpty, reason: r.id);
      expect(r.summary, isNotEmpty, reason: r.id);
    }
  });

  test('Empfehlungen verweisen auf existierende Arten und Montagen', () {
    for (final e in rigsBySpecies.entries) {
      expect(findSpecies(e.key), isNotNull, reason: e.key);
      expect(e.value, isNotEmpty, reason: e.key);
      expect(e.value.where((r) => r.top).length, 1, reason: 'genau eine erste Wahl: ${e.key}');
      for (final r in e.value) {
        expect(findRig(r.rigId), isNotNull, reason: '${e.key} -> ${r.rigId}');
        expect(r.why, isNotEmpty);
      }
    }
  });

  test('Jede Montage wird mindestens einer Art empfohlen', () {
    for (final r in rigCatalog) {
      expect(speciesForRig(r.id), isNotEmpty, reason: r.id);
    }
  });

  test('Wichtige Angelfische haben Montagen', () {
    for (final id in ['hecht', 'zander', 'barsch', 'karpfen', 'aal', 'bachforelle', 'regenbogenforelle', 'dorsch', 'blei', 'rotauge']) {
      expect(rigsForSpecies(id), isNotEmpty, reason: id);
    }
  });
}
