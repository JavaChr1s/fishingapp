import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_info.dart';
import '../core/theme.dart';
import '../data/species_catalog.dart';
import '../models/federal_state.dart';
import '../models/regulation.dart';
import '../models/spot.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/fish_icon.dart';
import '../widgets/species_picker.dart';
import 'paywall_screen.dart';

/// Gewässer anlegen/bearbeiten, inkl. eigener Regeln aus Gewässerordnung oder Gastkarte.
class SpotEditScreen extends ConsumerStatefulWidget {
  const SpotEditScreen({super.key, this.existing, this.initialLat, this.initialLon, this.stateCode});
  final Spot? existing;
  final double? initialLat;
  final double? initialLon;
  final String? stateCode;

  /// Gibt die ID des gespeicherten Gewässers zurück.
  ///
  /// Neue Gewässer sind in der Gratis-Version auf [AppInfo.freeSpotLimit]
  /// begrenzt: ist das Limit erreicht, öffnet sich stattdessen die Pro-Seite.
  static Future<String?> open(BuildContext context,
      {Spot? existing, double? initialLat, double? initialLon, String? stateCode}) async {
    if (existing == null) {
      final container = ProviderScope.containerOf(context, listen: false);
      bool allowed() => AppInfo.canAddSpot(
            isPro: container.read(isProProvider),
            count: container.read(spotsProvider).length,
          );
      if (!allowed()) {
        await PaywallScreen.open(context, highlight: ProFeature.spots);
        // Wurde Pro gerade gekauft, geht es direkt mit dem neuen Gewässer weiter.
        if (!context.mounted || !allowed()) return null;
      }
    }
    return Navigator.of(context).push<String>(MaterialPageRoute(
      builder: (_) => SpotEditScreen(existing: existing, initialLat: initialLat, initialLon: initialLon, stateCode: stateCode),
    ));
  }

  @override
  ConsumerState<SpotEditScreen> createState() => _SpotEditScreenState();
}

class _SpotEditScreenState extends ConsumerState<SpotEditScreen> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _permit = TextEditingController(text: widget.existing?.permitInfo ?? '');
  late final _notes = TextEditingController(text: widget.existing?.notes ?? '');
  late double? _lat = widget.existing?.latitude ?? widget.initialLat;
  late double? _lon = widget.existing?.longitude ?? widget.initialLon;
  late WaterType _water = widget.existing?.water ?? WaterType.inland;
  late String? _state = widget.existing?.stateCode ?? widget.stateCode ?? ref.read(homeStateProvider)?.code;
  late List<SpeciesRule> _rules = [...?widget.existing?.rules];
  late bool _favorite = widget.existing?.favorite ?? false;
  bool _locating = false;

  @override
  void dispose() {
    _name.dispose();
    _permit.dispose();
    _notes.dispose();
    super.dispose();
  }

  String? _clean(String s) => s.trim().isEmpty ? null : s.trim();

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      showSnack(context, 'Bitte gib dem Gewässer einen Namen.');
      return;
    }
    final spot = Spot(
      id: widget.existing?.id ?? newId(),
      name: _name.text.trim(),
      latitude: _lat,
      longitude: _lon,
      water: _water,
      stateCode: _state,
      permitInfo: _clean(_permit.text),
      notes: _clean(_notes.text),
      rules: _rules,
      favorite: _favorite,
    );
    await ref.read(appDataProvider.notifier).upsertSpot(spot);
    if (mounted) Navigator.of(context).pop(spot.id);
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    final loc = await ref.read(locationServiceProvider).locate();
    if (!mounted) return;
    setState(() {
      _locating = false;
      if (loc != null) {
        _lat = loc.point.latitude;
        _lon = loc.point.longitude;
        _state = loc.state?.code ?? _state;
      }
    });
    if (loc == null) showSnack(context, 'Standort nicht verfügbar. Ist die Freigabe erteilt?');
  }

  Future<void> _editRule([int? index]) async {
    if (!ref.read(isProProvider)) {
      await PaywallScreen.open(context, highlight: ProFeature.waterRules);
      return;
    }
    final rule = await showModalBottomSheet<SpeciesRule>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _RuleEditor(initial: index == null ? null : _rules[index]),
    );
    if (rule == null) return;
    setState(() {
      if (index == null) {
        _rules = [..._rules, rule];
      } else {
        _rules = [..._rules]..[index] = rule;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = FederalState.fromCode(_state);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Neues Gewässer' : 'Gewässer bearbeiten'),
        actions: [
          if (widget.existing != null)
            IconButton(
              tooltip: 'Löschen',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Gewässer löschen?'),
                    content: const Text('Fänge bleiben erhalten, verlieren aber die Zuordnung.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
                      FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Löschen')),
                    ],
                  ),
                );
                if (ok == true) {
                  await ref.read(appDataProvider.notifier).deleteSpot(widget.existing!.id);
                  if (context.mounted) Navigator.of(context).pop();
                }
              },
            ),
          TextButton(onPressed: _save, child: const Text('Speichern')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Name', hintText: 'z. B. Baggersee Nord, Rhein km 712'),
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            value: _favorite,
            onChanged: (v) => setState(() => _favorite = v),
            title: const Text('Lieblingsgewässer'),
            secondary: Icon(_favorite ? Icons.star_rounded : Icons.star_outline_rounded, color: AppColors.sun),
          ),
          const SectionTitle('Lage'),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Icon(Icons.my_location_rounded),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(_lat == null ? 'Kein Standort gespeichert' : '${_lat!.toStringAsFixed(5)}, ${_lon!.toStringAsFixed(5)}'),
                  ),
                  if (_locating)
                    const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  else
                    TextButton(onPressed: _locate, child: const Text('Hier')),
                ]),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _state,
                  decoration: const InputDecoration(labelText: 'Bundesland'),
                  items: [for (final s in FederalState.values) DropdownMenuItem(value: s.code, child: Text(s.label))],
                  onChanged: (v) => setState(() => _state = v),
                ),
                if (state?.hasCoast ?? false) ...[
                  const SizedBox(height: 10),
                  SegmentedButton<WaterType>(
                    segments: const [
                      ButtonSegment(value: WaterType.inland, label: Text('Binnengewässer')),
                      ButtonSegment(value: WaterType.coastal, label: Text('Küste')),
                    ],
                    selected: {_water},
                    onSelectionChanged: (s) => setState(() => _water = s.first),
                  ),
                ],
              ],
            ),
          ),
          const SectionTitle('Erlaubnis'),
          TextField(
            controller: _permit,
            decoration: const InputDecoration(
              labelText: 'Verein / Erlaubnisschein',
              hintText: 'z. B. ASV Petri Heil, Jahreskarte 2027',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notes,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Notizen', hintText: 'Parken, Hotspots, Tiefen …'),
          ),
          SectionTitle(
            'Eigene Gewässerregeln',
            trailing: TextButton.icon(onPressed: () => _editRule(), icon: const Icon(Icons.add_rounded), label: const Text('Regel')),
          ),
          Text(
            'Viele Gewässerordnungen sind strenger als das Landesrecht (z. B. Hecht ab 60 cm, Entnahmelimit). '
            'Trag sie hier ein – beim Fang prüft ${AppInfo.name} beides.',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          if (_rules.isEmpty)
            ProGate(
              feature: ProFeature.waterRules,
              child: SectionCard(
                onTap: () => _editRule(),
                child: const Row(children: [
                  Icon(Icons.rule_rounded),
                  SizedBox(width: 10),
                  Expanded(child: Text('Noch keine eigenen Regeln')),
                ]),
              ),
            ),
          for (var i = 0; i < _rules.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SectionCard(
                padding: const EdgeInsets.all(10),
                onTap: () => _editRule(i),
                child: Row(children: [
                  FishBadge(speciesId: _rules[i].speciesId, size: 40),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(findSpecies(_rules[i].speciesId)?.name ?? _rules[i].speciesId, style: theme.textTheme.titleSmall),
                      Text(_rules[i].summary(), style: theme.textTheme.bodySmall),
                    ]),
                  ),
                  IconButton(
                    tooltip: 'Regel entfernen',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(() => _rules = [..._rules]..removeAt(i)),
                  ),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}

class _RuleEditor extends StatefulWidget {
  const _RuleEditor({this.initial});
  final SpeciesRule? initial;

  @override
  State<_RuleEditor> createState() => _RuleEditorState();
}

class _RuleEditorState extends State<_RuleEditor> {
  late String? _species = widget.initial?.speciesId;
  late final _min = TextEditingController(text: _fmt(widget.initial?.minCm));
  late final _max = TextEditingController(text: _fmt(widget.initial?.maxCm));
  late final _limit = TextEditingController(text: widget.initial?.dailyLimit?.toString() ?? '');
  late final _note = TextEditingController(text: widget.initial?.note ?? '');
  late bool _protected = widget.initial?.protectedYearRound ?? false;
  late ClosedSeason? _season = widget.initial?.closedSeasons.firstOrNull;

  static String _fmt(double? v) => v == null ? '' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString());

  double? _parse(String s) => double.tryParse(s.replaceAll(',', '.').trim());

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    _limit.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickSeason() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year, 1, 1),
      lastDate: DateTime(now.year + 1, 12, 31),
      helpText: 'Schonzeit (Jahr egal)',
      initialDateRange: _season == null
          ? null
          : DateTimeRange(
              start: _season!.from.inYear(now.year),
              end: _season!.wrapsYear ? _season!.to.inYear(now.year + 1) : _season!.to.inYear(now.year),
            ),
    );
    if (range == null) return;
    setState(() => _season = ClosedSeason(
          DayOfYear(range.start.month, range.start.day),
          DayOfYear(range.end.month, range.end.day),
        ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final digits = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))];
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Gewässerregel', style: theme.textTheme.titleLarge),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: _species == null ? const Icon(Icons.set_meal_rounded) : FishBadge(speciesId: _species!, size: 40),
              title: Text(_species == null ? 'Fischart wählen' : findSpecies(_species!)?.name ?? _species!),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () async {
                final s = await pickSpecies(context);
                if (s != null) setState(() => _species = s);
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _protected,
              onChanged: (v) => setState(() => _protected = v),
              title: const Text('Ganzjährig geschont / Entnahmeverbot'),
            ),
            if (!_protected) ...[
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _min,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: digits,
                    decoration: const InputDecoration(labelText: 'Mindestmaß (cm)'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _max,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: digits,
                    decoration: const InputDecoration(labelText: 'Höchstmaß (cm)'),
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              TextField(
                controller: _limit,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'Max. Entnahme pro Tag'),
              ),
              const SizedBox(height: 6),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_busy_rounded),
                title: Text(_season == null ? 'Schonzeit hinzufügen' : 'Schonzeit ${_season!.format()}'),
                trailing: _season == null
                    ? const Icon(Icons.chevron_right_rounded)
                    : IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => setState(() => _season = null)),
                onTap: _pickSeason,
              ),
            ],
            TextField(controller: _note, decoration: const InputDecoration(labelText: 'Hinweis (optional)')),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _species == null
                  ? null
                  : () => Navigator.pop(
                        context,
                        SpeciesRule(
                          speciesId: _species!,
                          protectedYearRound: _protected,
                          minCm: _protected ? null : _parse(_min.text),
                          maxCm: _protected ? null : _parse(_max.text),
                          dailyLimit: _protected ? null : int.tryParse(_limit.text),
                          closedSeasons: _protected || _season == null ? const [] : [_season!],
                          note: _note.text.trim().isEmpty ? null : _note.text.trim(),
                        ),
                      ),
              child: const Text('Übernehmen'),
            ),
          ],
        ),
      ),
    );
  }
}
