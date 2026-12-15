/// Herkunft und Lizenz einer Fischtafel unter `assets/species_images/`.
///
/// Die Einträge werden von `tool/species_images/process.py` erzeugt
/// (siehe `lib/data/species_images.g.dart`) und nicht von Hand gepflegt.
class SpeciesImage {
  const SpeciesImage({
    required this.speciesId,
    required this.author,
    required this.work,
    required this.year,
    required this.license,
    required this.sourceUrl,
    this.licenseUrl = '',
    this.aspect = 2.0,
  });

  final String speciesId;

  /// Zeichner oder Urheber, z. B. „Marcus Elieser Bloch“.
  final String author;

  /// Werk bzw. Dateititel, aus dem die Tafel stammt.
  final String work;

  /// Entstehungsjahr, soweit bekannt (leer, wenn unbekannt).
  final String year;

  /// Kurzname der Lizenz, z. B. „Public domain“ oder „CC BY-SA 4.0“.
  final String license;
  final String licenseUrl;

  /// Beschreibungsseite auf Wikimedia Commons.
  final String sourceUrl;

  /// Seitenverhältnis Breite / Höhe des freigestellten Bildes.
  final double aspect;

  String get assetPath => 'assets/species_images/$speciesId.webp';

  bool get isPublicDomain {
    final l = license.toLowerCase();
    return l.contains('public domain') || l.startsWith('pd') || l.contains('cc0');
  }

  /// Kurzer Bildnachweis für Bildunterschriften.
  String get shortCredit {
    final who = author.isEmpty ? 'Unbekannt' : author;
    final when = year.isEmpty ? '' : ', $year';
    return 'Abb.: $who$when · ${isPublicDomain ? 'gemeinfrei' : license}';
  }
}
