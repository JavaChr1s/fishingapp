import 'package:material_ui/material_ui.dart';

import '../data/species_catalog.dart';
import '../models/species.dart';
import 'fish_icon.dart';

/// Bottom Sheet zur Auswahl einer Fischart mit Suche und Schnellauswahl.
Future<String?> pickSpecies(BuildContext context, {List<String> recent = const []}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _SpeciesPicker(recent: recent),
  );
}

class _SpeciesPicker extends StatefulWidget {
  const _SpeciesPicker({required this.recent});
  final List<String> recent;

  @override
  State<_SpeciesPicker> createState() => _SpeciesPickerState();
}

class _SpeciesPickerState extends State<_SpeciesPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quick = <String>{...widget.recent.take(6), ...popularSpeciesIds}.take(12).toList();
    final filtered = speciesCatalog.where((s) => s.matches(_query)).toList();
    final groups = <SpeciesGroup, List<Species>>{};
    for (final s in filtered) {
      groups.putIfAbsent(s.group, () => []).add(s);
    }
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              autofocus: false,
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded), hintText: 'Art suchen, z. B. Hecht, Rutte, Brassen'),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                if (_query.isEmpty) ...[
                  Text('Schnellauswahl', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 1.15,
                    children: [
                      for (final id in quick)
                        Card(
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => Navigator.pop(context, id),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                FishIcon(speciesId: id, size: 30),
                                const SizedBox(height: 6),
                                Text(findSpecies(id)?.name ?? id,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelLarge),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                for (final entry in groups.entries) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 12, bottom: 4),
                    child: Text(entry.key.label, style: theme.textTheme.titleSmall),
                  ),
                  for (final s in entry.value)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: FishIcon(speciesId: s.id, size: 26),
                      title: Text(s.name),
                      subtitle: Text(
                        [s.latin, if (s.aliases.isNotEmpty) s.aliases.join(', ')].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => Navigator.pop(context, s.id),
                    ),
                ],
                if (filtered.isEmpty)
                  const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('Keine Art gefunden'))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
