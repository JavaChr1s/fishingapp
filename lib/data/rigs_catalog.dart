import '../models/rig.dart';

export '../models/rig.dart';

typedef _P = RigPart;
typedef _K = RigPartKind;

/// Gängige Montagen. Reihenfolge = Anzeige in der Übersicht.
///
/// Jede Montage zeigt nur eine Variante. Abwandlungen (z. B. Stahlvorfach
/// in Hechtgewässern) stehen in [Rig.variants], nicht in der Skizze.
/// In den Bauschritten verweist `#n` auf Bauteil Nummer n.
const List<Rig> rigCatalog = [
  // ------------------------------------------------------------------ Pose
  Rig(
    id: 'stipp',
    name: 'Feste Posenmontage (Stippe)',
    category: RigCategory.float,
    difficulty: RigDifficulty.easy,
    summary: 'Die Klassiker-Montage für Weißfische am Ufer, fein und direkt.',
    howItWorks: 'Die Pose sitzt fest auf der Schnur, die Bleischrote tragen den Köder sanft absinkend vor die Fische. '
        'Jeder zaghafte Biss wird sofort an der Pose sichtbar. Ideal bis etwa zur Rutenlänge Wassertiefe.',
    parts: [
      _P(_K.mainLine, 'Hauptschnur 0,14–0,18 mm'),
      _P(_K.fixedFloat, 'Pose 0,5–2 g, fest'),
      _P(_K.shot, 'Bleischrote als Kette', note: 'Mehrere kleine Schrote dicht untereinander, etwa 30–50 cm über dem Haken. '
          'Sie ziehen die Pose so tief, dass nur die Antenne herausschaut. Das Gewicht steht auf der Pose.'),
      _P(_K.leader, 'Vorfach 0,10–0,14 mm, 30–50 cm', note: 'Fertiges Vorfach mit Haken und Schlaufe, gibt es im Laden. '
          'Etwas dünner als die Hauptschnur, damit bei einem Hänger nur der Haken verloren geht.'),
      _P(_K.hook, 'Haken Gr. 14–18 mit Maden', note: 'Kleiner Haken für Weißfische. Zwei Maden quer am Kopfende einstechen, die Spitze bleibt frei.'),
    ],
    steps: [
      'Schiebe die Pose #2 auf die Hauptschnur #1: oben durch den Silikonschlauch an der Antenne, unten durch den Schlauch am Kiel.',
      'Binde ans Ende der Hauptschnur eine kleine Chirurgenschlaufe.',
      'Drücke die Bleischrote #3 etwa 30–50 cm über der Schlaufe auf die Schnur, bis nur noch die Antenne der Pose aus dem Wasser schaut. Probiere das in einem Eimer oder direkt am Ufer.',
      'Hänge das Vorfach #4 Schlaufe in Schlaufe ein.',
      'Lote die Tiefe aus: Klemme ein Lotblei an den Haken #5 und schiebe die Pose so lange, bis sie gerade an der Oberfläche steht. Dann liegt der Köder genau am Grund.',
      'Ködere zwei Maden an, wirf aus und beobachte die Antenne. Zieht sie ab, schlägst du mit einem kurzen Ruck aus dem Handgelenk an.',
    ],
    detail: 'Zwei Maden quer am dicken Ende einstechen. Die Hakenspitze schaut heraus, sonst greift der Haken beim Anschlag nicht.',
    knots: ['schlaufe'],
    mistakes: [
      'Pose zu wenig bebleit: sie liegt zu hoch und ein vorsichtiger Fisch spürt den Widerstand.',
      'Tiefe nicht ausgelotet: der Köder hängt im Mittelwasser, die Fische fressen aber am Grund.',
      'Zu großer Haken für kleine Köder.',
    ],
    whenToUse: ['Teiche, Kanäle und ruhige Flussbereiche', 'Weißfische in Ufernähe', 'Kinder und Einsteiger'],
    tips: ['Lieber oft und wenig anfüttern als einmal viel.', 'Feineres Vorfach bringt bei Kälte deutlich mehr Bisse.'],
  ),
  Rig(
    id: 'laufpose',
    name: 'Laufposenmontage',
    category: RigCategory.float,
    difficulty: RigDifficulty.easy,
    summary: 'Pose gleitet auf der Schnur, ein Stopper legt die Tiefe fest. Für tiefes Wasser.',
    howItWorks: 'Weil die Pose frei läuft, lässt sich auch in 5 m Tiefe bequem werfen. Der Stopperknoten bestimmt, '
        'in welcher Tiefe der Köder schwebt. Der Fisch spürt beim Anbiss kaum Widerstand.',
    parts: [
      _P(_K.mainLine, 'Hauptschnur 0,20–0,30 mm'),
      _P(_K.stopper, 'Stopperknoten'),
      _P(_K.bead, 'Stopperperle'),
      _P(_K.slidingFloat, 'Laufpose 2–10 g'),
      _P(_K.sinkerSliding, 'Bleiolive 2–8 g', note: 'Das Hauptgewicht der Montage. Die Schnur läuft durch die Olive hindurch. '
          'Das Gewicht steht auf der Pose, z. B. „6 g“: dann 6 g Blei verwenden.'),
      _P(_K.swivel, 'Kleiner Wirbel Gr. 12', note: 'Verbindet Hauptschnur und Vorfach. Zugleich stoppt er die Olive, damit sie nicht bis zum Haken rutscht.'),
      _P(_K.leader, 'Vorfach 0,18–0,22 mm, 40 cm'),
      _P(_K.hook, 'Haken Gr. 6–10 mit Wurm', note: 'Wurm einmal am Kopfende und einmal in der Mitte einstechen. Die Enden dürfen sich frei bewegen.'),
    ],
    steps: [
      'Binde den Stopperknoten #2 auf die Hauptschnur #1 (oder schiebe einen Gummistopper auf).',
      'Fädle die Stopperperle #3 und dann die Laufpose #4 auf. Die Schnur läuft durch die Öse oder das Röhrchen der Pose.',
      'Fädle die Bleiolive #5 auf.',
      'Binde den Wirbel #6 mit einem Clinchknoten ans Schnurende.',
      'Binde das Vorfach #7 an die andere Öse des Wirbels und am Ende den Haken #8 (oder nimm ein fertiges Vorfach).',
      'Tiefe einstellen: Schiebe den Stopper so weit nach oben, wie das Wasser tief ist. Liegt die Pose nach dem Wurf flach, ist der Köder am Grund: dann den Stopper etwas nach unten schieben.',
    ],
    detail: 'Wurm zweimal einstechen, die Enden hängen frei und bewegen sich. Die Hakenspitze bleibt frei.',
    knots: ['stopper', 'clinch'],
    mistakes: [
      'Ohne Perle rutscht der Stopperknoten durch die Posenöse, die Tiefe stimmt nicht mehr.',
      'Zu leichte Olive: die Pose steht zu hoch und wird vom Wind verschoben.',
      'Stopperknoten-Enden zu kurz abgeschnitten: der Knoten rutscht beim Werfen.',
    ],
    whenToUse: ['Tiefe Seen und Talsperren', 'Schleie, Karpfen und Brassen am Futterplatz', 'Barsch mit Wurm an Kanten'],
    tips: ['Pose leicht unterbebleien, dann zeigen auch Heberbisse an.'],
  ),
  Rig(
    id: 'waggler',
    name: 'Waggler-Montage',
    category: RigCategory.float,
    difficulty: RigDifficulty.medium,
    summary: 'Nur unten fixierte Pose für weite Würfe und Wind.',
    howItWorks: 'Der Waggler hängt nur mit der Öse an der Schnur, das Gewicht steckt größtenteils in der Pose. '
        'Die Schnur wird unter Wasser gezogen, Wind und Drift greifen kaum an.',
    parts: [
      _P(_K.mainLine, 'Sinkende Schnur 0,16–0,20 mm'),
      _P(_K.waggler, 'Waggler 4–12 g'),
      _P(_K.shot, 'Kleine Schrote Richtung Haken', note: 'Wenige kleine Schrote im unteren Drittel. Sie lassen den Köder langsam und natürlich absinken.'),
      _P(_K.leader, 'Vorfach 0,12–0,16 mm'),
      _P(_K.hook, 'Haken Gr. 14–18 mit Maden'),
    ],
    steps: [
      'Fädle den Waggler #2 durch die Öse am unteren Ende auf die Hauptschnur #1.',
      'Klemme direkt unter und über der Öse je einen größeren Schrot fest. Sie halten die Pose und tragen das meiste Gewicht.',
      'Verteile ein paar kleine Schrote #3 im unteren Drittel der Schnur.',
      'Hänge das Vorfach #4 Schlaufe in Schlaufe ein, Maden an den Haken #5.',
      'Nach dem Wurf die Rutenspitze unter Wasser halten und die Schnur kurz einkurbeln, damit sie absinkt und der Wind nicht mehr daran zieht.',
    ],
    detail: 'Zwei Maden quer am dicken Ende einstechen, die Spitze schaut heraus.',
    knots: ['schlaufe'],
    mistakes: [
      'Schwimmende Schnur verwenden: der Wind zieht die Pose sofort weg.',
      'Pose oben und unten fixieren wie eine Stipppose: dann verheddert sie sich beim Weitwurf.',
    ],
    whenToUse: ['Größere Distanzen auf Seen', 'Wind von der Seite', 'Rotfedern und Brassen weiter draußen'],
  ),
  Rig(
    id: 'raubfisch_pose',
    name: 'Köderfisch an der Pose',
    category: RigCategory.float,
    difficulty: RigDifficulty.easy,
    summary: 'Toter Köderfisch schwebt unter einer kräftigen Laufpose. Klassiker für Hecht.',
    howItWorks: 'Der Köderfisch hängt im Freiwasser oder knapp über Kraut, genau dort, wo Hechte lauern. '
        'Die Pose zeigt den Biss deutlich an und lässt sich mit dem Wind über große Flächen treiben.',
    parts: [
      _P(_K.mainLine, 'Hauptschnur 0,30–0,35 mm'),
      _P(_K.stopper, 'Stopperknoten'),
      _P(_K.bead, 'Stopperperle'),
      _P(_K.slidingFloat, 'Hechtpose 10–20 g'),
      _P(_K.sinkerSliding, 'Bleiolive 8–15 g', note: 'Hauptgewicht passend zur Tragkraft der Pose. Die Schnur läuft durch die Olive.'),
      _P(_K.swivel, 'Karabinerwirbel', note: 'Wirbel mit Sicherheitskarabiner. Daran hängst du das Stahlvorfach ein und wechselst es schnell.'),
      _P(_K.wireLeader, 'Stahlvorfach 40–50 cm'),
      _P(_K.hook, 'Einzelhaken Gr. 1/0, toter Köderfisch', note: 'Einzelhaken quer durch den Rücken vor der Rückenflosse. Der Köderfisch hängt dann waagerecht wie ein schwimmender Fisch.'),
    ],
    steps: [
      'Stopperknoten #2, Perle #3 und die Hechtpose #4 auf die Hauptschnur #1 fädeln.',
      'Bleiolive #5 auffädeln und den Karabinerwirbel #6 mit Clinchknoten anbinden.',
      'Stahlvorfach #7 in den Karabiner einhängen und den Karabiner schließen.',
      'Köderfisch (Rotauge, Laube, 8–15 cm) mit dem Haken #8 quer durch den Rücken vor der Rückenflosse anködern.',
      'Tiefe so einstellen, dass der Köder etwa 50 cm über Kraut oder Grund steht.',
      'Taucht die Pose ab, kurz warten, bis die Schnur straff wird, dann kräftig anschlagen.',
    ],
    detail: 'Einzelhaken quer durch den Rücken vor der Rückenflosse, die Spitze schaut oben heraus. So hängt der Köderfisch waagerecht.',
    knots: ['stopper', 'clinch'],
    mistakes: [
      'Monofiles Vorfach in Hechtgewässern: Hechte beißen es durch und bleiben mit dem Haken im Maul zurück.',
      'Zu lange mit dem Anschlag warten: der Hecht schluckt den Köder tief.',
      'Zu kleine Pose: der Köderfisch zieht sie unter Wasser, du erkennst keinen Biss.',
    ],
    whenToUse: ['Herbst und Winter an Seen', 'Krautfelder, Schilfkanten', 'Hecht, im Trüben auch Zander'],
    tips: ['Eine Abhakmatte und eine lange Lösezange gehören beim Hechtangeln immer dazu.'],
    legalNote: 'Lebende Köderfische sind in fast allen Bundesländern verboten. Prüfe zudem, ob Drillinge an deinem Gewässer erlaubt sind.',
  ),
  Rig(
    id: 'sbirolino',
    name: 'Sbirolino-Montage',
    category: RigCategory.float,
    difficulty: RigDifficulty.medium,
    summary: 'Wurfgewicht mit langem Vorfach, der Köder wird langsam eingeholt.',
    howItWorks: 'Der Sbirolino bringt Wurfweite, das 1,5–3 m lange Vorfach lässt Teig, Bienenmade oder Fliege '
        'langsam und natürlich durchs Wasser taumeln. Die Sinkrate des Sbiros bestimmt die Lauftiefe.',
    parts: [
      _P(_K.mainLine, 'Hauptschnur 0,20–0,22 mm'),
      _P(_K.sbirolino, 'Sbirolino 10–25 g, langsam sinkend'),
      _P(_K.bead, 'Gummiperle', note: 'Puffer zwischen Sbirolino und Wirbel. Schützt den Knoten beim Werfen.'),
      _P(_K.swivel, 'Wirbel Gr. 10'),
      _P(_K.leader, 'Vorfach 1,5–2,5 m, 0,16 mm', span: 5),
      _P(_K.hook, 'Haken Gr. 8–12 mit Forellenteig', note: 'Teig zu einer kleinen Kugel oder Raupe um den Haken kneten, die Spitze schaut leicht heraus.'),
    ],
    steps: [
      'Fädle den Sbirolino #2 mit dem dünnen Ende Richtung Rute auf die Hauptschnur #1.',
      'Dahinter die Gummiperle #3 auffädeln.',
      'Wirbel #4 mit Clinchknoten ans Schnurende binden.',
      'Vorfach #5 mit Haken #6 an die andere Wirbelöse binden. Das Vorfach darf so lang sein wie die Rute.',
      'Teig um den Haken kneten.',
      'Weit werfen, kurz absinken lassen (pro Sekunde etwa 10 cm) und dann sehr langsam mit Pausen einholen.',
    ],
    detail: 'Forellenteig um den Haken geknetet. Er schwimmt auf und lockt mit Farbe und Duft.',
    knots: ['clinch'],
    mistakes: [
      'Sbirolino falsch herum aufgefädelt: die Montage verheddert sich beim Wurf.',
      'Zu schnell eingeholt: der Köder läuft zu hoch und zu hektisch.',
      'Beim Wurf nicht abgebremst: das lange Vorfach überholt den Sbiro und verwickelt sich. Kurz vor dem Aufprall den Finger an die Spule legen.',
    ],
    whenToUse: ['Forellenseen und Angelteiche', 'Forellen, die im Mittelwasser stehen'],
    tips: ['Schwimmender Teig hält den Köder über dem Grund und lockt zusätzlich mit Farbe.'],
  ),

  // ------------------------------------------------------------------ Grund
  Rig(
    id: 'laufblei',
    name: 'Laufblei-Grundmontage',
    category: RigCategory.bottom,
    difficulty: RigDifficulty.easy,
    summary: 'Das Blei läuft frei auf der Schnur, der Fisch nimmt den Köder ohne Widerstand.',
    howItWorks: 'Der Köder liegt am Grund, wo viele Fische fressen. Weil die Schnur durch das Blei gleitet, '
        'spürt der Fisch beim Abziehen kein Gewicht und lässt den Köder nicht los.',
    parts: [
      _P(_K.mainLine, 'Hauptschnur 0,25–0,30 mm'),
      _P(_K.sinkerSliding, 'Laufblei 20–60 g'),
      _P(_K.bead, 'Gummiperle', note: 'Schützt den Knoten am Wirbel, damit das Blei ihn beim Werfen nicht beschädigt.'),
      _P(_K.swivel, 'Wirbel Gr. 8', note: 'Verbindet Hauptschnur und Vorfach und stoppt das Laufblei.'),
      _P(_K.leader, 'Vorfach 0,22 mm, 40–60 cm'),
      _P(_K.hook, 'Haken Gr. 4–8 mit Tauwurm', note: 'Tauwurm zwei- bis dreimal aufziehen, die Hakenspitze schaut heraus.'),
    ],
    steps: [
      'Fädle das Laufblei #2 auf die Hauptschnur #1.',
      'Fädle die Gummiperle #3 auf.',
      'Binde den Wirbel #4 mit einem Clinchknoten ans Schnurende.',
      'Binde das Vorfach #5 an die andere Öse des Wirbels und den Haken #6 ans Ende (oder nimm ein fertiges Vorfach).',
      'Köder anbringen, auswerfen und warten, bis das Blei am Grund liegt.',
      'Schnur straff kurbeln, Rute ablegen und einen Bissanzeiger einhängen. Bei einem Biss läuft die Schnur ab: kurz warten, dann anschlagen.',
    ],
    detail: 'Tauwurm zwei- bis dreimal auf den Haken schieben, die Spitze bleibt frei.',
    knots: ['clinch'],
    mistakes: [
      'Perle vergessen: das Blei schlägt beim Wurf auf den Knoten und schwächt ihn.',
      'Schnur nicht gestrafft: der Biss ist an der Rute nicht zu sehen.',
      'Zu leichtes Blei in der Strömung: die Montage treibt ans Ufer.',
    ],
    whenToUse: ['Aal und Quappe in der Nacht', 'Brassen, Barben und Döbel im Fluss', 'Allrounder für fast jedes Gewässer'],
    tips: ['In der Strömung Krallen- oder Birnenblei verwenden, das liegen bleibt.'],
  ),
  Rig(
    id: 'koederfisch_grund',
    name: 'Köderfisch auf Grund',
    category: RigCategory.bottom,
    difficulty: RigDifficulty.medium,
    summary: 'Toter Köderfisch am Grund. Für Zander und große Aale.',
    howItWorks: 'Zander und große Aale suchen am Grund nach toten oder kranken Fischen. Ein Laufblei lässt sie den '
        'Köder widerstandslos nehmen.',
    parts: [
      _P(_K.mainLine, 'Hauptschnur 0,30 mm'),
      _P(_K.sinkerSliding, 'Laufblei 30–60 g'),
      _P(_K.bead, 'Gummiperle', note: 'Schützt den Knoten am Wirbel vor dem Blei.'),
      _P(_K.swivel, 'Wirbel Gr. 6'),
      _P(_K.leader, 'Fluorocarbon-Vorfach 0,30 mm, 60 cm', note: 'Fluorocarbon ist unter Wasser kaum sichtbar. Zander sind vorsichtig und lassen dicke Vorfächer oft liegen.'),
      _P(_K.hook, 'Einzelhaken Gr. 2, Köderfisch 8–12 cm', note: 'Haken durch beide Lippen von unten nach oben. Der Köderfisch liegt so gerade am Grund.'),
    ],
    steps: [
      'Laufblei #2 und Gummiperle #3 auf die Hauptschnur #1 fädeln.',
      'Wirbel #4 mit Clinchknoten anbinden.',
      'Fluorocarbon-Vorfach #5 an den Wirbel und den Haken #6 ans Ende binden.',
      'Köderfisch durch beide Lippen anködern.',
      'Auswerfen, Schnur leicht straffen und den Bügel der Rolle öffnen (oder Freilauf einschalten). So kann der Fisch Schnur abziehen.',
      'Läuft Schnur ab, warten bis der Fisch nach einer Pause erneut abzieht. Dann Bügel schließen und anschlagen.',
    ],
    detail: 'Haken von unten durch beide Lippen. Der Köderfisch bleibt gerade und sieht natürlich aus.',
    knots: ['clinch'],
    variants: ['Wo Hechte vorkommen: statt Fluorocarbon ein Stahl- oder Titanvorfach verwenden, sonst beißt ein Hecht die Schnur durch.'],
    mistakes: [
      'Bügel geschlossen: der Zander spürt sofort Widerstand und lässt los.',
      'Zu früh angeschlagen: der Fisch hat den Köder noch quer im Maul.',
    ],
    whenToUse: ['Abenddämmerung und Nacht', 'Steinpackungen, Buhnen, Hafeneinfahrten', 'Trübes Wasser'],
    legalNote: 'Nur tote Köderfische verwenden. Lebende Köderfische sind in fast allen Bundesländern verboten.',
  ),
  Rig(
    id: 'feeder',
    name: 'Feedermontage (Schlaufe)',
    category: RigCategory.bottom,
    difficulty: RigDifficulty.medium,
    summary: 'Futterkorb bringt Lockfutter und Köder punktgenau an dieselbe Stelle.',
    howItWorks: 'Mit jedem Wurf landet frisches Futter direkt neben dem Hakenköder. Die sensible Feederspitze zeigt '
        'selbst vorsichtige Bisse großer Brassen an. Die Schlaufe wirkt wie eine Selbsthakmontage.',
    parts: [
      _P(_K.mainLine, 'Hauptschnur 0,20–0,25 mm'),
      _P(_K.feeder, 'Futterkorb 20–60 g', note: 'Läuft mit seinem Wirbel frei in einer 20 cm langen Schlaufe am Schnurende. Mit Lockfutter füllen.'),
      _P(_K.swivel, 'Kleiner Wirbel', note: 'Sitzt am unteren Ende der Schlaufe. Hier wird das Vorfach eingehängt.'),
      _P(_K.leader, 'Vorfach 0,14–0,16 mm, 60–80 cm'),
      _P(_K.hook, 'Haken Gr. 12–16 mit Maden'),
    ],
    steps: [
      'Fädle den Futterkorb #2 mit seinem Wirbel auf die Hauptschnur #1.',
      'Lege das Schnurende 40 cm doppelt und binde eine große Chirurgenschlaufe von etwa 20 cm. Der Korb läuft nun in dieser Schlaufe.',
      'Binde am unteren Ende der Schlaufe einen kleinen Wirbel #3 an (oder eine kleine Schlaufe).',
      'Hänge das Vorfach #4 mit Haken #5 ein.',
      'Futterkorb mit feuchtem Lockfutter füllen, immer auf dieselbe Stelle werfen und die Wurfweite am Schnurclip der Rolle markieren.',
      'Rute mit hoher Spitze ablegen. Zuckt oder biegt sich die Spitze, anschlagen.',
    ],
    detail: 'Maden quer am dicken Ende einstechen, die Spitze bleibt frei.',
    knots: ['schlaufe', 'clinch'],
    mistakes: [
      'Jedes Mal an eine andere Stelle werfen: dann entsteht kein Futterplatz.',
      'Futter zu trocken: es fällt schon beim Wurf aus dem Korb.',
      'Vorfach zu kurz bei vorsichtigen Fischen: mit 60–80 cm beginnen und bei Fehlbissen verlängern.',
    ],
    whenToUse: ['Brassen, Güster und Barben', 'Flüsse und große Seen', 'Wenn die Fische weiter draußen stehen'],
  ),
  Rig(
    id: 'method',
    name: 'Method-Feeder',
    category: RigCategory.bottom,
    difficulty: RigDifficulty.easy,
    summary: 'Köder sitzt direkt im Futterballen. Sehr effektiv auf Karpfen und Brassen.',
    howItWorks: 'Der Fisch frisst sich durch den Futterballen und nimmt den Köder gleich mit. Das schwere Korbgewicht '
        'hakt ihn dabei selbst. Kurzes Vorfach, kaum Fehlbisse.',
    parts: [
      _P(_K.mainLine, 'Hauptschnur 0,22–0,28 mm'),
      _P(_K.method, 'Method-Korb 20–40 g (Inline)'),
      _P(_K.leader, 'Fertiges Haarvorfach 10 cm', span: 1.6, note: 'Kurzes Vorfach mit Haken und Haar. Gibt es fertig, das spart am Anfang viel Zeit.'),
      _P(_K.hook, 'Haken Gr. 10–14'),
      _P(_K.hair, 'Haar mit Pellet oder Wafter', note: 'Der Köder sitzt auf dem Haar hinter dem Haken. Pellets mit einem Ködergummi, Wafter mit einem Boiliestopper.'),
    ],
    steps: [
      'Fädle den Method-Korb #2 auf die Hauptschnur #1 und binde den mitgelieferten Schnellwechselwirbel an. Schiebe ihn in den Korb, bis er einrastet.',
      'Hänge das fertige Haarvorfach #3 in den Schnellwechselwirbel.',
      'Ziehe den Köder auf das Haar #5.',
      'Lege den Köder in die Methodform, fülle sie mit feuchtem Futter und drücke den Korb hinein. Der Köder steckt jetzt im Futterballen.',
      'Kurz werfen, Schnur straffen. Der Biss kommt meist als harter Ruck: der Fisch hat sich schon selbst gehakt.',
    ],
    detail: 'Der Köder sitzt auf dem Haar direkt hinter dem Hakenbogen. Der Haken bleibt frei und greift sofort.',
    knots: ['clinch'],
    mistakes: [
      'Futter zu trocken: der Ballen fällt beim Wurf ab.',
      'Zu langes Vorfach: der Fisch hakt sich nicht mehr selbst.',
    ],
    whenToUse: ['Angelteiche und Karpfenseen', 'Karpfen, Schleie, Brassen und Karauschen'],
  ),
  Rig(
    id: 'haar',
    name: 'Haar-Selbsthakmontage (Boilie)',
    category: RigCategory.bottom,
    difficulty: RigDifficulty.medium,
    summary: 'Boilie am Haar und Festblei: der Karpfen hakt sich selbst.',
    howItWorks: 'Der Köder hängt nicht am Haken, sondern an einem kurzen Haar dahinter. Saugt der Karpfen den Boilie ein, '
        'dreht sich der freie Haken in die Unterlippe. Das feste Blei setzt ihn, wenn der Fisch flüchtet.',
    parts: [
      _P(_K.mainLine, 'Hauptschnur 0,30–0,35 mm'),
      _P(_K.sinkerFixed, 'Blei 80–110 g im Safety-Clip', note: 'Festblei, eingehängt in einen Safety-Clip aus Kunststoff. '
          'Reißt die Schnur, rutscht das Blei aus dem Clip und der Fisch schwimmt frei.'),
      _P(_K.swivel, 'Wirbel im Clip', note: 'Sitzt fest im Safety-Clip. Daran ist das Vorfach geknotet.'),
      _P(_K.leader, 'Geflochtenes Vorfach 20 cm', span: 2.4, note: 'Weiche, geflochtene Vorfachschnur. Liegt flach am Grund, der Karpfen bemerkt sie nicht.'),
      _P(_K.hook, 'Karpfenhaken Gr. 4–6'),
      _P(_K.hair, 'Haar mit Boilie 15–20 mm', note: 'Der Boilie sitzt auf dem Haar, gesichert mit einem kleinen Boiliestopper. Zwischen Boilie und Hakenbogen etwa 5 mm Abstand.'),
    ],
    steps: [
      'Fädle das Tail-Rubber und den Safety-Clip auf die Hauptschnur #1. Binde den Wirbel #3 ans Schnurende und drücke ihn fest in den Clip.',
      'Hänge das Blei #2 in den Clip und schiebe das Tail-Rubber nur halb darüber, damit das Blei sich lösen kann.',
      'Binde das Vorfach #4 mit dem Knotless-Knot an den Haken #5 und lass dabei ein 2 cm langes Haar #6 stehen.',
      'Ziehe den Boilie mit der Ködernadel auf das Haar und sichere ihn mit einem Boiliestopper.',
      'Binde das andere Vorfachende mit einem Clinchknoten an den Wirbel im Clip.',
      'Auswerfen, Schnur straffen und die Rute mit Bissanzeiger ablegen. Den Freilauf der Rolle einschalten, damit der Fisch die Rute nicht ins Wasser zieht.',
    ],
    detail: 'Der Boilie hängt am Haar knapp hinter dem Hakenbogen. Saugt der Karpfen ihn ein, dreht sich der freie Haken in die Lippe.',
    knots: ['knotless', 'clinch'],
    mistakes: [
      'Tail-Rubber ganz über den Clip geschoben: das Blei löst sich bei einem Abriss nicht mehr.',
      'Haar zu lang: der Haken greift nicht und der Karpfen spuckt den Köder aus.',
      'Freilauf vergessen: ein großer Karpfen zieht die Rute vom Halter.',
    ],
    whenToUse: ['Gezieltes Karpfenangeln über mehrere Stunden', 'Futterplätze mit Boilies oder Partikeln'],
    tips: ['Ein Stück PVA-Schnur mit drei Boilies am Haken bildet einen kleinen Futterplatz direkt am Köder.'],
  ),
  Rig(
    id: 'wels_u_pose',
    name: 'U-Posen-Montage (Wels)',
    category: RigCategory.bottom,
    difficulty: RigDifficulty.hard,
    summary: 'Blei am Grund, eine Unterwasserpose hebt den Köder ins Mittelwasser.',
    howItWorks: 'Das schwere Blei hält die Montage am Platz. Vom Wirbel steigt das Vorfach nach oben, die '
        'Unterwasserpose hält Tauwurmbündel oder Köderfisch in der Fressebene jagender Welse.',
    parts: [
      _P(_K.mainLine, 'Geflecht 0,40–0,50 mm', at: (0.3, 0.4)),
      _P(_K.swivel, 'Großer Wirbel', at: (0.5, 0.74), note: 'Verbindet Hauptschnur, Vorfach und die Sollbruchstelle zum Blei.'),
      _P(_K.sinkerFixed, 'Abreißblei 150–250 g', at: (0.4, 0.83),
          note: 'Schweres Blei an einem dünneren Schnurstück (Sollbruchstelle). Im Drill reißt es ab, der Wels kann nicht hängen bleiben.'),
      _P(_K.leader, 'Vorfach 1–1,5 m, 0,80 mm', at: (0.55, 0.55)),
      _P(_K.subFloat, 'U-Pose 20–40 g Auftrieb', at: (0.6, 0.36)),
      _P(_K.hook, 'Welshaken 6/0, Tauwurmbündel', at: (0.74, 0.46), note: '5–8 Tauwürmer quer durch die Mitte aufziehen. Das Bündel bewegt sich lange.'),
    ],
    steps: [
      'Binde den großen Wirbel #2 an die Hauptschnur #1.',
      'Binde an dieselbe Wirbelöse ein 30 cm Stück dünnere Mono (0,40 mm) und daran das Blei #3. Das ist die Sollbruchstelle.',
      'Binde das Vorfach #4 an die andere Wirbelöse und fädle die U-Pose #5 auf. Ein Stopper hält sie etwa 40 cm vor dem Haken.',
      'Binde den Welshaken #6 ans Vorfachende und ziehe das Tauwurmbündel auf.',
      'Montage mit Boot oder Futterboot auslegen (wo erlaubt), Rute steil stellen und Schnur straff spannen.',
    ],
    detail: 'Mehrere Tauwürmer quer durch die Mitte gefädelt, die Enden zappeln frei.',
    knots: ['palomar', 'clinch'],
    mistakes: [
      'Blei ohne Sollbruchstelle: verhakt es sich, verlierst du den Wels.',
      'Zu schwache Rute und Rolle: ein Wels über 1,50 m zieht mit großer Kraft.',
    ],
    whenToUse: ['Große Flüsse und Stauseen', 'Sommer, warme Nächte'],
    legalNote: 'Boot und Futterboot sind nicht überall erlaubt. Gewässerordnung prüfen.',
  ),
  Rig(
    id: 'aal_grund',
    name: 'Aal-Grundmontage mit Tauwurm',
    category: RigCategory.bottom,
    difficulty: RigDifficulty.easy,
    summary: 'Laufblei und Tauwurm auf Grund, mit Glöckchen oder Bissanzeiger in der Nacht.',
    howItWorks: 'Aale finden ihre Beute mit dem Geruchssinn am Grund. Ein frischer Tauwurm duftet stark, das Laufblei '
        'lässt den Aal ohne Widerstand abziehen.',
    parts: [
      _P(_K.mainLine, 'Hauptschnur 0,30 mm'),
      _P(_K.sinkerSliding, 'Laufblei 20–40 g'),
      _P(_K.bead, 'Gummiperle', note: 'Schützt den Knoten am Wirbel vor dem Blei.'),
      _P(_K.swivel, 'Wirbel Gr. 8'),
      _P(_K.leader, 'Vorfach 0,28 mm, 40 cm'),
      _P(_K.hook, 'Aalhaken Gr. 2–6 mit Tauwurm', note: 'Langschenkliger Haken. Den Tauwurm mit der Ködernadel über den Schenkel aufziehen, die Spitze schaut heraus.'),
    ],
    steps: [
      'Laufblei #2 und Gummiperle #3 auf die Hauptschnur #1 fädeln.',
      'Wirbel #4 mit Clinchknoten anbinden, Vorfach #5 mit Haken #6 daran.',
      'Tauwurm mit einer Ködernadel aufziehen: Nadel durch den Wurm, Vorfach in die Nadel hängen und den Wurm über den Haken schieben.',
      'Auswerfen, Schnur straffen und ein Knicklicht oder Glöckchen an die Rutenspitze.',
      'Bei einem Biss den Aal kurz abziehen lassen und dann anschlagen.',
    ],
    detail: 'Tauwurm mit der Ködernadel über den Schenkel geschoben, die Hakenspitze schaut heraus.',
    knots: ['clinch'],
    mistakes: [
      'Zu lange gewartet: der Aal schluckt den Haken tief.',
      'Dünnes Vorfach: Aale wickeln sich um die Schnur und reiben sie durch.',
    ],
    whenToUse: ['Warme, schwüle Sommernächte', 'Nach Gewitter und steigendem Wasser'],
    legalNote: 'Der Aal ist stark gefährdet. Schonzeiten und Mindestmaß sind je Bundesland verschieden, manche Gewässer verbieten den Aalfang ganz.',
  ),

  // ------------------------------------------------------------------ Kunstköder
  Rig(
    id: 'jig',
    name: 'Gummifisch am Jigkopf',
    category: RigCategory.lure,
    difficulty: RigDifficulty.easy,
    summary: 'Der vielseitigste Raubfischköder: hüpft über den Grund und fängt fast alles.',
    howItWorks: 'Der Jigkopf zieht den Gummifisch in Sprüngen über den Grund. In der Absinkphase taumelt er wie ein '
        'verletzter Fisch, dann kommen die meisten Bisse. Über das Kopfgewicht steuerst du die Absinkgeschwindigkeit.',
    parts: [
      _P(_K.mainLine, 'Geflochtene Schnur 0,10–0,12 mm', note: 'Geflecht dehnt sich kaum. Du spürst jeden Grundkontakt und jeden Biss.'),
      _P(_K.leader, 'Fluorocarbon-Vorfach 0,30–0,35 mm, 80 cm',
          note: 'Fast unsichtbar und abriebfest gegen Steine und Muscheln. Verbindung zum Geflecht mit Albright-Knoten oder kleinem Wirbel.'),
      _P(_K.jighead, 'Jigkopf 10–20 g, Haken 3/0'),
      _P(_K.softbait, 'Gummifisch mit Schaufelschwanz 10 cm', note: 'Der Schaufelschwanz flankt beim Einholen hin und her und sendet Druckwellen aus.'),
    ],
    steps: [
      'Verbinde die Hauptschnur #1 mit dem Fluorocarbon-Vorfach #2 (Albright-Knoten oder ein kleiner Wirbel dazwischen).',
      'Binde den Jigkopf #3 mit einem Clinchknoten ans Vorfach.',
      'Halte den Gummifisch #4 neben den Jigkopf und merke dir die Stelle am Rücken, an der die Hakenspitze herauskommen soll: direkt über dem Hakenbogen.',
      'Stich die Hakenspitze vorne mittig in die Nase, schiebe den Gummifisch über den Hakenschenkel bis an den Kopf und stich die Spitze an der gemerkten Stelle oben aus dem Rücken.',
      'Prüfe, ob der Gummifisch gerade sitzt. Ein krummer Köder dreht sich beim Einholen.',
      'Werfen, absinken lassen bis die Schnur schlaff wird, zwei Kurbelumdrehungen, wieder absinken lassen. Jeder Ruck oder jedes „Tock“ in der Schnur: sofort anschlagen.',
    ],
    detail: 'Hakenschenkel steckt im Gummifisch, die Spitze kommt oben mittig aus dem Rücken. Der Gummifisch sitzt gerade und dicht am Bleikopf.',
    knots: ['albright', 'clinch'],
    variants: [
      'Wo Hechte vorkommen: statt Fluorocarbon ein Stahl- oder Titanvorfach mit Karabiner verwenden. Hechte beißen sonst die Schnur durch.',
      'Flaches Wasser unter 2 m: leichterer Kopf (5–7 g), damit der Köder nicht im Grund versinkt.',
    ],
    mistakes: [
      'Gummifisch schief aufgezogen: er läuft im Kreis und fängt nicht.',
      'Hakenspitze zu weit vorne herausgestochen: der Schwanz arbeitet nicht und Fehlbisse häufen sich.',
      'Zu schwerer Jigkopf: der Köder plumpst sofort zu Boden statt zu taumeln.',
    ],
    whenToUse: ['Zander an Kanten und Buhnen', 'Barsch und Hecht ganzjährig', 'Flüsse, Kanäle, Häfen'],
    tips: ['Die meisten Zanderbisse kommen in der Absinkphase, Schnur dabei im Blick behalten.'],
  ),
  Rig(
    id: 'dropshot',
    name: 'Dropshot-Montage',
    category: RigCategory.lure,
    difficulty: RigDifficulty.medium,
    summary: 'Blei unten, Köder darüber auf der Stelle. Perfekt für träge Barsche und Zander.',
    howItWorks: 'Das Blei liegt am Grund, der kleine Gummiköder hängt 20–60 cm darüber. Durch leichtes Zittern der '
        'Rutenspitze tanzt er auf der Stelle, ohne sich vom Fisch zu entfernen.',
    parts: [
      _P(_K.mainLine, 'Geflochtene Schnur 0,06–0,10 mm'),
      _P(_K.leader, 'Fluorocarbon-Vorfach 0,22–0,25 mm, 1,5 m', note: 'Am oberen Ende mit der Hauptschnur verbunden. Der Haken sitzt direkt in diesem Vorfach.'),
      _P(_K.hook, 'Dropshot-Haken Gr. 2–6', note: 'Mit Palomar-Knoten direkt in die Schnur gebunden. Er steht waagerecht ab, die Spitze zeigt nach oben.'),
      _P(_K.softbait, 'Gummiköder 5–8 cm, an der Nase', note: 'Nur die Nasenspitze kommt auf den Haken. So kann der Köder frei zittern.'),
      _P(_K.leader, 'Restschnur 20–60 cm = Abstand zum Grund', span: 2.2, note: 'Das lange Ende des Palomar-Knotens. So hoch über dem Grund schwebt dein Köder.'),
      _P(_K.sinkerDropshot, 'Dropshot-Blei 7–15 g'),
    ],
    steps: [
      'Verbinde die Hauptschnur #1 mit dem Fluorocarbon #2 (Albright-Knoten oder kleiner Wirbel).',
      'Binde den Haken #3 mit einem Palomar-Knoten etwa 50 cm vor dem Ende des Fluorocarbons. Lass das lange Ende #5 nach unten hängen, nicht abschneiden!',
      'Fädle das lange Ende von oben noch einmal durchs Hakenöhr. Jetzt steht der Haken waagerecht ab und die Spitze zeigt nach oben.',
      'Klemme das Dropshot-Blei #6 ans Schnurende. Der Abstand zum Haken ist die Höhe über dem Grund (anfangs 30 cm).',
      'Stich den Gummiköder #4 von unten etwa 3–5 mm hinter der Nasenspitze an, sodass die Hakenspitze oben herausschaut.',
      'Werfen, Blei zum Grund sinken lassen, Schnur straffen. Dann die Rutenspitze nur leicht zittern lassen: das Blei bleibt liegen, der Köder tanzt.',
    ],
    detail: 'Der Haken steht waagerecht von der Schnur ab, die Spitze zeigt nach oben. Der Gummiköder hängt nur mit der Nasenspitze am Haken und schwebt frei.',
    knots: ['palomar', 'albright'],
    mistakes: [
      'Langes Ende nicht zurück durchs Öhr gefädelt: der Haken hängt nach unten und greift schlecht.',
      'Köder komplett aufgezogen: er wird steif und zittert nicht mehr.',
      'Zu viel Bewegung: das Blei soll liegen bleiben, nur der Köder zittert.',
    ],
    whenToUse: ['Kaltes Wasser im Winter', 'Spundwände, Hafenbecken, Bootsstege', 'Wenn Barsche nicht jagen'],
  ),
  Rig(
    id: 'texas',
    name: 'Texas-Rig',
    category: RigCategory.lure,
    difficulty: RigDifficulty.medium,
    summary: 'Krautfreie Gummiköder-Montage für Hindernisse und Totholz.',
    howItWorks: 'Die Hakenspitze steckt im Gummi, das Kegelblei rutscht vor dem Köder. So gleitet er durch Kraut und '
        'Äste, ohne hängen zu bleiben. Beim Biss drückt der Fisch die Spitze frei.',
    parts: [
      _P(_K.mainLine, 'Geflochtene Schnur 0,12–0,15 mm'),
      _P(_K.leader, 'Fluorocarbon-Vorfach 0,30 mm, 80 cm'),
      _P(_K.sinkerSliding, 'Bullet-Blei 5–14 g', note: 'Kegelförmiges Laufblei. Die Spitze zeigt zur Rute, so rutscht es durch Kraut.'),
      _P(_K.bead, 'Glasperle', note: 'Schützt den Knoten und klickt am Blei. Das Geräusch lockt Barsche.'),
      _P(_K.hook, 'Offset-Haken 2/0', note: 'Haken mit Knick hinter dem Öhr. Der Knick hält den Köder, die Spitze steckt im Gummi.'),
      _P(_K.softbait, 'Gummiwurm oder Krebs 10 cm', note: 'Die Hakenspitze verschwindet im Rücken: so bleibt nichts hängen.'),
    ],
    steps: [
      'Verbinde Hauptschnur #1 und Fluorocarbon #2.',
      'Fädle das Bullet-Blei #3 mit der Spitze zur Rute auf, dahinter die Glasperle #4.',
      'Binde den Offset-Haken #5 mit Clinch- oder Palomar-Knoten an.',
      'Stich die Hakenspitze 1 cm tief vorne in die Nase des Köders #6 und seitlich wieder heraus. Schiebe den Köder bis zum Knick hoch.',
      'Drehe den Haken um, lege den Köder gerade daneben und stich die Spitze in den Rücken, sodass sie gerade unter der Oberfläche des Gummis liegt.',
      'Über den Grund zupfen und durch Kraut ziehen. Bei einem Biss kräftig anschlagen, damit die Spitze durchs Gummi dringt.',
    ],
    detail: 'Der Köder sitzt auf dem Knick des Offset-Hakens, die Spitze steckt im Rücken. So gleitet er durch Kraut ohne hängen zu bleiben.',
    knots: ['palomar', 'albright'],
    mistakes: [
      'Köder gestaucht aufgezogen: er läuft krumm und dreht sich.',
      'Zu zaghafter Anschlag: die Spitze kommt nicht durchs Gummi.',
    ],
    whenToUse: ['Seerosenfelder, Kraut, Totholz', 'Barsch und Hecht in Hindernissen'],
    variants: ['In Hechtgewässern ein Stahl- oder Titanvorfach statt Fluorocarbon verwenden.'],
  ),
  Rig(
    id: 'carolina',
    name: 'Carolina-Rig',
    category: RigCategory.lure,
    difficulty: RigDifficulty.medium,
    summary: 'Blei vor einem langen Vorfach, der Köder schwebt langsam hinterher.',
    howItWorks: 'Das Blei schleift über den Grund und wirbelt Sediment auf, der leichte Köder folgt mit Abstand '
        'langsam und natürlich. Ideal, um große flache Bereiche abzusuchen.',
    parts: [
      _P(_K.mainLine, 'Geflochtene Schnur 0,10–0,13 mm'),
      _P(_K.sinkerSliding, 'Laufblei 10–20 g'),
      _P(_K.bead, 'Glasperle', note: 'Schützt den Knoten am Wirbel und klickt am Blei.'),
      _P(_K.swivel, 'Wirbel', note: 'Stoppt das Blei. Dahinter beginnt das lange Vorfach.'),
      _P(_K.leader, 'Fluorocarbon-Vorfach 60–100 cm', span: 4.5),
      _P(_K.hook, 'Offset-Haken 1/0'),
      _P(_K.softbait, 'Schwimmender Gummiwurm', note: 'Schwimmendes Gummi hebt den Köder etwas vom Grund ab.'),
    ],
    steps: [
      'Fädle Laufblei #2 und Glasperle #3 auf die Hauptschnur #1.',
      'Binde den Wirbel #4 an.',
      'Binde an die andere Wirbelöse das Fluorocarbon-Vorfach #5 und daran den Offset-Haken #6.',
      'Ziehe den Gummiwurm #7 wie beim Texas-Rig auf: Spitze in die Nase, bis zum Knick hochschieben, Spitze in den Rücken.',
      'Werfen und das Blei sehr langsam über den Grund ziehen, immer wieder Pausen von 3–5 Sekunden.',
    ],
    detail: 'Offset-Haken wie beim Texas-Rig im Gummi versteckt. Der schwimmende Köder schwebt hinter dem Blei.',
    knots: ['clinch', 'palomar'],
    mistakes: [
      'Zu schnell gezogen: der Köder hat keine Zeit zu schweben.',
      'Sinkender Köder: er schleift hinter dem Blei im Schlamm.',
    ],
    whenToUse: ['Flache Seen, Sandbänke', 'Barsch und Zander auf großer Fläche'],
  ),
  Rig(
    id: 'spinner_blinker',
    name: 'Spinner, Blinker & Wobbler',
    category: RigCategory.lure,
    difficulty: RigDifficulty.easy,
    summary: 'Klassische Kunstköder am Karabinerwirbel, einfach werfen und einkurbeln.',
    howItWorks: 'Rotierende Spinnerblätter und taumelnde Blinker senden Druckwellen und Lichtblitze aus, auf die '
        'Raubfische reflexartig reagieren. Wobbler imitieren mit ihrer Tauchschaufel einen fliehenden Fisch.',
    parts: [
      _P(_K.mainLine, 'Monofile Schnur 0,22–0,25 mm'),
      _P(_K.swivel, 'Karabinerwirbel', note: 'Wirbel mit kleinem Sicherheitskarabiner. Köder einfach einhängen und wechseln. Der Wirbel verhindert Schnurdrall.'),
      _P(_K.spinner, 'Spinner Gr. 2–3'),
    ],
    steps: [
      'Binde den Karabinerwirbel #2 mit einem Clinchknoten an die Hauptschnur #1.',
      'Öffne den Karabiner, hänge den Spinner #3 an seiner Öse ein und schließe den Karabiner, bis er einrastet.',
      'Fächerförmig werfen: erst nach links, dann geradeaus, dann nach rechts.',
      'Gleichmäßig einkurbeln, gerade so schnell, dass sich das Blatt dreht. Ab und zu kurz stoppen.',
    ],
    knots: ['clinch'],
    variants: [
      'Wo Hechte vorkommen: zwischen Schnur und Köder ein 30–50 cm Stahl- oder Titanvorfach mit Karabiner hängen.',
      'Statt Spinner: Blinker (taumelndes Blech) für weite Würfe oder Wobbler, wenn der Köder in einer bestimmten Tiefe laufen soll.',
    ],
    mistakes: [
      'Ohne Wirbel: der Spinner verdreht die Schnur, bis sie Knoten schlägt.',
      'Karabiner nicht eingerastet: der Köder fliegt beim Wurf davon.',
      'Zu langsam: das Spinnerblatt dreht sich nicht.',
    ],
    whenToUse: ['Forellen im Bach (kleine Spinner)', 'Hecht und Rapfen', 'Wenn die Fische aktiv jagen'],
  ),

  // ------------------------------------------------------------------ Fliege
  Rig(
    id: 'trockenfliege',
    name: 'Trockenfliege',
    category: RigCategory.fly,
    difficulty: RigDifficulty.hard,
    summary: 'Schwimmende Fliege imitiert Insekten auf der Oberfläche.',
    howItWorks: 'Steigen Forellen und Äschen nach schlüpfenden Insekten, ist die passende Trockenfliege kaum zu schlagen. '
        'Die Fliege muss ohne Zug (Drag) natürlich mit der Strömung treiben.',
    parts: [
      _P(_K.mainLine, 'Schwimmende Fliegenschnur WF 4–5', note: 'Dicke, schwimmende Schnur. Sie ist das Wurfgewicht, denn die Fliege selbst wiegt fast nichts.'),
      _P(_K.leader, 'Konisches Vorfach 9 ft', note: 'Wird zur Spitze hin immer dünner. So überträgt es den Wurf und legt die Fliege sanft ab.'),
      _P(_K.leader, 'Tippet 0,12–0,16 mm', span: 2, note: 'Das letzte, dünnste Stück. Beim Fliegenwechsel kürzt du nur den Tippet, nicht das Vorfach.'),
      _P(_K.fly, 'Trockenfliege Gr. 14–16'),
    ],
    steps: [
      'Verbinde die Fliegenschnur #1 und das konische Vorfach #2 Schlaufe in Schlaufe.',
      'Binde den Tippet #3 mit einem Blutknoten ans dünne Vorfachende.',
      'Binde die Fliege #4 mit einem Clinchknoten an den Tippet.',
      'Fette die Fliege mit Schwimmpaste ein, damit sie oben bleibt.',
      'Wirf etwa 1 m oberhalb des steigenden Fisches und lass die Fliege frei mit der Strömung treiben. Schnur dabei nachführen, nicht ziehen.',
    ],
    knots: ['schlaufe', 'blut', 'clinch'],
    mistakes: [
      'Fliege zieht über das Wasser (Drag): die Forelle merkt sofort, dass etwas nicht stimmt.',
      'Zu dicker Tippet: die Fliege treibt steif und unnatürlich.',
    ],
    whenToUse: ['Bäche und Flüsse im Frühjahr und Sommer', 'Abends bei Insektenschlupf'],
  ),
  Rig(
    id: 'nymphe',
    name: 'Nymphenmontage',
    category: RigCategory.fly,
    difficulty: RigDifficulty.hard,
    summary: 'Beschwerte Nymphe treibt in Grundnähe, wo Forellen 90 % ihrer Nahrung finden.',
    howItWorks: 'Insektenlarven leben am Gewässergrund. Eine beschwerte Nymphe treibt in dieser Zone, ein Bissanzeiger '
        'an der Oberfläche zeigt die oft feinen Bisse.',
    parts: [
      _P(_K.mainLine, 'Schwimmende Fliegenschnur WF 4–5'),
      _P(_K.leader, 'Vorfach 9 ft', span: 1.2),
      _P(_K.indicator, 'Bissanzeiger aus Wolle'),
      _P(_K.leader, 'Tippet 0,14 mm', span: 4),
      _P(_K.fly, 'Goldkopfnymphe Gr. 12–14', note: 'Beschwerte Nymphe mit Messingkopf. Sie sinkt schnell zum Grund, wo die Larven leben.'),
    ],
    steps: [
      'Verbinde Fliegenschnur #1 und Vorfach #2 Schlaufe in Schlaufe.',
      'Setze den Bissanzeiger #3 auf das Vorfach. Abstand zur Nymphe etwa das 1,5-Fache der Wassertiefe.',
      'Binde den Tippet #4 mit Blutknoten an, und die Nymphe #5 mit Clinchknoten.',
      'Stromauf werfen und die Schnur so nachführen, dass der Anzeiger frei mit der Strömung treibt.',
      'Stoppt, zuckt oder taucht der Anzeiger ab: sofort anschlagen.',
    ],
    knots: ['schlaufe', 'blut', 'clinch'],
    mistakes: [
      'Bissanzeiger zu nah an der Nymphe: sie erreicht den Grund nicht.',
      'Zu spät angeschlagen: Forellen spucken eine Nymphe in Sekundenbruchteilen wieder aus.',
    ],
    whenToUse: ['Ganzjährig in Forellen- und Äschenbächen', 'Wenn nichts an der Oberfläche steigt'],
  ),

  // ------------------------------------------------------------------ Meer
  Rig(
    id: 'pilker',
    name: 'Pilker mit Beifänger',
    category: RigCategory.sea,
    difficulty: RigDifficulty.easy,
    summary: 'Schwerer Metallköder vom Kutter oder Boot, darüber ein bis zwei Twister.',
    howItWorks: 'Der Pilker wird am Grund auf- und abgezupft und lockt Dorsche durch Blitzen und Vibration. '
        'Die Beifänger darüber fangen oft sogar mehr, weil sie wie kleine Fische im Schwarm wirken.',
    parts: [
      _P(_K.mainLine, 'Geflochtene Schnur 0,15–0,20 mm'),
      _P(_K.sideHooks, 'Beifänger-System mit 2 Twistern', note: 'Fertiges Vorfach mit zwei kurzen Seitenarmen. An jedem sitzt ein kleiner Gummi-Twister.'),
      _P(_K.swivel, 'Wirbel mit Karabiner'),
      _P(_K.pilker, 'Pilker 40–100 g'),
    ],
    steps: [
      'Binde das Beifänger-System #2 mit einem Palomar-Knoten an die Hauptschnur #1.',
      'Hänge den Pilker #4 in den Karabinerwirbel #3 am unteren Ende ein.',
      'Wähle das Gewicht nach Tiefe und Drift: der Pilker muss senkrecht zum Grund kommen.',
      'Lass den Pilker bis zum Grund, kurble eine Umdrehung hoch und hebe die Rute dann in ruhigen Zügen 1–2 m an. Beim Absenken kommen die Bisse.',
    ],
    knots: ['palomar'],
    mistakes: [
      'Zu leichter Pilker: die Montage treibt schräg weg und verheddert sich mit dem Nachbarn.',
      'Pilker liegt still am Grund: er verhakt sich zwischen Steinen.',
    ],
    whenToUse: ['Dorsch und Köhler vom Kutter', 'Ostsee und Norwegen'],
  ),
  Rig(
    id: 'brandung',
    name: 'Brandungsmontage (Paternoster)',
    category: RigCategory.sea,
    difficulty: RigDifficulty.medium,
    summary: 'Zwei Seitenarme mit Wattwurm, schweres Krallenblei am Ende.',
    howItWorks: 'Das Krallenblei hält die Montage auch bei Welle am Platz. Die Seitenarme bieten Wattwurm in '
        'verschiedenen Höhen an, so findet sie der Plattfisch oder Dorsch in der Brandungsrinne.',
    parts: [
      _P(_K.mainLine, 'Mono 0,30 mm + Schlagschnur 0,60 mm', note: 'Die dickere Schlagschnur vorne fängt den Ruck beim Weitwurf mit schwerem Blei ab.'),
      _P(_K.boom, 'Paternoster mit 2 Seitenarmen'),
      _P(_K.sideHooks, 'Haken Gr. 1–2 mit Wattwurm', note: 'Langschenklige Haken an den Seitenarmen, Wattwurm mit der Ködernadel aufgezogen.'),
      _P(_K.sinkerFixed, 'Krallenblei 150 g', note: 'Blei mit Drahtkrallen. Sie graben sich in den Sand und halten die Montage bei Welle fest.'),
    ],
    steps: [
      'Knote die Schlagschnur an die Hauptschnur #1. Sie sollte doppelt so lang wie die Rute sein.',
      'Hänge das Paternoster #2 an das Schlagschnurende.',
      'Ziehe die Wattwürmer mit der Ködernadel auf die Haken #3.',
      'Hänge das Krallenblei #4 unten ein.',
      'Weit werfen, Schnur straffen und die Rute steil in einen Dreibeinständer stellen. Bisse siehst du an der zitternden Rutenspitze.',
    ],
    knots: ['clinch'],
    mistakes: [
      'Ohne Schlagschnur: beim Wurf reißt die Schnur und das Blei fliegt gefährlich weit.',
      'Zu leichtes Blei: die Welle spült die Montage ans Ufer.',
    ],
    whenToUse: ['Ostsee- und Nordseestrand', 'Herbst und Winter, abends und nachts'],
  ),
  Rig(
    id: 'heringspaternoster',
    name: 'Heringspaternoster',
    category: RigCategory.sea,
    difficulty: RigDifficulty.easy,
    summary: 'Viele kleine Glitzerhaken übereinander, Blei am Ende. Für Heringsschwärme.',
    howItWorks: 'Heringe ziehen in dichten Schwärmen. Die kleinen, glitzernden Haken imitieren Plankton und Fischbrut. '
        'Durch Auf- und Abbewegen beißen oft mehrere Heringe gleichzeitig.',
    parts: [
      _P(_K.mainLine, 'Mono 0,25–0,30 mm'),
      _P(_K.sideHooks, 'Heringsvorfach mit 5 Haken', note: 'Fertiges Vorfach mit kleinen, glitzernden Haken an kurzen Seitenarmen.'),
      _P(_K.sinkerFixed, 'Blei 30–50 g'),
    ],
    steps: [
      'Hänge das Heringsvorfach #2 an die Hauptschnur #1.',
      'Hänge unten das Blei #3 ein.',
      'Lass die Montage ins Wasser und suche die Tiefe, in der der Schwarm steht.',
      'Rute langsam heben und senken. Zittert sie, kurz warten, damit weitere Heringe beißen.',
    ],
    knots: ['clinch'],
    mistakes: [
      'Vorfach nass in die Tasche gesteckt: beim nächsten Mal ist es ein unlösbares Knäuel. Auf ein Brettchen wickeln.',
    ],
    whenToUse: ['Frühjahr an der Ostseeküste, in Häfen und an Molen'],
    legalNote: 'In einigen Häfen ist die Anzahl der Haken begrenzt. Vor Ort prüfen.',
  ),
  Rig(
    id: 'hornhecht_pose',
    name: 'Hornhecht-Posenmontage',
    category: RigCategory.sea,
    difficulty: RigDifficulty.easy,
    summary: 'Fischfetzen dicht unter der Oberfläche an einer schlanken Pose.',
    howItWorks: 'Hornhechte jagen direkt unter der Wasseroberfläche. Ein Heringsfetzen 50–100 cm tief an einer Pose '
        'bleibt genau in dieser Zone. Ein kleiner Haken greift im harten Schnabel besser.',
    parts: [
      _P(_K.mainLine, 'Mono 0,20–0,25 mm'),
      _P(_K.fixedFloat, 'Schlanke Pose 5–10 g'),
      _P(_K.shot, 'Bleischrote'),
      _P(_K.leader, 'Vorfach 0,20 mm, 50 cm', span: 2),
      _P(_K.hook, 'Haken Gr. 6–8 mit Fischfetzen', note: 'Ein dünner, 5 cm langer Streifen Heringsfilet, einmal am Ende eingestochen.'),
    ],
    steps: [
      'Pose #2 mit Silikonschläuchen fest auf die Hauptschnur #1 klemmen, etwa 1 m über dem Schnurende.',
      'Bleischrote #3 unter der Pose aufklemmen, bis nur die Antenne herausschaut.',
      'Vorfach #4 mit Haken #5 einhängen und einen dünnen Heringsfetzen aufziehen.',
      'Treiben lassen. Bei einem Biss warten, bis die Pose davonzieht, dann anschlagen.',
    ],
    detail: 'Schmaler Fischfetzen, einmal am Ende eingestochen. Er flattert im Wasser wie ein kleiner Fisch.',
    knots: ['schlaufe', 'clinch'],
    mistakes: ['Zu früh angeschlagen: der harte Schnabel lässt den Haken abrutschen.'],
    whenToUse: ['Mai und Juni an der Ostsee'],
  ),
];

Rig? findRig(String id) {
  for (final r in rigCatalog) {
    if (r.id == id) return r;
  }
  return null;
}

/// Wichtigste Montagen je Art mit Begründung. Arten ohne Eintrag werden in
/// Deutschland üblicherweise nicht gezielt befischt oder sind geschützt.
const Map<String, List<RigRecommendation>> rigsBySpecies = {
  'hecht': [
    RigRecommendation('jig', 'Großer Gummifisch an Stahl fängt ganzjährig und deckt alle Tiefen ab.', top: true),
    RigRecommendation('spinner_blinker', 'Wobbler und Blinker reizen aktive Hechte an Krautkanten zum Reflexbiss.'),
    RigRecommendation('raubfisch_pose', 'Toter Köderfisch an der Pose überzeugt kalte, träge Hechte im Herbst und Winter.'),
    RigRecommendation('texas', 'Weedless-Montage für Seerosen und Kraut, wo andere Köder hängen bleiben.'),
  ],
  'zander': [
    RigRecommendation('jig', 'Zander stehen am Grund an Kanten. Der hüpfende Gummifisch erreicht genau diese Zone.', top: true),
    RigRecommendation('koederfisch_grund', 'In der Dämmerung nimmt der Zander einen toten Köderfisch am Grund besonders gern.'),
    RigRecommendation('dropshot', 'Wenn Zander träge sind, hält Dropshot den Köder lange vor ihrem Maul.'),
    RigRecommendation('carolina', 'Der langsam schwebende Köder überzeugt vorsichtige Zander auf flachen Sandbänken.'),
  ],
  'barsch': [
    RigRecommendation('dropshot', 'Kleine Köder, die auf der Stelle zittern, sind für Barsche unwiderstehlich, vor allem im kalten Wasser.', top: true),
    RigRecommendation('jig', 'Kleine Gummifische 5–8 cm decken Kanten und Steinpackungen schnell ab.'),
    RigRecommendation('spinner_blinker', 'Spinner Gr. 1–3 fangen jagende Barschtrupps im Sommer.'),
    RigRecommendation('laufpose', 'Wurm an der Laufpose ist der einfachste Weg zu großen Barschen an Kanten.'),
    RigRecommendation('texas', 'Ideal in Hindernissen und Totholz, wo große Barsche stehen.'),
    RigRecommendation('carolina', 'Sucht flache, große Bereiche ab, wenn die Barsche verteilt am Grund stehen.'),
  ],
  'wels': [
    RigRecommendation('wels_u_pose', 'Hält Köder im Mittelwasser, wo Welse nachts jagen, und hält auch Kapitalen stand.', top: true),
    RigRecommendation('laufblei', 'Pellets oder Tauwurmbündel auf Grund fangen Welse am Futterplatz.'),
    RigRecommendation('jig', 'Große Gummifische fangen aktive Welse im Sommer.'),
  ],
  'rapfen': [
    RigRecommendation('spinner_blinker', 'Schnell geführte schlanke Wobbler und Blinker imitieren die Lauben, die Rapfen an der Oberfläche jagen.', top: true),
    RigRecommendation('jig', 'Jigspinner und leichte Jigs erreichen Rapfen, die tiefer an Buhnen stehen.'),
  ],
  'quappe': [
    RigRecommendation('laufblei', 'Quappen fressen im Winter nachts am Grund. Tauwurm am Laufblei ist der Klassiker.', top: true),
    RigRecommendation('koederfisch_grund', 'Kleine Köderfischfetzen am Grund fangen größere Quappen.'),
  ],
  'aal': [
    RigRecommendation('aal_grund', 'Tauwurm am Grund trifft den Geruchsjäger Aal genau dort, wo er nachts sucht.', top: true),
    RigRecommendation('koederfisch_grund', 'Große Aale nehmen gern einen toten Köderfisch.'),
  ],
  'kaulbarsch': [
    RigRecommendation('laufblei', 'Kleiner Wurm am Grund, dort lebt der Kaulbarsch.', top: true),
    RigRecommendation('dropshot', 'Mit kleinen Ködern fängst du Kaulbarsche nebenbei beim Barschangeln.'),
  ],
  'bachforelle': [
    RigRecommendation('spinner_blinker', 'Kleine Spinner stromauf geworfen lösen bei der revierbewussten Bachforelle Angriffe aus.', top: true),
    RigRecommendation('nymphe', 'Bachforellen fressen überwiegend Larven am Grund, die Nymphe imitiert genau das.'),
    RigRecommendation('trockenfliege', 'Beim abendlichen Insektenschlupf ist die Trockenfliege die spannendste Methode.'),
  ],
  'regenbogenforelle': [
    RigRecommendation('sbirolino', 'Am Forellensee die Nummer 1: Teig oder Bienenmade langsam im Mittelwasser.', top: true),
    RigRecommendation('laufpose', 'Teig oder Made an der Pose fängt Regenbogner, die nahe am Ufer stehen.'),
    RigRecommendation('spinner_blinker', 'Kleine Spoons und Spinner reizen frisch eingesetzte Forellen.'),
  ],
  'seeforelle': [
    RigRecommendation('spinner_blinker', 'Seeforellen jagen Fischschwärme. Schleppen oder Werfen mit Blinkern und Wobblern ist die Standardmethode.', top: true),
    RigRecommendation('jig', 'Gummifische erreichen Seeforellen, die tief stehen.'),
  ],
  'meerforelle': [
    RigRecommendation('spinner_blinker', 'Schlanke Küstenblinker weit werfen, die Meerforelle jagt Sandaale und Garnelen.', top: true),
    RigRecommendation('trockenfliege', 'Fliegenfischen an der Küste ist bei ruhigem Wasser sehr erfolgreich (meist mit Streamern).'),
  ],
  'lachs': [
    RigRecommendation('spinner_blinker', 'Blinker und Spinner reizen aufsteigende Lachse, die nicht fressen, zum Reflexbiss.', top: true),
  ],
  'bachsaibling': [
    RigRecommendation('spinner_blinker', 'Kleine Spinner fangen Saiblinge in Bächen und Seen zuverlässig.', top: true),
    RigRecommendation('nymphe', 'Nymphen in Grundnähe imitieren die Hauptnahrung.'),
    RigRecommendation('sbirolino', 'Am Forellensee wie bei der Regenbogenforelle.'),
  ],
  'seesaibling': [
    RigRecommendation('jig', 'Seesaiblinge stehen tief in kalten Seen, ein Jig erreicht sie dort.', top: true),
  ],
  'aesche': [
    RigRecommendation('nymphe', 'Äschen fressen vor allem Larven am Grund. Kleine Nymphen sind die erste Wahl.', top: true),
    RigRecommendation('trockenfliege', 'Bei Insektenschlupf steigen Äschen gern zur kleinen Trockenfliege.'),
  ],
  'huchen': [
    RigRecommendation('spinner_blinker', 'Große Wobbler und Blinker im kalten Winterhalbjahr, gezielt an Gumpen.', top: true),
    RigRecommendation('jig', 'Große Gummifische erreichen Huchen in tiefen Rinnen.'),
  ],
  'grosse_maraene': [
    RigRecommendation('nymphe', 'Renken fängt man mit Hegene (Nymphenpaternoster) in der Tiefe, an der sie Plankton fressen.', top: true),
  ],
  'karpfen': [
    RigRecommendation('haar', 'Selbsthakmontage mit Boilie ist die gezielteste Methode auf große Karpfen.', top: true),
    RigRecommendation('method', 'Method-Feeder fängt schnell und sicher am Futterplatz.'),
    RigRecommendation('laufpose', 'Mais an der Pose fängt Karpfen in Ufernähe und in Teichen.'),
  ],
  'schleie': [
    RigRecommendation('laufpose', 'Schleien gründeln an Schilfkanten. Wurm oder Mais knapp auf Grund an einer feinen Pose.', top: true),
    RigRecommendation('method', 'Am Futterplatz fängt der Method-Feeder auch Schleien gut.'),
    RigRecommendation('feeder', 'Feeder bringt Futter und Köder auf weiter entfernte Krautkanten.'),
  ],
  'blei': [
    RigRecommendation('feeder', 'Brassen ziehen in Schwärmen. Der Korb hält sie mit Futter am Platz.', top: true),
    RigRecommendation('method', 'Kurzes Vorfach im Futterballen hakt Brassen sicher.'),
    RigRecommendation('laufpose', 'Auf Distanz in tiefen Seen.'),
  ],
  'guester': [
    RigRecommendation('feeder', 'Wie bei Brassen: Futter und Köder an der gleichen Stelle.', top: true),
    RigRecommendation('stipp', 'Nah am Ufer mit Made oder Caster.'),
  ],
  'rotauge': [
    RigRecommendation('stipp', 'Rotaugen beißen vorsichtig. Die feine Stippmontage zeigt jeden Zupfer an.', top: true),
    RigRecommendation('waggler', 'Für Rotaugen weiter draußen oder bei Wind.'),
    RigRecommendation('feeder', 'Im Fluss und auf Distanz.'),
  ],
  'rotfeder': [
    RigRecommendation('waggler', 'Rotfedern stehen oberflächennah. Der Waggler präsentiert den Köder flach.', top: true),
    RigRecommendation('stipp', 'Am Kraut mit Brot oder Made.'),
  ],
  'aland': [
    RigRecommendation('feeder', 'Alande stehen in Flüssen an Strömungskanten, der Feeder hält den Köder dort.', top: true),
    RigRecommendation('spinner_blinker', 'Kleine Spinner und Wobbler fangen große Alande.'),
  ],
  'doebel': [
    RigRecommendation('spinner_blinker', 'Döbel sind Räuber und Allesfresser. Kleine Wobbler unter Bäumen sind sehr fängig.', top: true),
    RigRecommendation('laufblei', 'Brotflocke oder Käse am Grund in der Strömung.'),
    RigRecommendation('trockenfliege', 'Im Sommer nehmen Döbel gern Insekten an der Oberfläche.'),
  ],
  'hasel': [
    RigRecommendation('stipp', 'Kleine Köder fein in der Strömung treiben lassen.', top: true),
    RigRecommendation('nymphe', 'Hasel steigen auch auf kleine Nymphen und Fliegen.'),
  ],
  'nase': [
    RigRecommendation('feeder', 'Nasen weiden Algen am Grund ab, Feeder mit Brot oder Made in der Strömung.', top: true),
  ],
  'barbe': [
    RigRecommendation('feeder', 'Barben suchen in starker Strömung am Grund. Feeder mit Pellets oder Käse hält dort.', top: true),
    RigRecommendation('laufblei', 'Großes Grundblei und Frühstücksfleisch ist ein Barbenklassiker.'),
  ],
  'karausche': [
    RigRecommendation('stipp', 'Karauschen beißen zart. Feine Pose mit Made oder Mais.', top: true),
    RigRecommendation('method', 'Im Teich auch am Method-Feeder.'),
  ],
  'giebel': [
    RigRecommendation('stipp', 'Feine Posenmontage mit Made oder Teig.', top: true),
    RigRecommendation('method', 'Am Futterplatz.'),
  ],
  'graskarpfen': [
    RigRecommendation('laufpose', 'Graskarpfen fressen oft an der Oberfläche oder im Mittelwasser, z. B. Mais oder Schilfhalme.', top: true),
    RigRecommendation('haar', 'Selbsthakmontage mit Boilie oder Mais am Futterplatz.'),
  ],
  'ukelei': [
    RigRecommendation('stipp', 'Lauben stehen dicht unter der Oberfläche, eine leichte Stippe mit Made reicht.', top: true),
  ],
  'zope': [
    RigRecommendation('feeder', 'In großen Flüssen wie die Brasse.', top: true),
  ],
  'zaehrte': [
    RigRecommendation('feeder', 'Zährten fressen in Flüssen am Grund.', top: true),
  ],
  'stint': [
    RigRecommendation('heringspaternoster', 'Stinte ziehen in Schwärmen, kleine Paternoster mit Glitzerhaken fangen sie.', top: true),
  ],
  'ziege': [
    RigRecommendation('waggler', 'Ziegen stehen oberflächennah im Strom.', top: true),
  ],
  'dorsch': [
    RigRecommendation('pilker', 'Vom Kutter ist Pilker mit Beifänger die Standardmethode.', top: true),
    RigRecommendation('brandung', 'Vom Strand im Herbst und Winter mit Wattwurm.'),
    RigRecommendation('jig', 'Gummifische am Jigkopf fangen vom Boot oft größere Dorsche.'),
  ],
  'hering': [
    RigRecommendation('heringspaternoster', 'Die typische Heringsmontage. Oft fängt man mehrere auf einmal.', top: true),
  ],
  'makrele': [
    RigRecommendation('heringspaternoster', 'Makrelenvorfach (Federn) mit Pilker, wenn ein Schwarm durchzieht.', top: true),
    RigRecommendation('spinner_blinker', 'Kleine Blinker vom Boot oder der Mole.'),
  ],
  'hornhecht': [
    RigRecommendation('hornhecht_pose', 'Fischfetzen direkt unter der Oberfläche, wo Hornhechte jagen.', top: true),
    RigRecommendation('spinner_blinker', 'Schlanke Blinker schnell geführt.'),
  ],
  'scholle': [
    RigRecommendation('brandung', 'Wattwurm am Paternoster auf sandigem Grund.', top: true),
  ],
  'flunder': [
    RigRecommendation('brandung', 'Flundern fängt man vom Strand mit Wattwurm am Grund.', top: true),
  ],
  'kliesche': [
    RigRecommendation('brandung', 'Wie Scholle und Flunder mit Wattwurm.', top: true),
  ],
  'steinbutt': [
    RigRecommendation('brandung', 'Fischfetzen oder Wattwurm am Grund.', top: true),
  ],
  'wittling': [
    RigRecommendation('brandung', 'Wittlinge beißen abends am Strand auf Wattwurm und Fischfetzen.', top: true),
    RigRecommendation('pilker', 'Vom Kutter am Beifänger.'),
  ],
  'koehler': [
    RigRecommendation('pilker', 'Köhler jagen im Mittelwasser, Pilker und Beifänger fangen sie in Norwegen massenhaft.', top: true),
  ],
  'pollack': [
    RigRecommendation('jig', 'Gummifische an Felskanten sind die beste Methode auf Pollack.', top: true),
    RigRecommendation('pilker', 'Vom Boot über Wracks und Riffen.'),
  ],
  'wolfsbarsch': [
    RigRecommendation('spinner_blinker', 'Wobbler und Gummifische in der Brandung bei Dämmerung.', top: true),
  ],
  'meeraesche': [
    RigRecommendation('stipp', 'Meeräschen beißen sehr vorsichtig, nur mit feiner Pose und Brot.', top: true),
  ],
  'aalmutter': [
    RigRecommendation('laufblei', 'Kleine Haken mit Wurm am Grund zwischen Steinen.', top: true),
  ],
};

/// Empfehlungen für eine Art (leer, wenn keine).
List<RigRecommendation> rigsForSpecies(String speciesId) => rigsBySpecies[speciesId] ?? const [];

/// Arten, für die eine Montage empfohlen wird.
List<String> speciesForRig(String rigId) => [
      for (final e in rigsBySpecies.entries)
        if (e.value.any((r) => r.rigId == rigId)) e.key,
    ];
