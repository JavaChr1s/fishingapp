import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fangfuchs/data/species_catalog.dart';
import 'package:fangfuchs/data/species_images.dart';

void main() {
  test('Jede Fischtafel gehört zu einer Art und hat Datei, Lizenz und Quelle', () {
    for (final img in allSpeciesImages) {
      expect(findSpecies(img.speciesId), isNotNull, reason: img.speciesId);
      expect(File(img.assetPath).existsSync(), isTrue, reason: img.assetPath);
      expect(img.license, isNotEmpty, reason: img.speciesId);
      expect(img.sourceUrl, startsWith('https://commons.wikimedia.org/'), reason: img.speciesId);
      expect(RegExp(r'\b(nc|nd)\b', caseSensitive: false).hasMatch(img.license), isFalse,
          reason: 'Keine NC/ND-Lizenzen: ${img.speciesId}');
    }
  });

  test('Keine verwaisten Bilddateien', () {
    final dir = Directory('assets/species_images');
    if (!dir.existsSync()) return;
    for (final f in dir.listSync().whereType<File>().where((f) => f.path.endsWith('.webp'))) {
      final id = f.uri.pathSegments.last.replaceAll('.webp', '');
      expect(speciesImageFor(id), isNotNull, reason: f.path);
    }
  });
}
