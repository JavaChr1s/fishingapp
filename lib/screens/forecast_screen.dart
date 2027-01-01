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

  /// Bester der kommenden Tage, wenn er spürbar über [score] liegt, sonst `null`.
  (String, int)? _clearlyBetterDay(DateTime today, int score) {
    var bestOffset = _dayOffset, bestScore = score;
    for (var i = 1; i < 7; i++) {
      final s = _forecastFor(today.add(Duration(days: i))).dayScore;
      if (s > bestScore) (bestOffset, bestScore) = (i, s);
    }
    if (bestScore - score < 8) return null;
    final name = Fmt.dayLong(today.add(Duration(days: bestOffset))).split(',').first;
    return (name, bestScore);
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
    // Für heute zählen nur noch die Stunden, die nicht vorbei sind.
    final fromHour = _dayOffset == 0 ? now.hour : 0;
    final best = forecast.bestHour(fromHour: fromHour);
    final betterDay = isPro ? _clearlyBetterDay(today, forecast.dayScore) : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Beißprognose'),
        actions: [
          IconButton(
            tooltip: 'So funktioniert der Beißindex',
            icon: const Icon(Icons.help_outline_rounded),
            onPressed: () => showBiteIndexGuide(context),
          ),
        ],
      ),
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
                const SizedBox(height: 12),
                _Verdict(
                  text: BiteForecast.rating(best.score) != BiteForecast.rating(forecast.dayScore) &&
                          best.score < forecast.dayScore &&
                          fromHour > 0
                      ? 'Die besten Stunden von heute sind schon vorbei.'
                      : BiteForecast.verdict(forecast.dayScore),
                  best: best,
                  today: _dayOffset == 0,
                  betterDay: betterDay,
                  thunderstorm: forecast.hasThunderstorm(fromHour: fromHour),
                ),
                const SizedBox(height: 16),
                Text('Chancen je Stunde', style: theme.textTheme.titleSmall),
                Text('Je höher der Balken, desto besser. Tippe auf einen Balken, um zu sehen, wie sein Wert entsteht.',
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 8),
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
                              color: _scoreColor(h.score).withValues(alpha: h.time.hour == hour ? 1 : 0.4),
                            ),
                          ]),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const _ColorLegend(),
                const SizedBox(height: 14),
                Text('${selected.time.hour}:00 – ${selected.time.hour + 1}:00 Uhr · Wert ${selected.score}',
                    style: theme.textTheme.titleSmall),
                Text('So setzt sich der Wert zusammen. Tippe auf eine Zeile für die Erklärung.',
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 6),
                const _FactorRow(BiteFactor(BiteFactorKind.base, 'Grundwert', BiteForecaster.baseScore)),
                for (final f in selected.factors) _FactorRow(f, key: ValueKey((f.kind, f.label))),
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
                const SizedBox(height: 4),
                TextButton.icon(
                  onPressed: () => showBiteIndexGuide(context),
                  icon: const Icon(Icons.help_outline_rounded, size: 18),
                  label: const Text('So funktioniert der Beißindex'),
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

/// Farben passend zu [BiteForecast.rating]: grün ab „Gut“, gelb „Mittel“, rot darunter.
Color _scoreColor(int s) {
  if (s >= 65) return AppColors.ok;
  if (s >= 50) return AppColors.caution;
  return AppColors.coral;
}

/// Die Antwort auf „Lohnt es sich?“, bevor es an Zahlen und Balken geht.
class _Verdict extends StatelessWidget {
  const _Verdict({
    required this.text,
    required this.best,
    required this.today,
    required this.betterDay,
    required this.thunderstorm,
  });
  final String text;
  final HourlyBite best;
  final bool today;
  final (String, int)? betterDay;
  final bool thunderstorm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget line(IconData icon, Color color, String text) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
          ]),
        );
    final h = best.time.hour;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(text, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700)),
      line(Icons.schedule_rounded, theme.colorScheme.primary,
          '${today ? 'Beste Zeit ab jetzt' : 'Beste Zeit'}: $h bis ${h + 1} Uhr (Wert ${best.score})'),
      if (betterDay case (final name, final score))
        line(Icons.event_available_rounded, AppColors.ok, 'Bester Tag in der Vorschau: $name (Tageswert $score)'),
      if (thunderstorm)
        line(Icons.thunderstorm_rounded, AppColors.danger, 'Gewitter vorhergesagt. Bleib in dieser Zeit vom Wasser weg.'),
    ]);
  }
}

class _ColorLegend extends StatelessWidget {
  const _ColorLegend();

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall;
    return Wrap(spacing: 14, runSpacing: 4, children: [
      for (final (score, label) in const [(65, 'gut (ab 65)'), (50, 'mittel (50–64)'), (0, 'schwach (unter 50)')])
        Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: _scoreColor(score), borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 5),
          Text(label, style: style),
        ]),
    ]);
  }
}

/// Ein Faktor mit Punkten. Antippen klappt die Erklärung auf.
class _FactorRow extends StatefulWidget {
  const _FactorRow(this.factor, {super.key});
  final BiteFactor factor;

  @override
  State<_FactorRow> createState() => _FactorRowState();
}

class _FactorRowState extends State<_FactorRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final BiteFactor(:kind, :label, :points) = widget.factor;
    final color = points < 0 ? AppColors.danger : (kind == BiteFactorKind.base ? Colors.blueGrey : AppColors.ok);
    return Semantics(
      button: true,
      expanded: _open,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() => _open = !_open),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(points < 0 ? Icons.remove_circle_rounded : Icons.add_circle_rounded, size: 18, color: color),
                  const SizedBox(width: 8),
                  Expanded(child: Text(label)),
                  Text(points > 0 ? '+$points' : '$points', style: TextStyle(fontWeight: FontWeight.w800, color: color)),
                  const SizedBox(width: 4),
                  Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                      size: 18, color: theme.colorScheme.onSurfaceVariant),
                ],
              ),
              if (_open)
                Padding(
                  padding: const EdgeInsets.fromLTRB(26, 4, 22, 2),
                  child: Text(kind.explanation,
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Erklärt den Beißindex von Grund auf: Skala, Stundenwert, Tageswert, Grenzen.
Future<void> showBiteIndexGuide(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        Widget part(String title, String text) => Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: theme.textTheme.titleSmall),
                const SizedBox(height: 4),
                Text(text, style: theme.textTheme.bodyMedium),
              ]),
            );
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('So funktioniert der Beißindex', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              Text('Der Beißindex schätzt von 0 bis 100, wie gut die Bedingungen zum Angeln sind. Je höher, desto besser.',
                  style: theme.textTheme.bodyMedium),
              const SizedBox(height: 12),
              for (final (score, range) in const [
                (80, 'ab 80'),
                (65, '65–79'),
                (50, '50–64'),
                (35, '35–49'),
                (0, 'unter 35'),
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(
                      width: 78,
                      child: Text(range, style: TextStyle(fontWeight: FontWeight.w800, color: _scoreColor(score))),
                    ),
                    Expanded(
                      child: Text.rich(TextSpan(children: [
                        TextSpan(text: '${BiteForecast.rating(score)}: ', style: const TextStyle(fontWeight: FontWeight.w700)),
                        TextSpan(text: BiteForecast.verdict(score)),
                      ])),
                    ),
                  ]),
                ),
              part('Der Wert einer Stunde',
                  'Jede Stunde startet mit ${BiteForecaster.baseScore} Punkten. Günstige Bedingungen wie Dämmerung, Mondstand oder '
                  'passender Luftdruck bringen Punkte, ungünstige kosten welche. Welche das sind, siehst du unter den Balken.'),
              part('Der Tageswert',
                  'Das ist der Durchschnitt der drei besten Stunden des Tages. Ein guter Tageswert heißt also nicht, dass es '
                  'den ganzen Tag beißt. Achte auf die hohen Balken.'),
              part('Alle Fische oder eine Art',
                  '„Alle Fische“ zeigt die allgemeine Lage. Wählst du eine Art, zählen auch Saison, Temperatur, Licht und '
                  'ihre Vorliebe für Tag oder Nacht. Deshalb kann Hecht am selben Tag einen anderen Wert haben als Zander.'),
              part('Was der Index nicht weiß',
                  'Er ist eine Faustregel und keine Garantie. Gewässer, Köder und Angelplatz kennt er nicht. Auch bei 40 kann '
                  'ein guter Fisch beißen. Ob du eine Art gerade fangen darfst, steht unter „Regeln“.'),
            ]),
          ),
        );
      },
    );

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
