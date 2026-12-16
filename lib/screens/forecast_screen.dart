import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_info.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../data/bite_profiles.dart';
import '../data/species_catalog.dart';
import '../models/weather.dart';
import '../services/astro.dart';
import '../services/bite_forecast.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/fish_icon.dart';
import '../widgets/species_picker.dart';
import 'paywall_screen.dart';

/// Beißprognose: Stundenverlauf, erklärte Faktoren, 7-Tage-Ausblick und Luftdruckkurve.
class ForecastScreen extends ConsumerStatefulWidget {
  const ForecastScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ForecastScreen()));

  @override
  ConsumerState<ForecastScreen> createState() => _ForecastScreenState();
}

class _ForecastScreenState extends ConsumerState<ForecastScreen> {
  int _dayOffset = 0;
  int? _selectedHour;

  /// Gewählte Fischart (Pro) oder `null` für die allgemeine Prognose.
  String? _speciesId;
  final List<String> _extraSpecies = [];

  BiteForecast _forecastFor(DateTime day) => _speciesId == null
      ? ref.watch(biteForecastProvider(day))
      : ref.watch(speciesBiteForecastProvider((day, _speciesId!)));

  Future<void> _selectSpecies(String? id, bool isPro) async {
    if (id != null && !isPro) {
      await PaywallScreen.open(context, highlight: ProFeature.forecast);
      if (!mounted || !ref.read(isProProvider)) return;
    }
    setState(() {
      _speciesId = id;
      _selectedHour = null;
    });
  }

  Future<void> _pickOtherSpecies(bool isPro) async {
    if (!isPro) return PaywallScreen.open(context, highlight: ProFeature.forecast);
    final recent = ref.read(catchesProvider).map((c) => c.speciesId).toList();
    final id = await pickSpecies(context, recent: recent);
    if (id == null || !mounted) return;
    if (biteProfileFor(id) == null) {
      showSnack(context, 'Für ${findSpecies(id)?.name ?? 'diese Art'} gibt es keine eigene Prognose (geschützt oder kaum beangelt).');
      return;
    }
    setState(() {
      if (!_extraSpecies.contains(id)) _extraSpecies.add(id);
    });
    await _selectSpecies(id, isPro);
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final today = DateTime(now.year, now.month, now.day);
    final isPro = ref.watch(isProProvider);
    final day = today.add(Duration(days: _dayOffset));
    final forecast = _forecastFor(day);
    final favorites = [
      ...ref.watch(settingsProvider).favoriteSpecies,
      ..._extraSpecies,
    ].where((id) => biteProfileFor(id) != null).toSet().toList();
    final weather = ref.watch(weatherForecastProvider).value;
    final theme = Theme.of(context);
    final hour = _selectedHour ??
        (_dayOffset == 0 ? now.hour : forecast.hours.reduce((a, b) => a.score >= b.score ? a : b).time.hour);
    final selected = forecast.hours[hour];

    return Scaffold(
      appBar: AppBar(title: const Text('Beißprognose')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        children: [
          SizedBox(
            height: 104,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: 7,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final d = today.add(Duration(days: i));
                final f = _forecastFor(d);
                final locked = i > 0 && !isPro;
                final sel = i == _dayOffset;
                return InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () {
                    if (locked) {
                      PaywallScreen.open(context, highlight: ProFeature.forecast);
                    } else {
                      setState(() {
                        _dayOffset = i;
                        _selectedHour = null;
                      });
                    }
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 66,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      gradient: sel ? AppColors.heroGradient : null,
                      color: sel ? null : theme.cardTheme.color,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(i == 0 ? 'Heute' : Fmt.weekdayShort(d),
                            style: TextStyle(fontWeight: FontWeight.w700, color: sel ? Colors.white : null)),
                        const SizedBox(height: 4),
                        locked
                            ? Icon(Icons.lock_rounded, size: 22, color: theme.colorScheme.onSurfaceVariant)
                            : Text('${f.dayScore}',
                                style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                    color: sel ? Colors.white : _scoreColor(f.dayScore))),
                        const SizedBox(height: 2),
                        MoonIcon(phase: f.astro.moonPhase, size: 14),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                ChoiceChip(
                  label: const Text('Alle Fische'),
                  selected: _speciesId == null,
                  onSelected: (_) => _selectSpecies(null, isPro),
                ),
                for (final id in favorites)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      avatar: isPro ? FishIcon(speciesId: id, size: 18) : const Icon(Icons.lock_rounded, size: 16),
                      label: Text(isPro
                          ? '${findSpecies(id)?.name ?? id} ${ref.watch(speciesBiteForecastProvider((day, id))).dayScore}'
                          : findSpecies(id)?.name ?? id),
                      selected: _speciesId == id,
                      onSelected: (_) => _selectSpecies(id, isPro),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: ActionChip(
                    avatar: Icon(isPro ? Icons.add_rounded : Icons.lock_rounded, size: 18),
                    label: const Text('Andere Art'),
                    onPressed: () => _pickOtherSpecies(isPro),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              forecast.species == null
                                  ? Fmt.dayLong(day)
                                  : '${forecast.species!.name} · ${Fmt.dayLong(day)}',
                              style: theme.textTheme.titleMedium),
                          Text('${BiteForecast.rating(forecast.dayScore)} · Tageswert ${forecast.dayScore}',
                              style: theme.textTheme.bodyMedium?.copyWith(color: _scoreColor(forecast.dayScore))),
                        ],
                      ),
                    ),
                    ScoreGauge(score: forecast.dayScore, size: 90),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 160,
                  child: BarChart(
                    BarChartData(
                      maxY: 100,
                      minY: 0,
                      gridData: const FlGridData(show: false),
                      borderData: FlBorderData(show: false),
                      barTouchData: BarTouchData(
                        enabled: true,
                        handleBuiltInTouches: false,
                        touchCallback: (event, resp) {
                          final i = resp?.spot?.touchedBarGroupIndex;
                          if (i != null && event.isInterestedForInteractions) setState(() => _selectedHour = i);
                        },
                      ),
                      titlesData: FlTitlesData(
                        leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 22,
                            getTitlesWidget: (v, meta) => v.toInt() % 3 == 0
                                ? Text('${v.toInt()}', style: theme.textTheme.labelSmall)
                                : const SizedBox.shrink(),
                          ),
                        ),
                      ),
                      barGroups: [
                        for (final h in forecast.hours)
                          BarChartGroupData(x: h.time.hour, barRods: [
                            BarChartRodData(
                              toY: h.score.toDouble(),
                              width: 8,
                              borderRadius: BorderRadius.circular(4),
                              color: h.time.hour == hour ? AppColors.coral : _scoreColor(h.score).withValues(alpha: 0.75),
                            ),
                          ]),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text('${selected.time.hour}:00 – ${selected.time.hour + 1}:00 Uhr · Wert ${selected.score}',
                    style: theme.textTheme.titleSmall),
                const SizedBox(height: 6),
                const _FactorRow(label: 'Grundwert', points: 30),
                for (final f in selected.factors) _FactorRow(label: f.label, points: f.points),
                const SizedBox(height: 8),
                Text(
                  forecast.species == null
                      ? 'Der Beißindex ist eine Faustregel aus Solunar-Theorie, Dämmerung, Mondphase und Wetter. '
                          'Deine eigenen Fangdaten (Statistik) zeigen dir, was an deinem Gewässer wirklich zählt.'
                      : 'Für ${forecast.species!.name} zählen zusätzlich Saison, Tageszeit, Licht und Temperatur '
                          '(Lufttemperatur als Näherung fürs Wasser). Ab fünf eigenen Fängen dieser Art fließen '
                          'deine Fangzeiten mit ein. Schonzeiten und Mindestmaße prüft die App getrennt.',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SectionTitle('Sonne & Mond'),
          _AstroCard(astro: forecast.astro),
          const SectionTitle('Luftdruck (7 Tage)'),
          ProGate(
            feature: ProFeature.forecast,
            height: 200,
            child: weather == null
                ? const SectionCard(child: Text('Keine Wetterdaten – bist du offline?'))
                : _PressureChart(forecast: weather, now: now),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text('Wetterdaten: Deutscher Wetterdienst via Bright Sky',
                style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ),
        ],
      ),
    );
  }
}

Color _scoreColor(int s) {
  if (s >= 65) return AppColors.ok;
  if (s >= 45) return AppColors.caution;
  return AppColors.coral;
}

class _FactorRow extends StatelessWidget {
  const _FactorRow({required this.label, required this.points});
  final String label;
  final int points;

  @override
  Widget build(BuildContext context) {
    final color = points < 0 ? AppColors.danger : (label == 'Grundwert' ? Colors.blueGrey : AppColors.ok);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(points < 0 ? Icons.remove_circle_rounded : Icons.add_circle_rounded, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(label)),
          Text(points > 0 ? '+$points' : '$points', style: TextStyle(fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }
}

class _AstroCard extends StatelessWidget {
  const _AstroCard({required this.astro});
  final DayAstro astro;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget cell(IconData icon, String label, String value) => Expanded(
          child: Column(children: [
            Icon(icon, color: theme.colorScheme.primary),
            const SizedBox(height: 4),
            Text(value, style: theme.textTheme.titleSmall),
            Text(label, style: theme.textTheme.labelSmall),
          ]),
        );
    return SectionCard(
      child: Column(
        children: [
          Row(children: [
            cell(Icons.wb_sunny_rounded, 'Sonne auf', Fmt.time(astro.sunrise)),
            cell(Icons.wb_twilight_rounded, 'Sonne unter', Fmt.time(astro.sunset)),
            cell(Icons.nightlight_round, 'Mond auf', Fmt.time(astro.moonrise)),
            cell(Icons.bedtime_rounded, 'Mond unter', Fmt.time(astro.moonset)),
          ]),
          const Divider(height: 24),
          Row(children: [
            MoonIcon(phase: astro.moonPhase, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(astro.moonPhaseName, style: theme.textTheme.titleSmall),
                  Text('${(astro.moonIllumination * 100).round()} % beleuchtet', style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ]),
          const SizedBox(height: 12),
          for (final p in astro.solunar)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Pill(p.kind == SolunarKind.major ? 'Haupt' : 'Neben',
                    color: p.kind == SolunarKind.major ? AppColors.coral : AppColors.teal),
                const SizedBox(width: 10),
                Expanded(child: Text(p.label)),
                Text('${Fmt.time(p.start)} – ${Fmt.time(p.end)}', style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
            ),
        ],
      ),
    );
  }
}

class _PressureChart extends StatelessWidget {
  const _PressureChart({required this.forecast, required this.now});
  final WeatherForecast forecast;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pts = forecast.hours.where((h) => h.pressureHpa != null).toList();
    if (pts.length < 2) return const SectionCard(child: Text('Keine Luftdruckdaten verfügbar.'));
    final start = pts.first.time;
    double x(DateTime t) => t.difference(start).inMinutes / 60;
    final minY = pts.map((p) => p.pressureHpa!).reduce((a, b) => a < b ? a : b).floorToDouble() - 2;
    final maxY = pts.map((p) => p.pressureHpa!).reduce((a, b) => a > b ? a : b).ceilToDouble() + 2;
    return SectionCard(
      padding: const EdgeInsets.fromLTRB(8, 18, 18, 8),
      child: SizedBox(
        height: 190,
        child: LineChart(
          LineChartData(
            minY: minY,
            maxY: maxY,
            gridData: FlGridData(
              drawVerticalLine: true,
              verticalInterval: 24,
              horizontalInterval: 5,
              getDrawingHorizontalLine: (_) => FlLine(color: theme.dividerColor.withValues(alpha: 0.3), strokeWidth: 1),
              getDrawingVerticalLine: (_) => FlLine(color: theme.dividerColor.withValues(alpha: 0.3), strokeWidth: 1),
            ),
            borderData: FlBorderData(show: false),
            extraLinesData: ExtraLinesData(verticalLines: [
              VerticalLine(x: x(now), color: AppColors.coral, strokeWidth: 2, dashArray: [4, 4]),
            ]),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 40,
                  interval: 5,
                  getTitlesWidget: (v, _) => Text('${v.round()}', style: theme.textTheme.labelSmall),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: 24,
                  reservedSize: 22,
                  getTitlesWidget: (v, _) =>
                      Text(Fmt.weekdayShort(start.add(Duration(hours: v.round()))), style: theme.textTheme.labelSmall),
                ),
              ),
            ),
            lineBarsData: [
              LineChartBarData(
                spots: [for (final p in pts) FlSpot(x(p.time), p.pressureHpa!)],
                isCurved: true,
                barWidth: 3,
                color: AppColors.teal,
                dotData: const FlDotData(show: false),
                belowBarData: BarAreaData(show: true, color: AppColors.teal.withValues(alpha: 0.12)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
