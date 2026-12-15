/// Angelmontage (Rig) mit Aufbau, Einsatzgebiet und Bauteilen für die Skizze.
enum RigCategory {
  float('Posenmontagen'),
  bottom('Grundmontagen'),
  lure('Kunstköder-Montagen'),
  fly('Fliegenfischen'),
  sea('Meeresmontagen');

  const RigCategory(this.label);
  final String label;
}

enum RigDifficulty {
  easy('Einsteiger'),
  medium('Fortgeschritten'),
  hard('Profi');

  const RigDifficulty(this.label);
  final String label;
}

/// Bauteile, aus denen die Skizze einer Montage von oben (Rute) nach unten
/// (Haken) gezeichnet wird.
enum RigPartKind {
  mainLine,
  stopper,
  bead,
  slidingFloat,
  fixedFloat,
  waggler,
  sbirolino,
  subFloat,
  sinkerSliding,
  sinkerFixed,
  sinkerDropshot,
  shot,
  feeder,
  method,
  swivel,
  boom,
  leader,
  wireLeader,
  hook,
  hair,
  jighead,
  softbait,
  spoon,
  spinner,
  fly,
  pilker,
  sideHooks,
}

class RigPart {
  const RigPart(this.kind, [this.label = '']);
  final RigPartKind kind;

  /// Beschriftung in der Skizze, z. B. „Laufblei 20–40 g“.
  final String label;
}

class Rig {
  const Rig({
    required this.id,
    required this.name,
    required this.category,
    required this.difficulty,
    required this.summary,
    required this.howItWorks,
    required this.parts,
    required this.steps,
    required this.whenToUse,
    this.tips = const [],
    this.legalNote,
  });

  final String id;
  final String name;
  final RigCategory category;
  final RigDifficulty difficulty;

  /// Ein Satz für Listen.
  final String summary;

  /// Warum die Montage fängt.
  final String howItWorks;

  /// Bauteile von oben nach unten (für Skizze und Einkaufsliste).
  final List<RigPart> parts;

  /// Bauanleitung in Schritten.
  final List<String> steps;

  /// Typische Situationen (Gewässer, Jahreszeit, Verhalten der Fische).
  final List<String> whenToUse;
  final List<String> tips;

  /// Hinweis auf rechtliche Grenzen (z. B. lebender Köderfisch).
  final String? legalNote;
}

/// Empfehlung einer Montage für eine Fischart, mit Begründung.
class RigRecommendation {
  const RigRecommendation(this.rigId, this.why, {this.top = false});
  final String rigId;
  final String why;

  /// Erste Wahl für diese Art.
  final bool top;
}
