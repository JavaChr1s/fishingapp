import 'package:material_ui/material_ui.dart';

import '../data/species_catalog.dart';
import '../models/species.dart';
import '../widgets/fish_icon.dart';
import 'species_detail_screen.dart';

/// Fischlexikon mit allen Arten, gruppiert und durchsuchbar.
class LexikonScreen extends StatefulWidget {
  const LexikonScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LexikonScreen()));

  @override
  State<LexikonScreen> createState() => _LexikonScreenState();
}

class _LexikonScreenState extends State<LexikonScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final list = speciesCatalog.where((s) => s.matches(_q)).toList();
    return Scaffold(
      appBar: AppBar(title: Text('Fischlexikon (${speciesCatalog.length})')),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: TextField(
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded), hintText: 'Name, Latein oder Spitzname'),
                onChanged: (v) => setState(() => _q = v),
              ),
            ),
          ),
          for (final g in SpeciesGroup.values)
            if (list.any((s) => s.group == g)) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Text(g.label, style: theme.textTheme.titleMedium),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverGrid.count(
                  // Zwei Spalten: Fischtafeln sind breit, und lange Namen wie
                  // „Weißflossengründling“ passen ohne Trennung mitten im Wort.
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.38,
                  children: [
                    for (final s in list.where((s) => s.group == g))
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => SpeciesDetailScreen.open(context, s.id),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
                            child: Column(
                              children: [
                                Expanded(
                                  child: Hero(
                                    tag: 'fish-${s.id}',
                                    child: FittedBox(child: FishIcon(speciesId: s.id, size: 70)),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(s.name, maxLines: 1, style: theme.textTheme.labelLarge),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ],
      ),
    );
  }
}
