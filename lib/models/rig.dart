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

/// Bauteile, aus denen die Skizze einer Montage von der Rute zum Haken
/// gezeichnet wird. [note] ist die Erklärung für Einsteiger, wenn das Bauteil
/// keine eigene hat.
enum RigPartKind {
  mainLine('Die Schnur von deiner Rolle. Ihre Stärke richtet sich nach dem Zielfisch.'),
  stopper('Kleiner Knoten oder Gummistopper auf der Hauptschnur. Hier bleibt die Pose stehen. '
      'Der Abstand vom Stopper bis zum Haken ist deine Angeltiefe. Mit feuchten Fingern verschiebbar.'),
  bead('Kleine Kunststoffperle. Sie verhindert, dass der Stopper durch die Öse der Pose rutscht.'),
  slidingFloat('Gleitet frei auf der Schnur, bis sie am Stopper anliegt. Taucht sie ab oder legt sich hin, hat ein Fisch gebissen.'),
  fixedFloat('Sitzt mit zwei kleinen Silikonschläuchen fest auf der Schnur. Nur die bunte Antenne schaut aus dem Wasser.'),
  waggler('Wird nur unten an der Öse festgeklemmt. Die Schnur liegt dadurch unter Wasser und Wind treibt die Pose kaum ab.'),
  indicator('Bunter, schwimmender Bissanzeiger. Stoppt er oder zuckt er, hat ein Fisch die Nymphe genommen.'),
  sbirolino('Durchsichtiges Wurfgewicht mit Röhrchen. Die Schnur läuft hindurch, so kommst du weit hinaus.'),
  subFloat('Unterwasserpose: Auftriebskörper, der den Köder vom Grund nach oben drückt.'),
  sinkerSliding('Blei mit Loch oder Öse, durch das die Schnur frei gleitet. Der Fisch spürt beim Abziehen kein Gewicht.'),
  sinkerFixed('Bleigewicht, das fest an der Montage sitzt.'),
  sinkerDropshot('Längliches Blei mit Klemmöse am Schnurende. Es liegt am Grund und lässt sich verschieben.'),
  shot('Kleine gespaltene Bleikugeln. Mit den Fingern oder einer Flachzange auf die Schnur drücken. '
      'Sie ziehen die Pose so tief ins Wasser, dass nur die Spitze herausschaut.'),
  feeder('Futterkorb aus Draht oder Kunststoff. Wird mit Lockfutter gefüllt und dient zugleich als Wurfgewicht.'),
  method('Flacher Method-Korb mit Rippen. Das Futter wird darum gepresst, der Köder steckt mitten im Futterballen.'),
  swivel('Kleiner Doppelwirbel aus Metall. Verbindet Hauptschnur und Vorfach und verhindert, dass sich die Schnur verdreht.'),
  boom('Fertiges Vorfach mit Seitenarmen. Die Perlen halten die Arme auf Abstand, damit sich nichts verheddert.'),
  leader('Kürzeres, meist dünneres Schnurstück vor dem Haken. Reißt bei einem Hänger nur das Vorfach, bleibt der Rest der Montage heil.'),
  wireLeader('Hechte haben scharfe Zähne und beißen normale Schnur durch. Stahl- oder Titanvorfach ist Pflicht, wo Hechte vorkommen.'),
  hook('Der Haken. Größe und Form richten sich nach Köder und Fisch: je größer die Zahl, desto kleiner der Haken.'),
  hair('Kurzes Schnurstück, das hinter dem Haken herausragt. Der Köder sitzt darauf, der Haken bleibt frei und greift sicher.'),
  jighead('Bleikopf mit fest eingegossenem Haken. Das Gewicht bestimmt, wie schnell der Köder absinkt.'),
  softbait('Weicher Kunstköder aus Gummi, der sich wie ein Beutetier bewegt.'),
  spoon('Gewölbtes Blech, das beim Einholen taumelt und blitzt.'),
  spinner('Kunstköder mit rotierendem Blatt (Spinner), taumelndem Blech (Blinker) oder Tauchschaufel (Wobbler).'),
  fly('Künstliche Fliege aus Federn und Haaren auf einem kleinen Haken.'),
  pilker('Schwerer, glänzender Metallköder mit Drilling. Wird am Grund auf und ab bewegt.'),
  sideHooks('Mehrere kleine Haken an kurzen Seitenarmen übereinander.');

  const RigPartKind(this.note);

  /// Erklärung für Einsteiger.
  final String note;

  /// Schnurabschnitte statt einzelner Bauteile.
  bool get isSegment => this == mainLine || this == leader || this == wireLeader;
}

class RigPart {
  const RigPart(this.kind, this.label, {this.note, this.span = 3, this.at});
  final RigPartKind kind;

  /// Name und Größe, z. B. „Laufblei 20–40 g“.
  final String label;

  /// Eigene Erklärung. Ohne sie gilt [RigPartKind.note].
  final String? note;

  /// Relative Länge eines Schnurabschnitts in der Skizze.
  final double span;

  /// Feste Position in der Skizze (Anteil von Breite und Höhe), nur für
  /// Montagen, die nicht in eine der Standardszenen passen.
  final (double, double)? at;

  String get explanation => note ?? kind.note;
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
    this.detail,
    this.variants = const [],
    this.mistakes = const [],
    this.knots = const [],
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

  /// Bauteile von der Rute zum Haken. Ihre Nummern (ab 1) erscheinen in der
  /// Skizze, in der Teileliste und als `#n` in den Bauschritten.
  final List<RigPart> parts;

  /// Bauanleitung in Schritten. `#3` verweist auf Bauteil Nummer 3.
  final List<String> steps;

  /// Unterschrift der Nahansicht: wie Köder und Haken sitzen.
  final String? detail;

  /// Abwandlungen, z. B. Stahlvorfach in Hechtgewässern. Gehören bewusst
  /// nicht in die Skizze.
  final List<String> variants;

  /// Typische Anfängerfehler.
  final List<String> mistakes;

  /// Knoten, die man für diese Montage braucht (IDs aus knotCatalog).
  final List<String> knots;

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

/// Knoten mit kurzer Anleitung.
class Knot {
  const Knot({required this.id, required this.name, required this.use, required this.steps});
  final String id;
  final String name;

  /// Wofür man ihn braucht.
  final String use;
  final List<String> steps;
}
