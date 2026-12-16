import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_info.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../data/species_catalog.dart';
import '../models/catch_entry.dart';
import '../services/statistics.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/fish_icon.dart';
import '../services/session_stats.dart';
import 'catch_detail_screen.dart';
import 'sessions_screen.dart';
import 'success_profile_screen.dart';

/// Auswertung des Fangbuchs. Überblick und Rekorde sind gratis, Muster (Uhrzeit, Mond, Luftdruck, Köder) Pro.
class StatsView extends ConsumerStatefulWidget {
  const StatsView({super.key, required this.catches});
  final List<CatchEntry> catches;

  @override
  ConsumerState<StatsView> createState() => _StatsViewState();
}

class _StatsViewState extends ConsumerState<StatsView> {
  int? _year;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (widget.catches.isEmpty) {
      return const EmptyState(
        icon: Icons.insights_rounded,
        title: 'Noch keine Statistik',
        text: 'Ab dem ersten Fang siehst du hier deine Rekorde, Top-Köder und besten Beißzeiten.',
      );
    }
    final years = {for (final c in widget.catches) c.time.year}.toList()..sort((a, b) => b.compareTo(a));
    final stats = CatchStatistics(widget.catches, year: _year);
    final spots = ref.watch(spotMapProvider);
    final bestHour = stats.bestHour();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
      children: [
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(label: const Text('Gesamt'), selected: _year == null, onSelected: (_) => setState(() => _year = null)),
              ),
              for (final y in years)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(label: Text('$y'), selected: _year == y, onSelected: (_) => setState(() => _year = y)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.9,
          children: [
            _Tile(value: '${stats.total}', label: 'Fische', icon: Icons.phishing_rounded, color: AppColors.petrol),
            _Tile(value: '${stats.speciesCount}', label: 'Arten', icon: Icons.category_rounded, color: AppColors.teal),
            _Tile(
                value: '${(stats.releaseRate * 100).round()} %',
                label: 'zurückgesetzt',
                icon: Icons.water_rounded,
                color: AppColors.ok),
            _Tile(value: '${stats.fishingDays}', label: 'Fangtage', icon: Icons.event_available_rounded, color: AppColors.coral),
          ],
        ),
        const SectionTitle('Fänge pro Monat'),
        SectionCard(child: SizedBox(height: 150, child: _Bars(values: stats.byMonth(), labels: [for (final m in Fmt.months) m.substring(0, 1)]))),
        const SectionTitle('Persönliche Rekorde'),
        for (final pb in stats.personalBests().take(8))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SectionCard(
              padding: const EdgeInsets.all(10),
              onTap: pb.longest == null ? null : () => CatchDetailScreen.open(context, pb.longest!.id),
              child: Row(children: [
                FishBadge(speciesId: pb.speciesId, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(findSpecies(pb.speciesId)?.name ?? pb.speciesId, style: theme.textTheme.titleSmall),
                    Text('${pb.count} ${pb.count == 1 ? 'Fang' : 'Fänge'}', style: theme.textTheme.bodySmall),
                  ]),
                ),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(Fmt.cm(pb.longest?.lengthCm), style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.primary)),
                  if (pb.heaviest?.weightG != null) Text(Fmt.weight(pb.heaviest!.weightG), style: theme.textTheme.bodySmall),
                ]),
              ]),
            ),
          ),
        const SectionTitle('Angeltage'),
        _SessionsSection(year: _year),
        const SectionTitle('Deine Fangmuster'),
        ProGate(
          feature: ProFeature.insights,
          height: 260,
          preview: _Bars(values: const [0, 0, 0, 0, 1, 3, 6, 4, 2, 1, 1, 0, 0, 1, 1, 2, 3, 5, 7, 4, 2, 1, 0, 0]),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Tageszeit', style: theme.textTheme.titleSmall),
                  if (bestHour != null)
                    Text('Deine beste Stunde: $bestHour–${bestHour + 1} Uhr', style: theme.textTheme.bodySmall),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 140,
                    child: _Bars(values: stats.byHour(), labels: [for (var h = 0; h < 24; h++) h % 6 == 0 ? '$h' : '']),
                  ),
                ]),
              ),
              const SizedBox(height: 10),
              SectionCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Mondphase', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 10),
                  _MoonRow(values: stats.byMoonPhase()),
                ]),
              ),
              const SizedBox(height: 10),
              _RankCard(title: 'Luftdrucktrend beim Fang', entries: stats.byPressureTrend()),
              const SizedBox(height: 10),
              _RankCard(title: 'Top-Köder', entries: stats.byBait()),
              const SizedBox(height: 10),
              _RankCard(title: 'Methoden', entries: stats.byMethod()),
              const SizedBox(height: 10),
              _RankCard(
                title: 'Beste Gewässer',
                entries: stats.bySpot({for (final s in spots.values) s.id: s.name}),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.value, required this.label, required this.icon, required this.color});
  final String value;
  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Row(children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(child: Text(value, style: theme.textTheme.headlineSmall?.copyWith(color: color))),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ]),
    );
  }
}

class _Bars extends StatelessWidget {
  const _Bars({required this.values, this.labels});
  final List<int> values;
  final List<String>? labels;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxV = values.fold<int>(0, (a, b) => a > b ? a : b);
    return BarChart(
      BarChartData(
        maxY: (maxV == 0 ? 1 : maxV) * 1.15,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, _, rod, _) =>
                BarTooltipItem('${rod.toY.round()}', const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ),
        titlesData: FlTitlesData(
          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: labels != null,
              reservedSize: 20,
              getTitlesWidget: (v, _) {
                final i = v.toInt();
                if (labels == null || i < 0 || i >= labels!.length) return const SizedBox.shrink();
                return Text(labels![i], style: theme.textTheme.labelSmall);
              },
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < values.length; i++)
            BarChartGroupData(x: i, barRods: [
              BarChartRodData(
                toY: values[i].toDouble(),
                width: values.length > 12 ? 7 : 14,
                borderRadius: BorderRadius.circular(5),
                gradient: const LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [AppColors.petrol, AppColors.lagoon],
                ),
              ),
            ]),
        ],
      ),
    );
  }
}

class _MoonRow extends StatelessWidget {
  const _MoonRow({required this.values});
  final List<int> values;

  @override
  Widget build(BuildContext context) {
    final maxV = values.fold<int>(0, (a, b) => a > b ? a : b);
    return Row(
      children: [
        for (var i = 0; i < 8; i++)
          Expanded(
            child: Column(children: [
              SizedBox(
                height: 70,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    width: 14,
                    height: maxV == 0 ? 2 : 2 + 68 * values[i] / maxV,
                    decoration: BoxDecoration(color: AppColors.sun, borderRadius: BorderRadius.circular(6)),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              MoonIcon(phase: i / 8, size: 18),
              Text('${values[i]}', style: Theme.of(context).textTheme.labelSmall),
            ]),
          ),
      ],
    );
  }
}

class _RankCard extends StatelessWidget {
  const _RankCard({required this.title, required this.entries});
  final String title;
  final List<CountEntry<String>> entries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final top = entries.take(5).toList();
    final maxV = top.isEmpty ? 1 : top.first.count;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          if (top.isEmpty)
            Text('Noch keine Daten – trag Köder, Methode und Gewässer ein.', style: theme.textTheme.bodySmall)
          else
            for (final e in top)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  SizedBox(width: 120, child: Text(e.key, overflow: TextOverflow.ellipsis)),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: e.count / maxV,
                        minHeight: 10,
                        backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.1),
                        color: AppColors.teal,
                      ),
                    ),
                  ),
                  SizedBox(width: 32, child: Text('${e.count}', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700))),
                ]),
              ),
        ],
      ),
    );
  }
}

class _SessionsSection extends ConsumerWidget {
  const _SessionsSection({required this.year});
  final int? year;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = [
      for (final s in ref.watch(sessionsProvider))
        if (year == null || s.start.year == year) s,
    ];
    final profile = SuccessProfile(sessions: sessions, catches: ref.watch(catchesProvider), now: ref.watch(clockProvider)());
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (sessions.isEmpty)
        SectionCard(
          child: Text(
            'Starte auf dem Startbildschirm einen Angeltag, wenn du ans Wasser gehst. '
            'Dann siehst du hier Stunden am Wasser, Fische pro Stunde und Schneidertage.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        )
      else
        SessionTotals(profile: profile),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => SessionsScreen.open(context),
            icon: const Icon(Icons.history_rounded),
            label: const Text('Angeltage'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FilledButton.tonalIcon(
            onPressed: () => SuccessProfileScreen.open(context),
            icon: const Icon(Icons.auto_graph_rounded),
            label: const Text('Erfolgsprofil'),
          ),
        ),
      ]),
    ]);
  }
}
