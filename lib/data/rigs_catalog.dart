import '../models/rig.dart';

export '../models/rig.dart';

typedef _P = RigPart;
typedef _K = RigPartKind;

/// Gängige Montagen. Reihenfolge = Anzeige in der Übersicht.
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
      _P(_K.shot, 'Bleischrote als Kette'),
      _P(_K.leader, 'Vorfach 0,10–0,14 mm'),
      _P(_K.hook, 'Haken Gr. 14–18, Made/Mais/Teig'),
    ],
    steps: [
      'Pose mit zwei Silikonschläuchen fest auf die Hauptschnur klemmen.',
      'Bleischrote als Kette verteilen, bis nur noch die Antenne herausschaut.',
      'Vorfach mit Schlaufe-in-Schlaufe an die Hauptschnur hängen.',
      'Tiefe ausloten: Köder soll knapp über oder auf dem Grund liegen.',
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
      _P(_K.stopper, 'Stopperknoten = Angeltiefe'),
      _P(_K.bead, 'Perle'),
      _P(_K.slidingFloat, 'Laufpose 2–10 g'),
      _P(_K.sinkerFixed, 'Olivenblei + Schrote'),
      _P(_K.swivel, 'Wirbel'),
      _P(_K.leader, 'Vorfach 30–60 cm'),
      _P(_K.hook, 'Haken mit Wurm, Made oder Mais'),
    ],
    steps: [
      'Stopperknoten auf die Hauptschnur binden, dann Perle und Laufpose auffädeln.',
      'Bebleiung (Olive oder Schrote) so wählen, dass die Pose genau austariert ist.',
      'Wirbel anknoten und Vorfach einhängen.',
      'Tiefe mit dem Stopper einstellen, nachjustieren bis der Köder knapp über Grund treibt.',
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
      _P(_K.waggler, 'Waggler 4–12 g, an der Öse'),
      _P(_K.shot, 'Fixierschrote + Kette'),
      _P(_K.leader, 'Vorfach 0,12–0,16 mm'),
      _P(_K.hook, 'Haken Gr. 12–18, Made'),
    ],
    steps: [
      'Waggler mit einem Wagglerverbinder zwischen zwei Schroten fixieren.',
      'Den Großteil des Bleis direkt an die Pose, wenige kleine Schrote Richtung Haken.',
      'Nach dem Wurf Rutenspitze unter Wasser und Schnur kurz einkurbeln, damit sie absinkt.',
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
      _P(_K.mainLine, 'Hauptschnur 0,30–0,35 mm oder Geflecht'),
      _P(_K.stopper, 'Stopper'),
      _P(_K.bead, 'Perle'),
      _P(_K.slidingFloat, 'Hechtpose 10–20 g'),
      _P(_K.sinkerFixed, 'Olivenblei'),
      _P(_K.wireLeader, 'Stahlvorfach 40–50 cm'),
      _P(_K.hook, 'Einzel- oder Drillingshaken, toter Köderfisch'),
    ],
    steps: [
      'Stopper, Perle und Hechtpose auffädeln, darunter das Olivenblei.',
      'Ein Stahl- oder Titanvorfach mit Karabinerwirbel einhängen.',
      'Köderfisch (Rotauge, Laube) waagerecht oder kopfüber anködern.',
      'Tiefe so wählen, dass der Köder etwa 50 cm über Kraut oder Grund steht.',
    ],
    whenToUse: ['Herbst und Winter an Seen', 'Krautfelder, Schilfkanten', 'Hecht, im Trüben auch Zander'],
    tips: ['Nach dem Biss nicht zu lange warten, damit der Fisch den Köder nicht tief schluckt.'],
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
      _P(_K.sbirolino, 'Sbirolino 10–25 g'),
      _P(_K.bead, 'Gummiperle'),
      _P(_K.swivel, 'Wirbel'),
      _P(_K.leader, 'Vorfach 1,5–3 m, 0,16 mm'),
      _P(_K.hook, 'Haken Gr. 6–10, Teig/Made'),
    ],
    steps: [
      'Sbirolino auf die Hauptschnur fädeln, Gummiperle als Puffer dahinter.',
      'Wirbel anbinden, langes Vorfach einhängen.',
      'Weit werfen, Sbiro absinken lassen und langsam mit kurzen Pausen einholen.',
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
      _P(_K.mainLine, 'Hauptschnur 0,25–0,35 mm'),
      _P(_K.sinkerSliding, 'Laufblei 20–80 g'),
      _P(_K.bead, 'Gummiperle'),
      _P(_K.swivel, 'Wirbel als Stopper'),
      _P(_K.leader, 'Vorfach 30–80 cm'),
      _P(_K.hook, 'Haken passend zum Köder, z. B. Wurm'),
    ],
    steps: [
      'Laufblei (oder Anti-Tangle-Boom) auf die Hauptschnur fädeln.',
      'Gummiperle als Knotenschutz, dann Wirbel anknoten.',
      'Vorfach mit Haken einhängen, Köder anbieten.',
      'Nach dem Wurf Schnur straffen und Bissanzeiger einhängen.',
    ],
    whenToUse: ['Aal und Quappe in der Nacht', 'Brassen, Barben und Döbel im Fluss', 'Allrounder für fast jedes Gewässer'],
    tips: ['In der Strömung Krallen- oder Birnenblei verwenden, das liegen bleibt.'],
  ),
  Rig(
    id: 'koederfisch_grund',
    name: 'Köderfisch auf Grund',
    category: RigCategory.bottom,
    difficulty: RigDifficulty.medium,
    summary: 'Toter Köderfisch am Grund, optional mit Auftrieb. Für Zander, Hecht und Aal.',
    howItWorks: 'Zander und große Aale suchen am Grund nach toten oder kranken Fischen. Ein Laufblei lässt sie den '
        'Köder widerstandslos nehmen. Mit einem Auftriebskörper schwebt der Fisch knapp über Steinen und Muscheln.',
    parts: [
      _P(_K.mainLine, 'Hauptschnur 0,30 mm oder Geflecht'),
      _P(_K.sinkerSliding, 'Laufblei 30–60 g'),
      _P(_K.bead, 'Perle'),
      _P(_K.swivel, 'Wirbel'),
      _P(_K.leader, 'Fluorocarbon 0,30–0,35 mm (Zander) oder Stahl (Hecht)'),
      _P(_K.hook, 'Einzelhaken, Köderfisch 8–15 cm'),
    ],
    steps: [
      'Laufblei, Perle und Wirbel wie bei der Grundmontage.',
      'Für Zander ein dünnes Fluorocarbonvorfach, wo Hechte vorkommen Stahl oder Titan.',
      'Köderfisch am Rücken oder durch die Lippen anködern, ggf. Auftriebsperle aufziehen.',
      'Bügel offen lassen oder Freilauf nutzen, damit der Fisch abziehen kann.',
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
      _P(_K.mainLine, 'Hauptschnur 0,20–0,25 mm oder Geflecht'),
      _P(_K.feeder, 'Futterkorb 20–90 g in der Schlaufe'),
      _P(_K.swivel, 'Wirbel'),
      _P(_K.leader, 'Vorfach 50–100 cm, 0,14–0,18 mm'),
      _P(_K.hook, 'Haken Gr. 10–16, Made/Mais/Wurm'),
    ],
    steps: [
      'Am Schnurende eine Schlaufe von ca. 20 cm binden, den Korb darauf laufen lassen.',
      'Unter der Schlaufe Wirbel und Vorfach anbringen.',
      'Immer auf dieselbe Stelle werfen und die Schnur am Schnurclip markieren.',
      'Die ersten 10 Würfe nur zum Anfüttern nutzen.',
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
      _P(_K.method, 'Method-Korb 20–45 g (Inline)'),
      _P(_K.leader, 'Kurzes Vorfach 8–12 cm'),
      _P(_K.hair, 'Haar mit Pellet/Wafter'),
      _P(_K.hook, 'Haken Gr. 10–14'),
    ],
    steps: [
      'Inline-Method-Korb auf die Hauptschnur fädeln, Schnellwechselwirbel einrasten.',
      'Fertiges Haarvorfach mit Pellet oder kleinem Wafter einhängen.',
      'Köder in die Form legen, Futter darauf pressen und Korb aus der Form drücken.',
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
      _P(_K.sinkerFixed, 'Festblei 80–120 g am Safety-Clip'),
      _P(_K.swivel, 'Wirbel'),
      _P(_K.leader, 'Geflochtenes Vorfach 15–25 cm'),
      _P(_K.hook, 'Karpfenhaken Gr. 4–8'),
      _P(_K.hair, 'Haar mit Boilie'),
    ],
    steps: [
      'Safety-Clip mit Tail-Rubber aufziehen, Blei einhängen.',
      'Vorfach mit Knotless-Knot binden, sodass ein 1–2 cm langes Haar übersteht.',
      'Boilie mit Ködernadel aufs Haar ziehen und mit Stopper sichern.',
      'Rute mit elektronischem Bissanzeiger und offener Freilaufrolle ablegen.',
    ],
    whenToUse: ['Gezieltes Karpfenangeln über mehrere Stunden', 'Futterplätze mit Boilies oder Partikeln'],
    tips: ['Der Safety-Clip gibt das Blei bei Schnurbruch frei, damit kein Fisch mit Blei im Gewässer bleibt.'],
  ),
  Rig(
    id: 'wels_u_pose',
    name: 'U-Pose / Abspannmontage (Wels)',
    category: RigCategory.bottom,
    difficulty: RigDifficulty.hard,
    summary: 'Unterwasserpose hält den Köder im Mittelwasser, Abspannen über eine Sollbruchstelle.',
    howItWorks: 'Ein schweres Grundblei mit Sollbruchstelle hält die Montage am Platz. Die Unterwasserpose drückt '
        'Tauwurmbündel oder Köderfisch nach oben, genau in die Fressebene jagender Welse.',
    parts: [
      _P(_K.mainLine, 'Geflecht 0,40–0,60 mm'),
      _P(_K.subFloat, 'U-Pose 20–60 g Auftrieb'),
      _P(_K.swivel, 'Großer Wirbel'),
      _P(_K.sinkerFixed, 'Abreißblei an Sollbruchstelle'),
      _P(_K.leader, 'Vorfach 1–2 m, 0,80–1,2 mm'),
      _P(_K.hook, 'Welshaken 4/0–8/0, Tauwurmbündel'),
    ],
    steps: [
      'U-Pose auf die Hauptschnur, darunter einen großen Wirbel.',
      'Am Wirbel ein Seitenarm mit dünner Sollbruchschnur und Blei befestigen.',
      'Vorfach mit großem Einzelhaken und Tauwurmbündel einhängen.',
      'Mit Boot oder Futterboot auslegen, Rute steil stellen und Schnur straff spannen.',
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
      _P(_K.bead, 'Perle'),
      _P(_K.swivel, 'Wirbel'),
      _P(_K.leader, 'Vorfach 30–50 cm, 0,28 mm'),
      _P(_K.hook, 'Langschenkliger Haken Gr. 2–6, Tauwurm'),
    ],
    steps: [
      'Klassische Laufbleimontage aufbauen.',
      'Tauwurm mit der Ködernadel aufziehen, sodass der Hakenbogen frei bleibt.',
      'Nach dem Biss den Aal kurz abziehen lassen, dann anschlagen.',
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
      _P(_K.mainLine, 'Geflecht 0,08–0,15 mm'),
      _P(_K.leader, 'Fluorocarbon 0,30–0,40 mm (Zander/Barsch)'),
      _P(_K.wireLeader, 'oder Stahl/Titan (Hecht)'),
      _P(_K.jighead, 'Jigkopf 5–30 g'),
      _P(_K.softbait, 'Gummifisch 5–15 cm'),
    ],
    steps: [
      'Fluorocarbon- oder Stahlvorfach mit einem FG- oder Albright-Knoten anbinden.',
      'Jigkopf passend zur Tiefe wählen: so schwer, dass der Köder in 2–4 Sekunden aufschlägt.',
      'Gummifisch gerade aufziehen, Hakenspitze mittig auf dem Rücken.',
      'Werfen, absinken lassen, zwei Kurbelumdrehungen, wieder absinken lassen.',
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
      _P(_K.mainLine, 'Geflecht 0,06–0,10 mm'),
      _P(_K.leader, 'Fluorocarbon 0,20–0,28 mm'),
      _P(_K.hook, 'Dropshot-Haken (Palomar, Spitze nach oben)'),
      _P(_K.softbait, 'Kleiner Gummiköder 5–8 cm'),
      _P(_K.sinkerDropshot, 'Dropshot-Blei 5–20 g'),
    ],
    steps: [
      'Haken mit einem Palomar-Knoten ins Fluorocarbon binden, langes Ende hängen lassen.',
      'Ende durchs Hakenöhr zurückführen, damit die Spitze nach oben zeigt.',
      'Am Ende des Vorfachs das Dropshot-Blei einklemmen, Abstand 20–60 cm.',
      'Auswerfen, Schnur straff halten und den Köder mit kleinen Zupfern tanzen lassen.',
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
      _P(_K.mainLine, 'Geflecht 0,10–0,15 mm'),
      _P(_K.leader, 'Fluorocarbon 0,30 mm'),
      _P(_K.sinkerSliding, 'Bullet-Blei 5–20 g'),
      _P(_K.bead, 'Glasperle (klickt)'),
      _P(_K.hook, 'Offset-Haken 1/0–4/0'),
      _P(_K.softbait, 'Creature-/Wurmköder'),
    ],
    steps: [
      'Bullet-Blei mit der Spitze zur Rute und eine Glasperle auffädeln.',
      'Offset-Haken anbinden.',
      'Gummiköder aufziehen und die Hakenspitze wieder ins Gummi stecken.',
    ],
    whenToUse: ['Seerosenfelder, Kraut, Totholz', 'Barsch und Hecht in Hindernissen'],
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
      _P(_K.mainLine, 'Geflecht 0,10–0,13 mm'),
      _P(_K.sinkerSliding, 'Laufblei 10–30 g'),
      _P(_K.bead, 'Perle'),
      _P(_K.swivel, 'Wirbel'),
      _P(_K.leader, 'Fluorocarbon 60–150 cm'),
      _P(_K.hook, 'Offset-Haken'),
      _P(_K.softbait, 'Schwimmender Gummiköder'),
    ],
    steps: [
      'Laufblei und Perle auf die Hauptschnur, Wirbel anbinden.',
      'Langes Fluorocarbonvorfach mit Offset-Haken einhängen.',
      'Langsam über den Grund schleifen, immer wieder Pausen einlegen.',
    ],
    whenToUse: ['Flache Seen, Sandbänke', 'Barsch und Zander auf großer Fläche'],
  ),
  Rig(
    id: 'spinner_blinker',
    name: 'Spinner, Blinker & Wobbler',
    category: RigCategory.lure,
    difficulty: RigDifficulty.easy,
    summary: 'Klassische Kunstköder direkt am Wirbel, einfach werfen und einkurbeln.',
    howItWorks: 'Rotierende Spinnerblätter und taumelnde Blinker senden Druckwellen und Lichtblitze aus, auf die '
        'Raubfische reflexartig reagieren. Wobbler imitieren mit ihrer Tauchschaufel einen fliehenden Fisch.',
    parts: [
      _P(_K.mainLine, 'Mono 0,20–0,30 mm oder Geflecht'),
      _P(_K.wireLeader, 'Stahlvorfach (wo Hechte vorkommen)'),
      _P(_K.swivel, 'Wirbel mit Karabiner'),
      _P(_K.spinner, 'Spinner, Blinker oder Wobbler'),
    ],
    steps: [
      'Vorfach mit Karabinerwirbel anbinden, Köder einhängen.',
      'Fächerförmig abwerfen und gleichmäßig oder mit Spinstops einholen.',
      'Geschwindigkeit und Tiefe variieren, bis ein Muster fängt.',
    ],
    whenToUse: ['Forellen im Bach (kleine Spinner)', 'Hecht und Rapfen', 'Wenn die Fische aktiv jagen'],
    tips: ['Ein Wirbel verhindert, dass der Spinner die Schnur verdrallt.'],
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
      _P(_K.mainLine, 'Schwimmende Fliegenschnur WF 3–5'),
      _P(_K.leader, 'Konisches Vorfach 9–12 ft'),
      _P(_K.leader, 'Tippet 0,12–0,16 mm'),
      _P(_K.fly, 'Trockenfliege Gr. 12–18'),
    ],
    steps: [
      'Konisches Vorfach an die Fliegenschnur schlaufen.',
      'Tippet mit einem Blutknoten anbinden.',
      'Fliege mit Clinch-Knoten anbinden und mit Schwimmpaste einfetten.',
      'Oberhalb des steigenden Fisches präsentieren und frei treiben lassen.',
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
        'oder die Schnurspitze zeigt die oft feinen Bisse.',
    parts: [
      _P(_K.mainLine, 'Fliegenschnur oder Nymphenschnur'),
      _P(_K.leader, 'Vorfach mit Bissanzeiger'),
      _P(_K.leader, 'Tippet 0,12–0,16 mm'),
      _P(_K.fly, 'Goldkopfnymphe Gr. 12–16'),
    ],
    steps: [
      'Bissanzeiger (Wolle oder Indikator) auf das Vorfach setzen.',
      'Goldkopfnymphe anbinden, bei Bedarf eine zweite als Springer.',
      'Stromauf werfen und Schnur nachführen, bis die Nymphe Grundkontakt hat.',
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
      _P(_K.mainLine, 'Geflecht 0,15–0,20 mm'),
      _P(_K.leader, 'Mono-Vorfach 0,60 mm'),
      _P(_K.sideHooks, 'Beifänger (Twister/Jig) am Seitenarm'),
      _P(_K.swivel, 'Wirbel mit Sprengring'),
      _P(_K.pilker, 'Pilker 40–120 g'),
    ],
    steps: [
      'Fertiges Beifängersystem mit Seitenarmen an die Hauptschnur.',
      'Pilker unten einhängen, Gewicht nach Drift und Tiefe wählen.',
      'Grund suchen, dann in Sprüngen von 1–2 m pilken.',
    ],
    whenToUse: ['Dorsch und Köhler vom Kutter', 'Ostsee und Norwegen'],
  ),
  Rig(
    id: 'brandung',
    name: 'Brandungsmontage (Paternoster)',
    category: RigCategory.sea,
    difficulty: RigDifficulty.medium,
    summary: 'Zwei bis drei Seitenarme mit Wattwurm, schweres Krallenblei am Ende.',
    howItWorks: 'Das Krallenblei hält die Montage auch bei Welle am Platz. Die Seitenarme bieten Wattwurm in '
        'verschiedenen Höhen an, so findet sie der Plattfisch oder Dorsch in der Brandungsrinne.',
    parts: [
      _P(_K.mainLine, 'Mono 0,30–0,35 mm + Schlagschnur'),
      _P(_K.boom, 'Seitenarme mit Perlen'),
      _P(_K.sideHooks, 'Haken Gr. 1–4, Wattwurm'),
      _P(_K.sinkerFixed, 'Krallenblei 125–200 g'),
    ],
    steps: [
      'Schlagschnur vorschalten, damit sie beim Weitwurf das Blei hält.',
      'Paternoster mit 2–3 Seitenarmen einhängen, unten das Krallenblei.',
      'Wattwurm aufziehen, weit werfen und Rute in den Dreibeinständer stellen.',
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
      _P(_K.sideHooks, 'Heringsvorfach mit 5–8 Haken'),
      _P(_K.sinkerFixed, 'Blei 20–60 g'),
    ],
    steps: [
      'Heringsvorfach einhängen, unten ein Blei.',
      'Ins Wasser lassen und die Tiefe suchen, in der der Schwarm steht.',
      'Rute langsam heben und senken.',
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
      _P(_K.slidingFloat, 'Schlanke Pose 5–10 g'),
      _P(_K.shot, 'Bleischrote'),
      _P(_K.leader, 'Vorfach 50–100 cm'),
      _P(_K.hook, 'Haken Gr. 6–8, Fischfetzen'),
    ],
    steps: [
      'Pose so einstellen, dass der Köder 50–100 cm tief hängt.',
      'Dünnen Heringsfetzen aufziehen.',
      'Treiben lassen und bei Biss etwas warten, bevor du anschlägst.',
    ],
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
