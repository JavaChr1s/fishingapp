import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../core/app_info.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../data/species_catalog.dart';
import '../models/catch_entry.dart';
import '../models/federal_state.dart';
import '../services/astro.dart';
import '../services/rule_checker.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/fish_icon.dart';
import '../widgets/photo_image.dart';
import 'catch_edit_screen.dart';
import 'species_detail_screen.dart';

class CatchDetailScreen extends ConsumerWidget {
  const CatchDetailScreen({super.key, required this.id});
  final String id;

  static Future<void> open(BuildContext context, String id) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => CatchDetailScreen(id: id)));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(catchesProvider).where((e) => e.id == id).firstOrNull;
    if (c == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: Text('Dieser Fang wurde gelöscht.')));
    }
    final species = findSpecies(c.speciesId);
    final spot = c.spotId == null ? null : ref.watch(spotMapProvider)[c.spotId];
    final theme = Theme.of(context);
    final state = FederalState.fromCode(c.stateCode);
    final regAsync = state == null ? null : ref.watch(regulationProvider(state));
    final moon = c.moonPhase ?? const Astro().moonPhase(c.time);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 300,
            pinned: true,
            foregroundColor: Colors.white,
            backgroundColor: AppColors.deep,
            actions: [
              IconButton(tooltip: 'Teilen', icon: const Icon(Icons.ios_share_rounded), onPressed: () => _share(c, spot?.name)),
              IconButton(
                tooltip: 'Bearbeiten',
                icon: const Icon(Icons.edit_rounded),
                onPressed: () => CatchEditScreen.open(context, existing: c),
              ),
              PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'copy') {
                    await CatchEditScreen.open(context, template: c);
                    return;
                  }
                  if (v == 'delete' && await _confirmDelete(context)) {
                    await ref.read(appDataProvider.notifier).deleteCatch(c.id);
                    if (context.mounted) Navigator.of(context).pop();
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'copy', child: Text('Als neuen Fang kopieren')),
                  PopupMenuItem(value: 'delete', child: Text('Löschen')),
                ],
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: c.photos.isNotEmpty
                  ? PageView(children: [for (final p in c.photos) PhotoImage(p)])
                  : DecoratedBox(
                      decoration: const BoxDecoration(gradient: AppColors.heroGradient),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 40),
                          child: FishIcon(speciesId: c.speciesId, size: 200),
                        ),
                      ),
                    ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 40),
            sliver: SliverList.list(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InkWell(
                            onTap: () => SpeciesDetailScreen.open(context, c.speciesId),
                            child: Text('${species?.name ?? c.speciesId}${c.count > 1 ? ' × ${c.count}' : ''}',
                                style: theme.textTheme.headlineMedium),
                          ),
                          Text(Fmt.dateTime(c.time), style: theme.textTheme.bodyMedium),
                        ],
                      ),
                    ),
                    Pill(
                      c.released ? 'zurückgesetzt' : 'entnommen',
                      color: c.released ? AppColors.ok : AppColors.petrol,
                      icon: c.released ? Icons.water_rounded : Icons.restaurant_rounded,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _BigValue(label: 'Länge', value: Fmt.cm(c.lengthCm)),
                    if (c.weightG == null && c.lengthCm != null && (species?.canEstimateWeight ?? false))
                      _BigValue(label: 'Gewicht (geschätzt)', value: '≈ ${Fmt.weight(species!.estimateWeightGrams(c.lengthCm!))}')
                    else
                      _BigValue(label: c.weightEstimated ? 'Gewicht (geschätzt)' : 'Gewicht', value: Fmt.weight(c.weightG)),
                  ],
                ),
                if (regAsync != null)
                  regAsync.maybeWhen(
                    data: (reg) {
                      final result = const RuleChecker().check(
                        speciesId: c.speciesId,
                        date: c.time,
                        lengthCm: c.lengthCm,
                        regulation: reg,
                        water: c.water,
                        waterRules: spot?.rules ?? const [],
                        waterName: spot?.name,
                      );
                      if (c.released && result.status == CheckStatus.mustRelease) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: SectionCard(
                            color: AppColors.ok.withValues(alpha: 0.12),
                            child: const Row(children: [
                              Icon(Icons.verified_rounded, color: AppColors.ok),
                              SizedBox(width: 10),
                              Expanded(child: Text('Vorbildlich: Der Fisch war geschützt und wurde zurückgesetzt.')),
                            ]),
                          ),
                        );
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: RuleCheckBanner(result: result, stateLabel: reg.state.label, compact: true),
                      );
                    },
                    orElse: () => const SizedBox.shrink(),
                  ),
                const SectionTitle('Details'),
                SectionCard(
                  child: Column(
                    children: [
                      _Row(Icons.place_rounded, 'Gewässer', spot?.name ?? (c.hasLocation ? 'Ohne Namen' : '–')),
                      if (c.hasLocation)
                        _Row(Icons.my_location_rounded, 'Position',
                            '${c.latitude!.toStringAsFixed(4)}, ${c.longitude!.toStringAsFixed(4)}'),
                      _Row(Icons.flag_rounded, 'Bundesland', state?.label ?? '–'),
                      _Row(Icons.water_rounded, 'Gewässerart', c.water.label),
                      _Row(Icons.set_meal_rounded, 'Köder', c.bait ?? '–'),
                      _Row(Icons.phishing_rounded, 'Methode', c.method ?? '–'),
                      if (c.depthM != null) _Row(Icons.straighten_rounded, 'Tiefe', '${Fmt.number(c.depthM!)} m'),
                      if (c.waterTempC != null) _Row(Icons.thermostat_rounded, 'Wassertemperatur', '${Fmt.number(c.waterTempC!)} °C'),
                    ],
                  ),
                ),
                const SectionTitle('Bedingungen'),
                SectionCard(
                  child: Column(
                    children: [
                      Row(children: [
                        MoonIcon(phase: moon, size: 32),
                        const SizedBox(width: 12),
                        Text(Astro.phaseName(moon), style: theme.textTheme.titleSmall),
                      ]),
                      const SizedBox(height: 10),
                      if (c.weather == null)
                        const _Row(Icons.cloud_off_rounded, 'Wetter', 'nicht erfasst')
                      else ...[
                        _Row(Icons.thermostat_rounded, 'Luft', c.weather!.temperatureC == null ? '–' : '${Fmt.number(c.weather!.temperatureC!)} °C · ${c.weather!.conditionLabel}'),
                        _Row(Icons.speed_rounded, 'Luftdruck',
                            c.weather!.pressureHpa == null ? '–' : '${c.weather!.pressureHpa!.round()} hPa · ${c.weather!.pressureTrendLabel}'),
                        _Row(Icons.air_rounded, 'Wind',
                            c.weather!.windKmh == null ? '–' : '${c.weather!.windKmh!.round()} km/h ${c.weather!.windDirectionLabel}'),
                        if (c.weather!.cloudCover != null) _Row(Icons.cloud_rounded, 'Bewölkung', '${c.weather!.cloudCover!.round()} %'),
                      ],
                    ],
                  ),
                ),
                if ((c.notes ?? '').isNotEmpty) ...[
                  const SectionTitle('Notizen'),
                  SectionCard(child: Text(c.notes!, style: theme.textTheme.bodyLarge)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _share(CatchEntry c, String? spotName) async {
    final name = findSpecies(c.speciesId)?.name ?? c.speciesId;
    // Bewusst ohne Koordinaten: Hotspots bleiben privat.
    final text = StringBuffer('🎣 $name')
      ..write(c.count > 1 ? ' × ${c.count}' : '')
      ..write(c.lengthCm != null ? ' – ${Fmt.cm(c.lengthCm)}' : '')
      ..write(c.weightG != null ? ', ${Fmt.weight(c.weightG)}' : '')
      ..write(c.released ? ' (released 💚)' : '')
      ..write('\n${Fmt.date(c.time)}')
      ..write(c.bait != null ? ' · Köder: ${c.bait}' : '')
      ..write('\nEingetragen mit ${AppInfo.name}');
    await SharePlus.instance.share(ShareParams(text: text.toString()));
  }

  Future<bool> _confirmDelete(BuildContext context) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Fang löschen?'),
          content: const Text('Der Eintrag wird dauerhaft entfernt.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Löschen')),
          ],
        ),
      ) ??
      false;
}

class _BigValue extends StatelessWidget {
  const _BigValue({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: theme.textTheme.displaySmall?.copyWith(color: theme.colorScheme.primary)),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.icon, this.label, this.value);
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(width: 12),
          Expanded(child: Text(value, textAlign: TextAlign.right, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }
}
