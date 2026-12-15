import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_info.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../data/rigs_catalog.dart';
import '../data/species_catalog.dart';
import '../data/species_images.dart';
import '../models/catch_entry.dart';
import '../models/federal_state.dart';
import '../models/species.dart';
import '../models/regulation.dart';
import '../services/rule_checker.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/fish_icon.dart';
import '../widgets/photo_image.dart';
import '../widgets/season_bar.dart';
import 'catch_detail_screen.dart';
import 'catch_map_view.dart';
import 'catches_screen.dart';
import 'catch_edit_screen.dart';
import 'image_credits_screen.dart';
import 'rigs_screen.dart';

/// Steckbrief einer Fischart mit Regeln im aktiven Bundesland, Bundesländer-Vergleich und Rekorden.
class SpeciesDetailScreen extends ConsumerWidget {
  const SpeciesDetailScreen({super.key, required this.speciesId, this.state});
  final String speciesId;
  final FederalState? state;

  static Future<void> open(BuildContext context, String speciesId, {FederalState? state}) => Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => SpeciesDetailScreen(speciesId: speciesId, state: state)));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final species = findSpecies(speciesId);
    final theme = Theme.of(context);
    final now = ref.watch(clockProvider)();
    final activeState = state ?? ref.watch(activeStateProvider);
    final regAsync = activeState == null ? null : ref.watch(regulationProvider(activeState));
    final catches = ref.watch(catchesProvider).where((c) => c.speciesId == speciesId).toList();
    CatchEntry? longest;
    for (final c in catches) {
      if (c.lengthCm != null && (longest == null || c.lengthCm! > longest.lengthCm!)) longest = c;
    }

    if (species == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: Text('Unbekannte Art')));
    }
    final color = Color(species.color);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'species-add',
        onPressed: () => CatchEditScreen.open(context, presetSpecies: speciesId),
        icon: const Icon(Icons.add_rounded),
        label: Text('${species.name} eintragen'),
      ),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 230,
            pinned: true,
            foregroundColor: Colors.white,
            backgroundColor: AppColors.deep,
            flexibleSpace: FlexibleSpaceBar(
              title: Text(species.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
              background: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.deep, Color.lerp(AppColors.petrol, color, 0.35)!],
                  ),
                ),
                child: Align(
                  alignment: const Alignment(0, -0.1),
                  child: Hero(tag: 'fish-$speciesId', child: FishIcon(speciesId: speciesId, size: 170)),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
            sliver: SliverList.list(
              children: [
                Text(species.latin, style: theme.textTheme.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
                if (speciesImageFor(speciesId) case final img?)
                  InkWell(
                    onTap: () => ImageCreditsScreen.open(context),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(img.shortCredit, style: theme.textTheme.bodySmall),
                    ),
                  ),
                const SizedBox(height: 4),
                Wrap(spacing: 8, runSpacing: 6, children: [
                  Pill(species.group.label, color: theme.colorScheme.primary),
                  if (species.maxCm > 0) Pill('bis ca. ${species.maxCm} cm', color: Colors.blueGrey),
                ]),
                if (species.description.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(species.description, style: theme.textTheme.bodyLarge),
                ],
                if (species.baits.isNotEmpty) ...[
                  const SectionTitle('Bewährte Köder'),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final b in species.baits) Chip(label: Text(b), avatar: const Icon(Icons.set_meal_rounded, size: 16)),
                  ]),
                ],
                if (catches.isNotEmpty) _CatchHistory(species: species, catches: catches, longest: longest),
                if (rigsForSpecies(speciesId).isNotEmpty) ...[
                  SectionTitle('Die wichtigsten Montagen',
                      trailing: TextButton(onPressed: () => RigsScreen.open(context), child: const Text('Alle'))),
                  for (final r in rigsForSpecies(speciesId))
                    if (findRig(r.rigId) case final rig?) RigCard(rig: rig, reason: r.why, top: r.top),
                ],
                SectionTitle(activeState == null ? 'Regeln' : 'Regeln in ${activeState.label}'),
                if (regAsync == null)
                  const Text('Wähle in den Einstellungen dein Bundesland.')
                else
                  regAsync.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (e, _) => Text('Regeln konnten nicht geladen werden: $e'),
                    data: (reg) => _RulesCard(reg: reg, speciesId: speciesId, now: now),
                  ),
                const SectionTitle('Alle Bundesländer im Vergleich'),
                ProGate(
                  feature: ProFeature.allStates,
                  height: 220,
                  preview: _ComparisonPreview(speciesId: speciesId),
                  child: _Comparison(speciesId: speciesId, now: now),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Eigene Fanghistorie zu dieser Art: Kennzahlen, Fotos, Karte und Liste.
/// Wird nur angezeigt, wenn es mindestens einen Fang gibt.
class _CatchHistory extends StatefulWidget {
  const _CatchHistory({required this.species, required this.catches, required this.longest});
  final Species species;
  final List<CatchEntry> catches;
  final CatchEntry? longest;

  @override
  State<_CatchHistory> createState() => _CatchHistoryState();
}

class _CatchHistoryState extends State<_CatchHistory> {
  static const _initial = 3;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final catches = [...widget.catches]..sort((a, b) => b.time.compareTo(a.time));
    final longest = widget.longest;
    final heaviest = catches.where((c) => c.weightG != null).fold<CatchEntry?>(
        null, (best, c) => best == null || c.weightG! > best.weightG! ? c : best);
    final photos = [
      for (final c in catches)
        for (final p in c.photos) (c, p),
    ];
    final located = catches.where((c) => c.hasLocation).length;
    final shown = _all ? catches : catches.take(_initial).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle('Deine ${widget.species.name}-Fänge'),
        SectionCard(
          onTap: longest == null ? null : () => CatchDetailScreen.open(context, longest.id),
          child: Row(children: [
            _Stat(value: '${catches.length}', label: catches.length == 1 ? 'Fang' : 'Fänge'),
            _Stat(value: longest == null ? '–' : Fmt.cm(longest.lengthCm), label: 'Rekord'),
            _Stat(value: heaviest == null ? '–' : Fmt.weight(heaviest.weightG), label: 'Schwerster'),
            _Stat(value: '${catches.where((c) => c.released).length}', label: 'zurück'),
          ]),
        ),
        const SizedBox(height: 6),
        Text('Zuletzt am ${Fmt.date(catches.first.time)}', style: theme.textTheme.bodySmall, textAlign: TextAlign.center),
        if (photos.isNotEmpty) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 96,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: photos.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final (c, p) = photos[i];
                return GestureDetector(
                  onTap: () => CatchDetailScreen.open(context, c.id),
                  child: ClipRRect(borderRadius: BorderRadius.circular(14), child: SizedBox(width: 96, child: PhotoImage(p))),
                );
              },
            ),
          ),
        ],
        if (located > 0) ...[
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(
              height: 200,
              child: ProGate(
                feature: ProFeature.map,
                height: 200,
                preview: const CatchMapPreview(),
                child: CatchMap(speciesId: widget.species.id),
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        for (final c in shown) Padding(padding: const EdgeInsets.only(bottom: 8), child: CatchCard(entry: c)),
        if (catches.length > _initial)
          TextButton(
            onPressed: () => setState(() => _all = !_all),
            child: Text(_all ? 'Weniger anzeigen' : 'Alle ${catches.length} Fänge anzeigen'),
          ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(children: [
        Text(value, style: theme.textTheme.headlineSmall),
        Text(label, style: theme.textTheme.bodySmall),
      ]),
    );
  }
}

class _RulesCard extends StatelessWidget {
  const _RulesCard({required this.reg, required this.speciesId, required this.now});
  final StateRegulation reg;
  final String speciesId;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rules = reg.rulesFor(speciesId);
    // Ohne konkreten Fang: ein Mindestmaß allein ist keine Einschränkung für heute.
    final status = const RuleChecker().check(speciesId: speciesId, date: now, regulation: reg, askForLength: false);
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (rules.isEmpty)
            Text('Für diese Art ist in ${reg.state.label} keine Schonzeit und kein Mindestmaß hinterlegt. '
                'Prüfe die Gewässerordnung deines Gewässers.')
          else ...[
            Row(children: [
              Icon(statusIcon(status.status), color: statusColor(status.status)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  switch (status.status) {
                    CheckStatus.mustRelease => 'Heute geschont',
                    CheckStatus.caution => 'Heute mit Einschränkungen',
                    _ => 'Heute offen',
                  },
                  style: theme.textTheme.titleMedium?.copyWith(color: statusColor(status.status)),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            SeasonBar(rules: rules, today: now, showMonths: true),
            const SizedBox(height: 8),
            const SeasonLegend(),
            const Divider(height: 28),
            for (final r in rules) _RuleRow(rule: r),
          ],
          if (!reg.isVerified) ...[
            const SizedBox(height: 8),
            Pill('Daten noch nicht amtlich geprüft', color: AppColors.caution, icon: Icons.warning_amber_rounded),
          ],
        ],
      ),
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({required this.rule});
  final SpeciesRule rule;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(spacing: 6, runSpacing: 4, children: [
            if (rule.water != WaterType.all) Pill(rule.water.label, color: AppColors.teal),
            if (rule.isConditional) Pill(rule.condition!, color: AppColors.caution, icon: Icons.filter_alt_rounded),
            if (rule.uncertain) Pill('unsicher', color: AppColors.caution, icon: Icons.help_outline_rounded),
          ]),
          const SizedBox(height: 4),
          Text(rule.summary(), style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
          if (rule.note != null) Text(rule.note!, style: muted),
          if (rule.ref != null) Text('Quelle: ${rule.ref}', style: muted),
        ],
      ),
    );
  }
}

class _Comparison extends ConsumerWidget {
  const _Comparison({required this.speciesId, required this.now});
  final String speciesId;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(allRegulationsProvider);
    final theme = Theme.of(context);
    return all.when(
      loading: () => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
      error: (e, _) => Text('Fehler: $e'),
      data: (regs) => SectionCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Column(
          children: [
            for (final reg in regs)
              Builder(builder: (context) {
                final rules = reg.rulesFor(speciesId);
                final hard = rules.where((r) => !r.isConditional);
                final min = hard.map((r) => r.minCm).whereType<double>().fold<double?>(null, (a, b) => a == null || b > a ? b : a);
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      SizedBox(width: 34, child: Text(reg.state.code, style: theme.textTheme.titleSmall)),
                      Expanded(
                        child: rules.isEmpty
                            ? Text('keine Regel', style: theme.textTheme.bodySmall)
                            : SeasonBar(rules: rules, today: now, height: 12),
                      ),
                      SizedBox(
                        width: 62,
                        child: Text(
                          hard.any((r) => r.protectedYearRound) ? 'geschont' : (min == null ? '–' : Fmt.cm(min)),
                          textAlign: TextAlign.right,
                          style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            const SizedBox(height: 6),
            const SeasonLegend(),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}

class _ComparisonPreview extends StatelessWidget {
  const _ComparisonPreview({required this.speciesId});
  final String speciesId;

  @override
  Widget build(BuildContext context) {
    final fake = [
      SpeciesRule(speciesId: speciesId, closedSeasons: [ClosedSeason.parse('02-15/04-30')], minCm: 45),
    ];
    final now = DateTime(2026, 6, 1);
    return Column(
      children: [
        for (var i = 0; i < 6; i++)
          Padding(
            padding: const EdgeInsets.all(8),
            child: SeasonBar(rules: fake, today: now.add(Duration(days: i * 20)), height: 12),
          ),
      ],
    );
  }
}
