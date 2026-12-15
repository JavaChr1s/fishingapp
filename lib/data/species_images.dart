import '../models/species_image.dart';
import 'species_images.g.dart';

export '../models/species_image.dart';

/// Fischtafel einer Art oder `null`, wenn es (noch) keine freie Abbildung gibt.
/// Dann zeigt die App die gezeichnete Silhouette.
SpeciesImage? speciesImageFor(String speciesId) => speciesImages[speciesId];

/// Alle Tafeln, sortiert nach Art-ID, z. B. für die Bildnachweise.
List<SpeciesImage> get allSpeciesImages =>
    speciesImages.values.toList()..sort((a, b) => a.speciesId.compareTo(b.speciesId));
