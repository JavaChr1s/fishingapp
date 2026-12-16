import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_info.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../data/species_catalog.dart';
import '../models/catch_entry.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/fish_icon.dart';
import '../widgets/photo_image.dart';
import 'catch_detail_screen.dart';
import 'catch_edit_screen.dart';
import 'catch_map_view.dart';
import 'paywall_screen.dart';
import 'stats_view.dart';

enum _CatchView { list, stats, map }

/// Fangbuch mit Liste, Statistik und Karte.
class CatchesScreen extends ConsumerStatefulWidget {
  const CatchesScreen({super.key});

  @override
  ConsumerState<CatchesScreen> createState() => _CatchesScreenState();
}

class _CatchesScreenState extends ConsumerState<CatchesScreen> {
  _CatchView _view = _CatchView.list;
  String _query = '';
  String? _species;
  int? _year;

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(catchesProvider);
    final spots = ref.watch(spotMapProvider);
    final years = {for (final c in all) c.time.year}.toList()..sort((a, b) => b.compareTo(a));
    final speciesInBook = {for (final c in all) c.speciesId}.toList()
      ..sort((a, b) => (findSpecies(a)?.name ?? a).compareTo(findSpecies(b)?.name ?? b));
    final q = _query.trim().toLowerCase();
    final filtered = all.where((c) {
      if (_species != null && c.speciesId != _species) return false;
      if (_year != null && c.time.year != _year) return false;
      if (q.isEmpty) return true;
      final hay = [
        findSpecies(c.speciesId)?.name ?? '',
        c.bait ?? '',
        c.method ?? '',
        c.notes ?? '',
        spots[c.spotId]?.name ?? '',
      ].join(' ').toLowerCase();
      return hay.contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Fangbuch'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<_CatchView>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: _CatchView.list, label: Text('Liste'), icon: Icon(Icons.list_rounded)),
                  ButtonSegment(value: _CatchView.stats, label: Text('Statistik'), icon: Icon(Icons.insights_rounded)),
                  ButtonSegment(value: _CatchView.map, label: Text('Karte'), icon: Icon(Icons.map_rounded)),
                ],
                selected: {_view},
                onSelectionChanged: (s) => setState(() => _view = s.first),
              ),
            ),
          ),
        ),
      ),
      body: switch (_view) {
        _CatchView.stats => StatsView(catches: all),
        _CatchView.map => const CatchMapView(),
        _CatchView.list => all.isEmpty
            ? EmptyState(
                icon: Icons.phishing_rounded,
                title: 'Dein Fangbuch ist noch leer',
                text: 'Trag deinen ersten Fang ein. Wetter, Mond und Regeln werden automatisch mitgespeichert.',
                action: FilledButton.icon(
                  onPressed: () => CatchEditScreen.open(context),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Ersten Fang eintragen'),
                ),
              )
            : CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: TextField(
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search_rounded),
                          hintText: 'Suche nach Art, Köder, Gewässer …',
                        ),
                        onChanged: (v) => setState(() => _query = v),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 52,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                        children: [
                          if (years.length > 1)
                            for (final y in years)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: FilterChip(
                                  label: Text('$y'),
                                  selected: _year == y,
                                  onSelected: (v) => setState(() => _year = v ? y : null),
                                ),
                              ),
                          for (final s in speciesInBook)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: FilterChip(
                                label: Text(findSpecies(s)?.name ?? s),
                                selected: _species == s,
                                onSelected: (v) => setState(() => _species = v ? s : null),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (!ref.watch(isProProvider) && all.length >= AppInfo.freeCatchLimit - 5)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: SectionCard(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          onTap: () => PaywallScreen.open(context, highlight: ProFeature.catches),
                          child: Row(children: [
                            const Icon(Icons.menu_book_rounded, color: AppColors.coral),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                '${all.length} von ${AppInfo.freeCatchLimit} Fängen der Gratis-Version gespeichert. '
                                'Mit Pro ist dein Fangbuch unbegrenzt.',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded),
                          ]),
                        ),
                      ),
                    ),
                  if (filtered.isEmpty)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(child: Text('Keine Fänge für diesen Filter.')),
                    ),
                  ..._grouped(filtered),
                  const SliverToBoxAdapter(child: SizedBox(height: 120)),
                ],
              ),
      },
    );
  }

  List<Widget> _grouped(List<CatchEntry> list) {
    final groups = <DateTime, List<CatchEntry>>{};
    for (final c in list) {
      groups.putIfAbsent(DateTime(c.time.year, c.time.month), () => []).add(c);
    }
    final keys = groups.keys.toList()..sort((a, b) => b.compareTo(a));
    return [
      for (final k in keys) ...[
        SliverToBoxAdapter(
          child: SectionTitle(
            Fmt.monthYear(k),
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
            trailing: Text('${groups[k]!.length} ${groups[k]!.length == 1 ? 'Fang' : 'Fänge'}',
                style: Theme.of(context).textTheme.bodySmall),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.separated(
            itemCount: groups[k]!.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) => CatchCard(entry: groups[k]![i]),
          ),
        ),
      ],
    ];
  }
}

class CatchCard extends ConsumerWidget {
  const CatchCard({super.key, required this.entry});
  final CatchEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = entry;
    final theme = Theme.of(context);
    final spot = c.spotId == null ? null : ref.watch(spotMapProvider)[c.spotId];
    final species = findSpecies(c.speciesId);
    final warn = c.ruleStatus == 'mustRelease' && !c.released;
    return SectionCard(
      padding: const EdgeInsets.all(10),
      onTap: () => CatchDetailScreen.open(context, c.id),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              width: 72,
              height: 72,
              child: c.photos.isNotEmpty
                  ? PhotoImage(c.photos.first)
                  : ColoredBox(
                      color: Color(species?.color ?? 0xFF0E6E6E).withValues(alpha: 0.16),
                      child: Center(child: FishIcon(speciesId: c.speciesId, size: 60)),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${species?.name ?? c.speciesId}${c.count > 1 ? ' × ${c.count}' : ''}', style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  [
                    if (c.lengthCm != null) Fmt.cm(c.lengthCm),
                    if (c.weightG != null) '${c.weightEstimated ? '≈ ' : ''}${Fmt.weight(c.weightG)}',
                    if (c.bait != null && c.bait!.isNotEmpty) c.bait!,
                  ].join(' · '),
                  style: theme.textTheme.bodyMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${Fmt.dateShort(c.time)}, ${Fmt.time(c.time)}${spot != null ? ' · ${spot.name}' : ''}',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Column(
            children: [
              if (c.released)
                const Tooltip(message: 'zurückgesetzt', child: Icon(Icons.water_rounded, color: AppColors.ok))
              else
                Icon(Icons.restaurant_rounded, color: theme.colorScheme.onSurfaceVariant, size: 20),
              if (warn) const Icon(Icons.warning_amber_rounded, color: AppColors.danger, size: 20),
            ],
          ),
        ],
      ),
    );
  }
}
