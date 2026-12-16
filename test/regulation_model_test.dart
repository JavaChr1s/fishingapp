import 'package:flutter_test/flutter_test.dart';
import 'package:fangfuchs/models/regulation.dart';

void main() {
  group('ClosedSeason', () {
    test('innerhalb eines Jahres, Grenzen inklusive', () {
      final s = ClosedSeason.parse('02-15/04-30');
      expect(s.contains(DateTime(2026, 2, 14)), isFalse);
      expect(s.contains(DateTime(2026, 2, 15)), isTrue);
      expect(s.contains(DateTime(2026, 4, 30, 23, 59)), isTrue);
      expect(s.contains(DateTime(2026, 5, 1)), isFalse);
    });

    test('über den Jahreswechsel', () {
      final s = ClosedSeason.parse('10-20/03-15');
      expect(s.wrapsYear, isTrue);
      expect(s.contains(DateTime(2026, 12, 24)), isTrue);
      expect(s.contains(DateTime(2027, 1, 10)), isTrue);
      expect(s.contains(DateTime(2027, 3, 16)), isFalse);
      expect(s.contains(DateTime(2026, 10, 19)), isFalse);
      expect(s.endsAfter(DateTime(2026, 12, 1)), DateTime(2027, 3, 15));
      expect(s.nextStart(DateTime(2026, 6, 1)), DateTime(2026, 10, 20));
    });

    test('Ende Februar gilt auch im Schaltjahr', () {
      final s = ClosedSeason.parse('01-01/02-28');
      expect(s.contains(DateTime(2028, 2, 29)), isTrue);
      final t = ClosedSeason.parse('01-01/02-29');
      expect(t.contains(DateTime(2027, 2, 28)), isTrue);
      expect(t.contains(DateTime(2027, 3, 1)), isFalse);
    });

    test('Schonzeit bis 28.02. endet im Schaltjahr am 29.02. desselben Jahres', () {
      final s = ClosedSeason.parse('01-01/02-28');
      expect(s.endsAfter(DateTime(2028, 2, 29)), DateTime(2028, 2, 29));
      expect(s.endsAfter(DateTime(2028, 1, 10)), DateTime(2028, 2, 29));
      expect(s.endsAfter(DateTime(2027, 1, 10)), DateTime(2027, 2, 28));
    });

    test('ungültige Daten werden abgelehnt', () {
      expect(() => ClosedSeason.parse('13-01/14-01'), throwsFormatException);
      expect(() => ClosedSeason.parse('02-30/03-01'), throwsFormatException);
      expect(() => ClosedSeason.parse('0215-0430'), throwsFormatException);
    });
  });

  group('SpeciesRule', () {
    test('JSON hin und zurück', () {
      final r = SpeciesRule.fromJson({
        'species': 'hecht',
        'closed': ['02-15/04-30'],
        'minCm': 45,
        'water': 'inland',
        'dailyLimit': 2,
        'note': 'x',
        'ref': '§ 2',
        'uncertain': true,
      });
      final back = SpeciesRule.fromJson(r.toJson());
      expect(back.speciesId, 'hecht');
      expect(back.minCm, 45);
      expect(back.dailyLimit, 2);
      expect(back.water, WaterType.inland);
      expect(back.uncertain, isTrue);
      expect(back.closedSeasons.single.format(), '15.02. – 30.04.');
    });

    test('Tippfehler im Feldnamen fällt auf', () {
      expect(() => SpeciesRule.fromJson({'species': 'hecht', 'mincm': 45}), throwsFormatException);
    });

    test('Zusammenfassung', () {
      final r = SpeciesRule(speciesId: 'hecht', closedSeasons: [ClosedSeason.parse('02-15/04-30')], minCm: 45);
      expect(r.summary(), 'Schonzeit 15.02. – 30.04. · ab 45 cm');
      expect(const SpeciesRule(speciesId: 'lachs', protectedYearRound: true).summary(), 'ganzjährig geschont');
    });
  });
}
