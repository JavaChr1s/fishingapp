import 'package:flutter_test/flutter_test.dart';
import 'package:fangfuchs/data/knots.dart';
import 'package:fangfuchs/data/rigs_catalog.dart';
import 'package:fangfuchs/data/species_catalog.dart';
import 'package:fangfuchs/widgets/rig_diagram.dart';

void main() {
  test('Montagen sind vollständig und eindeutig', () {
    final ids = <String>{};
    for (final r in rigCatalog) {
      expect(ids.add(r.id), isTrue, reason: 'doppelt: ${r.id}');
      expect(r.parts, isNotEmpty, reason: r.id);
      expect(r.steps, isNotEmpty, reason: r.id);
      expect(r.whenToUse, isNotEmpty, reason: r.id);
      expect(r.summary, isNotEmpty, reason: r.id);
      expect(r.mistakes, isNotEmpty, reason: 'Häufige Fehler fehlen: ${r.id}');
      expect(r.parts.first.kind, RigPartKind.mainLine, reason: r.id);
      for (final p in r.parts) {
        expect(p.label, isNotEmpty, reason: r.id);
        // Eine Variante pro Bild: Alternativen gehören in Rig.variants.
        expect(p.label.toLowerCase(), isNot(contains('oder stahl')), reason: '${r.id}: ${p.label}');
        expect(p.explanation, isNotEmpty, reason: '${r.id}: ${p.label}');
      }
      for (final k in r.knots) {
        expect(findKnot(k), isNotNull, reason: '${r.id}: Knoten $k');
      }
    }
  });

  test('Bauschritte verweisen nur auf vorhandene Bauteile', () {
    final ref = RegExp(r'#(\d+)');
    for (final r in rigCatalog) {
      final used = <int>{};
      for (final s in r.steps) {
        for (final m in ref.allMatches(s)) {
          final n = int.parse(m[1]!);
          expect(n, inInclusiveRange(1, r.parts.length), reason: '${r.id}: $s');
          used.add(n);
        }
      }
      expect(used, isNotEmpty, reason: '${r.id}: Schritte nennen keine Bauteile');
    }
  });

  test('Nahansicht nur, wo es einen Haken oder Köder zu zeigen gibt', () {
    for (final r in rigCatalog.where((r) => r.detail != null)) {
      expect(RigCloseUp.available(r), isTrue, reason: r.id);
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
