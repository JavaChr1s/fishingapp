import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_info.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../data/species_catalog.dart';
import '../models/federal_state.dart';
import '../models/weather.dart';
import '../services/astro.dart';
import '../services/bite_forecast.dart';
import '../services/rule_checker.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/fish_icon.dart';
import 'catch_detail_screen.dart';
import 'documents_screen.dart';
import 'forecast_screen.dart';
import 'paywall_screen.dart';
import 'sessions_screen.dart';
import 'species_detail_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, required this.onOpenTab});
  final void Function(int) onOpenTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final today = DateTime(now.year, now.month, now.day);
    final forecast = ref.watch(biteForecastProvider(today));
    final weather = ref.watch(currentWeatherProvider);
    final weatherLoading = ref.watch(weatherForecastProvider).isLoading;
    final state = ref.watch(activeStateProvider);
    final isPro = ref.watch(isProProvider);
    final otherState = ref.watch(otherDetectedStateProvider);
    final settings = ref.watch(settingsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(locationProvider.notifier).refresh();
          ref.invalidate(weatherForecastProvider);
        },
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: _Hero(
                now: now,
                name: settings.anglerName,
                state: state,
                forecast: forecast,
                onForecast: () => ForecastScreen.open(context),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
              sliver: SliverList.list(
                children: [
                  if (otherState != null && !isPro)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: SectionCard(
                        color: AppColors.caution.withValues(alpha: 0.15),
                        onTap: () => PaywallScreen.open(context, highlight: ProFeature.allStates),
                        child: Row(
                          children: [
                            const Icon(Icons.travel_explore_rounded, color: AppColors.caution),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Du bist gerade in ${otherState.label}. Dort gelten andere Regeln – '
                                'mit Pro schaltet die App automatisch um.',
                                style: theme.textTheme.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SessionCard(),
                  const SizedBox(height: 12),
                  _ConditionsRow(weather: weather, loading: weatherLoading, astro: forecast.astro),
                  const SizedBox(height: 12),
                  _SunMoonCard(astro: forecast.astro),
                  if (state != null) _TodayRules(state: state, now: now, onOpenRules: () => onOpenTab(2)),
                  const _DocumentWarnings(),
                  _RecentCatches(onOpenAll: () => onOpenTab(1)),
                  if (!isPro) ...[
                    const SizedBox(height: 20),
                    _ProTeaser(onTap: () => PaywallScreen.open(context)),
                  ],
                  const SizedBox(height: 16),
                  Center(
                    child: Text('Wetterdaten: Deutscher Wetterdienst via Bright Sky',
                        style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Hero extends ConsumerWidget {
  const _Hero({required this.now, required this.name, required this.state, required this.forecast, required this.onForecast});
  final DateTime now;
  final String? name;
  final FederalState? state;
  final BiteForecast forecast;
  final VoidCallback onForecast;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final loc = ref.watch(locationProvider);
    final best = forecast.bestHours;
    final major = forecast.astro.solunar.where((p) => p.kind == SolunarKind.major).toList();
    const white = TextStyle(color: Colors.white);
    return Container(
      decoration: const BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(Fmt.dayLong(now), style: theme.textTheme.bodyMedium?.merge(const TextStyle(color: Colors.white70))),
                        Text('${Fmt.greeting(now)}${name != null && name!.isNotEmpty ? ', $name' : ''}!',
                            style: theme.textTheme.headlineMedium?.merge(white)),
                      ],
                    ),
                  ),
                  Semantics(
                    button: true,
                    label: 'Bundesland ${state?.label ?? 'unbekannt'}, Standort aktualisieren',
                    excludeSemantics: true,
                    child: Material(
                      color: Colors.white.withValues(alpha: 0.16),
                      shape: StadiumBorder(side: BorderSide(color: Colors.white.withValues(alpha: 0.28))),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => ref.read(locationProvider.notifier).refresh(),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              loc.isLoading || ref.watch(locatingProvider)
                                  ? const SizedBox(
                                      width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                  : Icon(loc.value != null ? Icons.my_location_rounded : Icons.place_rounded,
                                      size: 16, color: Colors.white),
                              const SizedBox(width: 6),
                              Text(state?.code ?? '–',
                                  style: theme.textTheme.labelLarge
                                      ?.merge(const TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              InkWell(
                onTap: onForecast,
                borderRadius: BorderRadius.circular(24),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                  ),
                  child: Row(
                    children: [
                      ScoreGauge(score: forecast.dayScore, size: 118, label: 'Beißindex', foreground: Colors.white),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(BiteForecast.rating(forecast.dayScore), style: theme.textTheme.titleLarge?.merge(white)),
                            const SizedBox(height: 4),
                            Text('Beste Zeiten heute', style: theme.textTheme.labelMedium?.merge(const TextStyle(color: Colors.white70))),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final p in major)
                                  _TimeChip('${Fmt.time(p.start)}–${Fmt.time(p.end)}', highlight: true),
                                if (major.isEmpty)
                                  for (final h in best) _TimeChip('${h.time.hour.toString().padLeft(2, '0')}:00'),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Flexible(child: Text('7-Tage-Prognose', overflow: TextOverflow.ellipsis, style: theme.textTheme.labelMedium?.merge(white))),
                                const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 18),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimeChip extends StatelessWidget {
  const _TimeChip(this.text, {this.highlight = false});
  final String text;
  final bool highlight;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: highlight ? AppColors.sun : Colors.white.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(text,
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: highlight ? AppColors.deep : Colors.white)),
      );
}

class _ConditionsRow extends StatelessWidget {
  const _ConditionsRow({required this.weather, required this.loading, required this.astro});
  final WeatherSnapshot? weather;
  final bool loading;
  final DayAstro astro;

  @override
  Widget build(BuildContext context) {
    final w = weather;
    final trend = w?.pressureTrend3h;
    IconData trendIcon = Icons.trending_flat_rounded;
    if (trend != null && trend <= -0.6) trendIcon = Icons.trending_down_rounded;
    if (trend != null && trend >= 0.6) trendIcon = Icons.trending_up_rounded;
    return Row(
      children: [
        Expanded(
          child: _Tile(
            icon: Icons.thermostat_rounded,
            color: AppColors.coral,
            value: w?.temperatureC == null ? (loading ? '…' : '–') : '${Fmt.number(w!.temperatureC!)}°',
            label: w == null ? 'Wetter' : w.conditionLabel,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _Tile(
            icon: trendIcon,
            color: AppColors.teal,
            value: w?.pressureHpa == null ? (loading ? '…' : '–') : '${w!.pressureHpa!.round()}',
            label: w?.pressureHpa == null ? 'Luftdruck' : 'hPa · ${w!.pressureTrendLabel}',
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _Tile(
            icon: Icons.air_rounded,
            color: Colors.blueGrey,
            value: w?.windKmh == null ? (loading ? '…' : '–') : '${w!.windKmh!.round()}',
            label: w?.windKmh == null ? 'Wind' : 'km/h ${w!.windDirectionLabel}',
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _Tile(
            iconWidget: MoonIcon(phase: astro.moonPhase, size: 22),
            color: AppColors.sun,
            value: '${(astro.moonIllumination * 100).round()}%',
            label: Astro.shortPhaseName(astro.moonPhase),
          ),
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({this.icon, this.iconWidget, required this.color, required this.value, required this.label});
  final IconData? icon;
  final Widget? iconWidget;
  final Color color;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SectionCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          iconWidget ?? Icon(icon, color: color, size: 22),
          const SizedBox(height: 8),
          FittedBox(child: Text(value, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class _SunMoonCard extends StatelessWidget {
  const _SunMoonCard({required this.astro});
  final DayAstro astro;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget item(IconData icon, Color c, String label, DateTime? t) => Expanded(
          child: Column(
            children: [
              Icon(icon, color: c),
              const SizedBox(height: 4),
              Text(Fmt.time(t), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
              Text(label, style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ],
          ),
        );
    return SectionCard(
      child: Column(
        children: [
          Row(
            children: [
              item(Icons.wb_sunny_rounded, AppColors.sun, 'Sonne auf', astro.sunrise),
              item(Icons.nights_stay_rounded, AppColors.coral, 'Sonne unter', astro.sunset),
              item(Icons.arrow_upward_rounded, Colors.blueGrey, 'Mond auf', astro.moonrise),
              item(Icons.arrow_downward_rounded, Colors.blueGrey, 'Mond unter', astro.moonset),
            ],
          ),
          if (astro.solunar.isNotEmpty) ...[
            const Divider(height: 24),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final p in astro.solunar)
                  Pill(
                    '${p.kind == SolunarKind.major ? 'Haupt' : 'Neben'} ${Fmt.time(p.start)}–${Fmt.time(p.end)}',
                    color: p.kind == SolunarKind.major ? AppColors.petrol : Colors.blueGrey,
                    icon: p.kind == SolunarKind.major ? Icons.bolt_rounded : Icons.schedule_rounded,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _TodayRules extends ConsumerWidget {
  const _TodayRules({required this.state, required this.now, required this.onOpenRules});
  final FederalState state;
  final DateTime now;
  final VoidCallback onOpenRules;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reg = ref.watch(regulationProvider(state));
    final favorites = ref.watch(settingsProvider).favoriteSpecies;
    final theme = Theme.of(context);
    return reg.when(
      loading: () => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
      error: (e, _) => Text('Regeln konnten nicht geladen werden: $e'),
      data: (r) {
        final statuses = const SeasonOverview().forDay(r, now);
        final closed = statuses.where((s) => s.status == SeasonStatus.closed).toList();
        final soon = statuses
            .where((s) =>
                s.status == SeasonStatus.open &&
                s.nextClosedStart != null &&
                s.nextClosedStart!.difference(now).inDays <= 21)
            .toList();
        final favStatus = [
          for (final id in favorites)
            statuses.where((s) => s.speciesId == id).firstOrNull ?? SpeciesDayStatus(id, SeasonStatus.open, const []),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionTitle('Heute in ${state.label}',
                trailing: TextButton(onPressed: onOpenRules, child: const Text('Alle Regeln'))),
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (favStatus.isNotEmpty) ...[
                    Text('Deine Zielfische', style: theme.textTheme.labelLarge),
                    const SizedBox(height: 8),
                    for (final s in favStatus) _FavoriteRow(status: s, now: now),
                    const Divider(height: 24),
                  ],
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Pill('${closed.length} in Schonzeit', color: AppColors.danger, icon: Icons.block_rounded),
                      if (soon.isNotEmpty)
                        Pill('${soon.length} bald geschont', color: AppColors.caution, icon: Icons.schedule_rounded),
                    ],
                  ),
                  if (closed.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final s in closed)
                          ActionChip(
                            avatar: FishIcon(speciesId: s.speciesId, size: 12),
                            label: Text('${findSpecies(s.speciesId)?.name ?? s.speciesId} bis ${Fmt.dateShort(s.closedUntil!)}'),
                            onPressed: () => SpeciesDetailScreen.open(context, s.speciesId),
                          ),
                      ],
                    ),
                  ],
                  if (soon.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final s in soon)
                          ActionChip(
                            avatar: const Icon(Icons.hourglass_bottom_rounded, size: 16),
                            label: Text('${findSpecies(s.speciesId)?.name ?? s.speciesId} ab ${Fmt.dateShort(s.nextClosedStart!)}'),
                            onPressed: () => SpeciesDetailScreen.open(context, s.speciesId),
                          ),
                      ],
                    ),
                  ],
                  if (!r.isVerified) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(Icons.warning_amber_rounded, size: 16, color: AppColors.caution),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text('Regeln für ${state.label} noch nicht amtlich geprüft.',
                              style: theme.textTheme.bodySmall?.copyWith(color: AppColors.caution)),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _FavoriteRow extends StatelessWidget {
  const _FavoriteRow({required this.status, required this.now});
  final SpeciesDayStatus status;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final s = findSpecies(status.speciesId);
    final theme = Theme.of(context);
    final (text, color) = switch (status.status) {
      SeasonStatus.closed => ('Schonzeit bis ${Fmt.dateShort(status.closedUntil!)}', AppColors.danger),
      SeasonStatus.protectedYearRound => ('Ganzjährig geschont', AppColors.danger),
      SeasonStatus.conditional => ('Sonderregeln beachten', AppColors.caution),
      SeasonStatus.open => (
          status.minCm != null ? 'Offen · ab ${Fmt.cm(status.minCm)}' : 'Offen',
          AppColors.ok,
        ),
    };
    return InkWell(
      onTap: () => SpeciesDetailScreen.open(context, status.speciesId),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            FishIcon(speciesId: status.speciesId, size: 22),
            const SizedBox(width: 10),
            Expanded(child: Text(s?.name ?? status.speciesId, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall)),
            const SizedBox(width: 8),
            Flexible(flex: 2, child: Pill(text, color: color)),
          ],
        ),
      ),
    );
  }
}

class _DocumentWarnings extends ConsumerWidget {
  const _DocumentWarnings();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final docs = ref.watch(documentsProvider).where((d) => d.isExpired(now) || d.expiresSoon(now)).toList();
    if (docs.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        children: [
          for (final d in docs)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SectionCard(
                color: AppColors.danger.withValues(alpha: 0.12),
                onTap: () => DocumentsScreen.open(context),
                child: Row(
                  children: [
                    const Icon(Icons.badge_rounded, color: AppColors.danger),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        d.isExpired(now)
                            ? '${d.title} ist abgelaufen!'
                            : '${d.title} läuft ${Fmt.relativeDays(d.daysLeft(now)!)} ab.',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RecentCatches extends ConsumerWidget {
  const _RecentCatches({required this.onOpenAll});
  final VoidCallback onOpenAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catches = ref.watch(catchesProvider);
    final theme = Theme.of(context);
    final year = ref.watch(clockProvider)().year;
    final thisYear = catches.where((c) => c.time.year == year).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle('Letzte Fänge',
            trailing: catches.isEmpty ? null : TextButton(onPressed: onOpenAll, child: Text('$thisYear in $year'))),
        if (catches.isEmpty)
          SectionCard(
            child: Row(
              children: [
                const FishIcon(speciesId: 'karpfen', size: 34),
                const SizedBox(width: 14),
                Expanded(
                  child: Text('Noch kein Fang eingetragen. Tippe auf + und starte dein Fangbuch!',
                      style: theme.textTheme.bodyMedium),
                ),
              ],
            ),
          )
        else
          SizedBox(
            height: 150,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: catches.length.clamp(0, 10),
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, i) {
                final c = catches[i];
                final s = findSpecies(c.speciesId);
                return SizedBox(
                  width: 150,
                  child: SectionCard(
                    padding: const EdgeInsets.all(12),
                    onTap: () => CatchDetailScreen.open(context, c.id),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FishIcon(speciesId: c.speciesId, size: 36),
                        const Spacer(),
                        Text(s?.name ?? c.speciesId, style: theme.textTheme.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                        Text(
                          [if (c.lengthCm != null) Fmt.cm(c.lengthCm), if (c.weightG != null) Fmt.weight(c.weightG)].join(' · '),
                          style: theme.textTheme.bodySmall,
                        ),
                        Text(Fmt.dateShort(c.time), style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _ProTeaser extends StatelessWidget {
  const _ProTeaser({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Ink(
        decoration: BoxDecoration(gradient: AppColors.proGradient, borderRadius: BorderRadius.circular(22)),
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            const Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 36),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${AppInfo.name} Pro', style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.white)),
                  const Text('Alle Bundesländer, Gewässerregeln, Auswertungen & Fangmeldung. ${ProProducts.trialDays} Tage gratis testen.',
                      style: TextStyle(color: Colors.white)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.white),
          ],
        ),
      ),
    );
  }
}
