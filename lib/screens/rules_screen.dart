import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_info.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../data/species_catalog.dart';
import '../models/federal_state.dart';
import '../models/regulation.dart';
import '../services/rule_checker.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/fish_icon.dart';
import '../widgets/season_bar.dart';
import '../widgets/species_picker.dart';
import 'paywall_screen.dart';
import 'species_detail_screen.dart';

enum _RulesView { today, calendar, sources }

/// Schonzeiten & Mindestmaße: heutige Ampel, Jahreskalender und Quellen.
class RulesScreen extends ConsumerStatefulWidget {
  const RulesScreen({super.key});

  @override
  ConsumerState<RulesScreen> createState() => _RulesScreenState();
}

class _RulesScreenState extends ConsumerState<RulesScreen> {
  FederalState? _state;
  DateTime? _date;
  WaterType _water = WaterType.inland;
  _RulesView _view = _RulesView.today;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final isPro = ref.watch(isProProvider);
    final state = _state ?? ref.watch(activeStateProvider);
    final date = _date ?? now;

    if (state == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Regeln')),
        body: EmptyState(
          icon: Icons.flag_rounded,
          title: 'Kein Bundesland gewählt',
          text: 'Wähle dein Heimat-Bundesland, um Schonzeiten und Mindestmaße zu sehen.',
          action: FilledButton(onPressed: () => _pickState(context, isPro), child: const Text('Bundesland wählen')),
        ),
      );
    }
    final regAsync = ref.watch(regulationProvider(state));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Schonzeiten & Maße'),
        actions: [
          IconButton(
            tooltip: 'Fisch prüfen',
            icon: const Icon(Icons.fact_check_rounded),
            onPressed: () => regAsync.whenData((reg) => _quickCheck(context, reg, date)),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: _HeaderChip(
                    icon: Icons.flag_rounded,
                    label: state.label,
                    onTap: () => _pickState(context, isPro),
                  ),
                ),
                const SizedBox(width: 8),
                _HeaderChip(
                  icon: Icons.event_rounded,
                  label: DateUtils.isSameDay(date, now) ? 'Heute' : Fmt.dateShort(date),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: DateTime(now.year - 1),
                      lastDate: DateTime(now.year + 2, 12, 31),
                      helpText: 'Regeln für Datum prüfen',
                    );
                    if (picked != null) setState(() => _date = picked);
                  },
                ),
              ],
            ),
          ),
          if (state.hasCoast)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<WaterType>(
                  segments: const [
                    ButtonSegment(value: WaterType.inland, label: Text('Binnen'), icon: Icon(Icons.water_rounded)),
                    ButtonSegment(value: WaterType.coastal, label: Text('Küste'), icon: Icon(Icons.sailing_rounded)),
                  ],
                  selected: {_water},
                  onSelectionChanged: (s) => setState(() => _water = s.first),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<_RulesView>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: _RulesView.today, label: Text('Ampel')),
                  ButtonSegment(value: _RulesView.calendar, label: Text('Kalender')),
                  ButtonSegment(value: _RulesView.sources, label: Text('Quellen')),
                ],
                selected: {_view},
                onSelectionChanged: (s) => setState(() => _view = s.first),
              ),
            ),
          ),
          Expanded(
            child: regAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Regeln konnten nicht geladen werden:\n$e')),
              data: (reg) {
                final water = state.hasCoast ? _water : WaterType.all;
                return switch (_view) {
                  _RulesView.today => _TodayList(
                      reg: reg,
                      date: date,
                      water: water,
                      query: _query,
                      onQuery: (q) => setState(() => _query = q),
                    ),
                  _RulesView.calendar => _CalendarList(reg: reg, date: date, water: water),
                  _RulesView.sources => _Sources(reg: reg),
                };
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickState(BuildContext context, bool isPro) async {
    final home = ref.read(homeStateProvider);
    final picked = await showModalBottomSheet<FederalState>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (ctx, scroll) => ListView(
          controller: scroll,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('Bundesland', style: Theme.of(ctx).textTheme.titleLarge),
            ),
            if (!isPro)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text('Kostenlos: dein Heimat-Bundesland. Alle anderen mit Pro.',
                    style: Theme.of(ctx).textTheme.bodySmall),
              ),
            for (final s in FederalState.values)
              ListTile(
                leading: CircleAvatar(child: Text(s.code, style: const TextStyle(fontSize: 12))),
                title: Text(s.label),
                subtitle: s == home ? const Text('Heimat-Bundesland') : null,
                trailing: !isPro && s != home ? const Icon(Icons.lock_rounded, size: 18) : null,
                onTap: () => Navigator.pop(ctx, s),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !context.mounted) return;
    if (!isPro && picked != home) {
      await PaywallScreen.open(context, highlight: ProFeature.allStates);
      return;
    }
    setState(() => _state = picked);
  }

  Future<void> _quickCheck(BuildContext context, StateRegulation reg, DateTime date) async {
    final speciesId = await pickSpecies(context, recent: ref.read(settingsProvider).favoriteSpecies);
    if (speciesId == null || !context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _QuickCheckSheet(reg: reg, speciesId: speciesId, date: date, water: reg.state.hasCoast ? _water : WaterType.all),
    );
  }
}

class _HeaderChip extends StatelessWidget {
  const _HeaderChip({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.cardTheme.color,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: 6),
              Flexible(child: Text(label, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall)),
              const Icon(Icons.expand_more_rounded, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

class _TodayList extends StatelessWidget {
  const _TodayList({required this.reg, required this.date, required this.water, required this.query, required this.onQuery});
  final StateRegulation reg;
  final DateTime date;
  final WaterType water;
  final String query;
  final ValueChanged<String> onQuery;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final all = const SeasonOverview().forDay(reg, date, water: water);
    final list = all.where((s) => findSpecies(s.speciesId)?.matches(query) ?? false).toList();
    final closed = list.where((s) => s.status == SeasonStatus.closed).toList();
    final protected = list.where((s) => s.status == SeasonStatus.protectedYearRound).toList();
    final open = list.where((s) => s.status == SeasonStatus.open || s.status == SeasonStatus.conditional).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
      children: [
        TextField(
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded), hintText: 'Art suchen, z. B. Zander'),
          onChanged: onQuery,
        ),
        if (!reg.isVerified) ...[
          const SizedBox(height: 10),
          _UnverifiedBanner(reg: reg),
        ],
        const SizedBox(height: 6),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _Count(count: closed.length, label: 'Schonzeit', color: AppColors.danger),
            _Count(count: open.length, label: 'offen', color: AppColors.ok),
            _Count(count: protected.length, label: 'geschützt', color: Colors.blueGrey),
          ]),
        ),
        if (closed.isNotEmpty) ...[
          const SectionTitle('Gerade in der Schonzeit'),
          for (final s in closed) _SpeciesTile(status: s, date: date, state: reg.state),
        ],
        if (open.isNotEmpty) ...[
          const SectionTitle('Fangen erlaubt'),
          for (final s in open) _SpeciesTile(status: s, date: date, state: reg.state),
        ],
        if (protected.isNotEmpty) ...[
          const SectionTitle('Ganzjährig geschützt'),
          for (final s in protected) _SpeciesTile(status: s, date: date, state: reg.state),
        ],
        const SizedBox(height: 16),
        Text(
          'Ohne Gewähr. Maßgeblich sind die amtlichen Texte sowie die Gewässerordnung bzw. dein Erlaubnisschein, '
          'die oft strengere Regeln enthalten.',
          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.count, required this.label, required this.color});
  final int count;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(16)),
            child: Column(children: [
              Text('$count', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: color)),
              Text(label, textAlign: TextAlign.center, style: Theme.of(context).textTheme.labelSmall),
            ]),
          ),
        ),
      );
}

class _SpeciesTile extends StatelessWidget {
  const _SpeciesTile({required this.status, required this.date, required this.state});
  final SpeciesDayStatus status;
  final DateTime date;
  final FederalState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final species = findSpecies(status.speciesId);
    final today = DateTime(date.year, date.month, date.day);
    final (color, text) = switch (status.status) {
      SeasonStatus.closed => (AppColors.danger, 'bis ${Fmt.dateShort(status.closedUntil!)}'),
      SeasonStatus.protectedYearRound => (Colors.blueGrey, 'geschützt'),
      SeasonStatus.conditional => (AppColors.caution, 'mit Bedingung'),
      SeasonStatus.open => (AppColors.ok, 'offen'),
    };
    final soon = status.status == SeasonStatus.open && status.nextClosedStart != null
        ? status.nextClosedStart!.difference(today).inDays
        : null;
    final uncertain = status.rules.any((r) => r.uncertain);
    final min = status.minCm;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SectionCard(
        padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
        onTap: () => SpeciesDetailScreen.open(context, status.speciesId, state: state),
        child: Row(
          children: [
            FishBadge(speciesId: status.speciesId, size: 46),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Flexible(child: Text(species?.name ?? status.speciesId, style: theme.textTheme.titleSmall)),
                    if (uncertain) ...[
                      const SizedBox(width: 4),
                      const Icon(Icons.help_outline_rounded, size: 15, color: AppColors.caution),
                    ],
                  ]),
                  Text(
                    [
                      if (min != null) 'Mindestmaß ${Fmt.cm(min)}',
                      if (soon != null && soon <= 30) 'Schonzeit ${Fmt.relativeDays(soon)}',
                      if (min == null && (soon == null || soon > 30)) status.rules.first.summary(),
                    ].join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Pill(text, color: color),
          ],
        ),
      ),
    );
  }
}

class _CalendarList extends StatelessWidget {
  const _CalendarList({required this.reg, required this.date, required this.water});
  final StateRegulation reg;
  final DateTime date;
  final WaterType water;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final all = const SeasonOverview().forDay(reg, date, water: water)
        .where((s) => s.status != SeasonStatus.protectedYearRound)
        .where((s) => s.rules.any((r) => r.closedSeasons.isNotEmpty))
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
      children: [
        const SeasonLegend(),
        const SizedBox(height: 10),
        SectionCard(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: Column(
            children: [
              Row(children: [
                const SizedBox(width: 92),
                const Expanded(child: MonthLabels()),
              ]),
              const SizedBox(height: 6),
              for (final s in all)
                InkWell(
                  onTap: () => SpeciesDetailScreen.open(context, s.speciesId, state: reg.state),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 92,
                          child: Text(findSpecies(s.speciesId)?.name ?? s.speciesId,
                              overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
                        ),
                        Expanded(child: SeasonBar(rules: s.rules, today: date, height: 12)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Sources extends StatelessWidget {
  const _Sources({required this.reg});
  final StateRegulation reg;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
      children: [
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(reg.state.label, style: theme.textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(reg.legalBasis, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 6, children: [
                reg.isVerified
                    ? const Pill('Amtliche Quelle', color: AppColors.ok, icon: Icons.verified_rounded)
                    : const Pill('Sekundärquelle – bitte prüfen', color: AppColors.caution, icon: Icons.warning_amber_rounded),
                Pill('Stand ${Fmt.date(reg.lastChecked)}', color: Colors.blueGrey, icon: Icons.update_rounded),
                Pill('${reg.rules.length} Regeln', color: theme.colorScheme.primary),
              ]),
            ],
          ),
        ),
        if (reg.notes.isNotEmpty) ...[
          const SectionTitle('Wichtige Hinweise'),
          for (final n in reg.notes)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.info_outline_rounded, size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(child: Text(n)),
              ]),
            ),
        ],
        const SectionTitle('Quellen'),
        for (final s in reg.sources)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: const Icon(Icons.link_rounded),
              title: Text(s.title),
              subtitle: Text(Uri.tryParse(s.url)?.host ?? s.url),
              trailing: const Icon(Icons.open_in_new_rounded, size: 18),
              onTap: () => launchUrl(Uri.parse(s.url), mode: LaunchMode.externalApplication),
            ),
          ),
        const SizedBox(height: 12),
        Text(
          '${AppInfo.name} fasst die Landesfischereiverordnungen sorgfältig zusammen, ersetzt aber keine Rechtsberatung. '
          'Fehler gefunden? Schreib uns: ${AppInfo.supportEmail}',
          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _UnverifiedBanner extends StatelessWidget {
  const _UnverifiedBanner({required this.reg});
  final StateRegulation reg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.caution.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(children: [
          const Icon(Icons.warning_amber_rounded, color: AppColors.caution),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Für ${reg.state.label} sind die Daten noch nicht mit dem amtlichen Verordnungstext abgeglichen. '
              'Bitte vor Ort prüfen.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ]),
      );
}

class _QuickCheckSheet extends StatefulWidget {
  const _QuickCheckSheet({required this.reg, required this.speciesId, required this.date, required this.water});
  final StateRegulation reg;
  final String speciesId;
  final DateTime date;
  final WaterType water;

  @override
  State<_QuickCheckSheet> createState() => _QuickCheckSheetState();
}

class _QuickCheckSheetState extends State<_QuickCheckSheet> {
  double? _length;

  @override
  Widget build(BuildContext context) {
    final species = findSpecies(widget.speciesId);
    final theme = Theme.of(context);
    final result = const RuleChecker().check(
      speciesId: widget.speciesId,
      date: widget.date,
      lengthCm: _length,
      regulation: widget.reg,
      water: widget.water,
    );
    final max = (species?.maxCm ?? 100).toDouble().clamp(20, 250).toDouble();
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            FishBadge(speciesId: widget.speciesId),
            const SizedBox(width: 12),
            Expanded(child: Text('${species?.name ?? widget.speciesId} prüfen', style: theme.textTheme.titleLarge)),
          ]),
          const SizedBox(height: 16),
          Text(_length == null ? 'Länge: noch nicht gemessen' : 'Länge: ${Fmt.cm(_length)}', style: theme.textTheme.titleMedium),
          Slider(
            value: (_length ?? 0).clamp(0, max),
            max: max,
            divisions: max.round(),
            label: Fmt.cm(_length ?? 0),
            onChanged: (v) => setState(() => _length = v == 0 ? null : v.roundToDouble()),
          ),
          RuleCheckBanner(result: result, stateLabel: widget.reg.state.label),
        ],
      ),
    );
  }
}
