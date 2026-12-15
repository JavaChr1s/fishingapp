import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/species_catalog.dart';
import '../data/species_images.dart';
import '../widgets/fish_icon.dart';

/// Bildnachweise für alle Fischtafeln (Pflicht bei CC-BY-Lizenzen,
/// bei gemeinfreien Werken guter Stil).
class ImageCreditsScreen extends StatelessWidget {
  const ImageCreditsScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ImageCreditsScreen()));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final images = allSpeciesImages
      ..sort((a, b) => (findSpecies(a.speciesId)?.name ?? a.speciesId).compareTo(findSpecies(b.speciesId)?.name ?? b.speciesId));
    final drawn = speciesCatalog.where((s) => speciesImageFor(s.id) == null).map((s) => s.name).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Bildnachweise')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(
            'Die Fischtafeln stammen überwiegend aus historischen Naturgeschichten, vor allem von '
            'Marcus Elieser Bloch (1782–1795). Sie sind gemeinfrei oder stehen unter freien Lizenzen. '
            'Wir haben sie freigestellt, zugeschnitten und verkleinert. '
            'Bilder mit CC-Lizenz stehen auch in dieser bearbeiteten Fassung unter derselben Lizenz.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          for (final img in images) _CreditTile(image: img),
          if (drawn.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('Eigene Zeichnungen', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(drawn.join(', '), style: theme.textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}

class _CreditTile extends StatelessWidget {
  const _CreditTile({required this.image});
  final SpeciesImage image;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = findSpecies(image.speciesId)?.name ?? image.speciesId;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: FishIcon(speciesId: image.speciesId, size: 30),
      title: Text(name),
      subtitle: Text(
        '${image.author}${image.year.isEmpty ? '' : ' (${image.year})'}\n'
        '${image.work}\n'
        'Lizenz: ${image.isPublicDomain ? 'gemeinfrei (${image.license})' : image.license}',
        style: theme.textTheme.bodySmall,
      ),
      isThreeLine: true,
      trailing: const Icon(Icons.open_in_new_rounded, size: 18),
      onTap: image.sourceUrl.isEmpty ? null : () => launchUrl(Uri.parse(image.sourceUrl)),
    );
  }
}
