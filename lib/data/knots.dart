import '../models/rig.dart';

/// Die Knoten, die in den Montagen vorkommen, mit Anleitung für Einsteiger.
/// Grundregel für alle: vor dem Festziehen mit Spucke oder Wasser anfeuchten,
/// langsam zuziehen und das Ende 2–3 mm lang abschneiden.
const List<Knot> knotCatalog = [
  Knot(
    id: 'clinch',
    name: 'Verbesserter Clinchknoten',
    use: 'Haken, Wirbel oder Köder an monofile Schnur und Fluorocarbon binden.',
    steps: [
      'Schnurende etwa 15 cm durch das Öhr fädeln.',
      'Das Ende 5- bis 7-mal um die Schnur wickeln.',
      'Ende durch die kleine Schlaufe direkt am Öhr stecken.',
      'Dann durch die große Schlaufe zurückführen, die gerade entstanden ist.',
      'Anfeuchten, an der Hauptschnur langsam festziehen, Ende kürzen.',
    ],
  ),
  Knot(
    id: 'palomar',
    name: 'Palomar-Knoten',
    use: 'Sehr fester Knoten für Geflecht und für den Dropshot-Haken.',
    steps: [
      'Etwa 20 cm Schnur doppelt legen und die Schlaufe durchs Öhr schieben.',
      'Mit der doppelten Schnur einen lockeren einfachen Knoten machen.',
      'Haken (oder Köder) komplett durch die Schlaufe stecken.',
      'Anfeuchten und an beiden Schnüren festziehen.',
    ],
  ),
  Knot(
    id: 'schlaufe',
    name: 'Chirurgenschlaufe und Schlaufe-in-Schlaufe',
    use: 'Eine Schlaufe ans Schnurende binden und zwei Schlaufen ohne Werkzeug verbinden.',
    steps: [
      'Schnurende doppelt legen und mit der doppelten Schnur einen einfachen Knoten machen.',
      'Die Schlaufe ein zweites Mal durch denselben Knoten führen, festziehen: fertig ist die Chirurgenschlaufe.',
      'Zum Verbinden: Schlaufe der Hauptschnur durch die Schlaufe des Vorfachs stecken.',
      'Das ganze Vorfach mit Haken durch die Schlaufe der Hauptschnur ziehen und festziehen.',
    ],
  ),
  Knot(
    id: 'stopper',
    name: 'Stopperknoten',
    use: 'Verschiebbarer Stopper für die Laufpose. Alternative: fertige Gummistopper.',
    steps: [
      'Ein 15 cm langes Stück Stopperschnur parallel an die Hauptschnur legen.',
      'Mit einem Ende eine Schlaufe entlang der Hauptschnur bilden.',
      'Das Ende 4- bis 5-mal um beide Schnüre wickeln, durch die Schlaufe.',
      'Festziehen, die Enden auf 1 cm kürzen. Sie gleiten besser durch die Rutenringe als ganz kurze.',
    ],
  ),
  Knot(
    id: 'knotless',
    name: 'Knotless-Knot (Haar)',
    use: 'Haken ans Karpfenvorfach binden und dabei ein Haar für den Köder stehen lassen.',
    steps: [
      'Ins Vorfachende eine kleine Schlaufe knoten, Köder mit der Ködernadel aufziehen, Boiliestopper einhängen.',
      'Vorfach von der Spitzenseite durchs Hakenöhr fädeln.',
      'Länge einstellen: der Köder hängt knapp unter dem Hakenbogen.',
      'Vorfach 7- bis 8-mal eng um den Schenkel in Richtung Bogen wickeln, dabei das Haar mit einklemmen.',
      'Vorfach wieder von der Spitzenseite durchs Öhr zurückfädeln und festziehen.',
    ],
  ),
  Knot(
    id: 'albright',
    name: 'Albright-Knoten',
    use: 'Geflochtene Hauptschnur direkt mit dem Fluorocarbon-Vorfach verbinden. '
        'Einfacher für den Anfang: beide Schnüre an einen kleinen Wirbel knoten.',
    steps: [
      'Ende des Fluorocarbons zu einer etwa 5 cm langen Schlaufe biegen.',
      'Geflecht 15 cm durch die Schlaufe schieben.',
      'Geflecht 10- bis 12-mal eng um beide Stränge der Schlaufe wickeln, Richtung Schlaufenende.',
      'Geflecht auf demselben Weg zurück durch die Schlaufe führen.',
      'Anfeuchten, langsam an allen vier Enden festziehen, Enden kürzen.',
    ],
  ),
  Knot(
    id: 'blut',
    name: 'Blutknoten',
    use: 'Zwei ähnlich dicke Monofilschnüre verbinden, z. B. Vorfach und Tippet.',
    steps: [
      'Beide Enden 10 cm überlappend nebeneinander legen.',
      'Ein Ende 5-mal um die andere Schnur wickeln und zwischen beiden Schnüren in der Mitte durchstecken.',
      'Das andere Ende 5-mal in die Gegenrichtung wickeln und von der anderen Seite durch dieselbe Lücke stecken.',
      'Anfeuchten, an den langen Enden festziehen.',
    ],
  ),
];

Knot? findKnot(String id) {
  for (final k in knotCatalog) {
    if (k.id == id) return k;
  }
  return null;
}
