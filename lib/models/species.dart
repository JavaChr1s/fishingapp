import 'dart:math' as math;

enum SpeciesGroup {
  predator('Raubfische'),
  salmonid('Salmoniden'),
  peaceful('Friedfische'),
  marine('Meeresfische'),
  protectedSmall('Geschützte & seltene Arten'),
  lamprey('Neunaugen'),
  crayfish('Krebse');

  const SpeciesGroup(this.label);
  final String label;
}

/// Grobe Körperform für die gezeichneten Fisch-Icons.
enum FishShape { classic, pike, perch, carp, barbel, eel, trout, catfish, flat, sturgeon, small, lamprey, crayfish, cod, mackerel }

class Species {
  const Species(
    this.id,
    this.name,
    this.latin,
    this.group,
    this.shape,
    this.color, {
    this.a,
    this.b,
    this.maxCm = 100,
    this.description = '',
    this.baits = const [],
    this.aliases = const [],
  });

  final String id;
  final String name;
  final String latin;
  final SpeciesGroup group;
  final FishShape shape;
  final int color;

  /// Koeffizienten der Gewicht-Längen-Beziehung W(g) = a · L(cm)^b.
  final double? a;
  final double? b;
  final int maxCm;
  final String description;
  final List<String> baits;
  final List<String> aliases;

  bool get canEstimateWeight => a != null && b != null;

  /// Geschätztes Gewicht in Gramm für eine Länge in cm.
  double? estimateWeightGrams(double lengthCm) {
    if (!canEstimateWeight || lengthCm <= 0) return null;
    return a! * math.pow(lengthCm, b!);
  }

  bool matches(String query) {
    final q = normalize(query);
    if (q.isEmpty) return true;
    if (normalize(name).contains(q)) return true;
    if (normalize(latin).contains(q)) return true;
    return aliases.any((a) => normalize(a).contains(q));
  }

  static String normalize(String s) => s
      .toLowerCase()
      .replaceAll('ä', 'ae')
      .replaceAll('ö', 'oe')
      .replaceAll('ü', 'ue')
      .replaceAll('ß', 'ss')
      .trim();
}
