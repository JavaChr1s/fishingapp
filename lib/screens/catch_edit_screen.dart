import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_info.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../data/species_catalog.dart';
import '../models/catch_entry.dart';
import '../models/federal_state.dart';
import '../models/regulation.dart';
import '../models/spot.dart';
import '../models/weather.dart';
import '../services/astro.dart';
import '../services/location_service.dart';
import '../services/rule_checker.dart';
import '../services/statistics.dart';
import '../services/storage_file_stub.dart' if (dart.io) '../services/storage_file_io.dart' as files;
import '../state/providers.dart';
import '../widgets/celebration.dart';
import '../widgets/common.dart';
import '../widgets/fish_icon.dart';
import '../widgets/photo_image.dart';
import '../widgets/species_picker.dart';
import 'paywall_screen.dart';
import 'spot_edit_screen.dart';

class CatchEditScreen extends ConsumerStatefulWidget {
  const CatchEditScreen({super.key, this.existing, this.presetSpecies, this.template});
  final CatchEntry? existing;
  final String? presetSpecies;

  /// Vorlage für einen neuen Fang („Als neuen Fang kopieren“): Art, Köder,
  /// Methode, Gewässer, Länge und Anzahl werden übernommen, Zeit und Ort neu erfasst.
  final CatchEntry? template;

  /// Neue Fänge sind in der Gratis-Version auf [AppInfo.freeCatchLimit]
  /// begrenzt: ist das Limit erreicht, öffnet sich stattdessen die Pro-Seite.
  static Future<void> open(BuildContext context, {CatchEntry? existing, String? presetSpecies, CatchEntry? template}) async {
    if (existing == null) {
      final container = ProviderScope.containerOf(context, listen: false);
      bool allowed() => AppInfo.canAddCatch(
            isPro: container.read(isProProvider),
            count: container.read(catchesProvider).length,
          );
      if (!allowed()) {
        await PaywallScreen.open(context, highlight: ProFeature.catches);
        // Wurde Pro gerade gekauft, geht es direkt mit dem neuen Fang weiter.
        if (!context.mounted || !allowed()) return;
      }
    }
    await Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: existing == null,
      builder: (_) => CatchEditScreen(existing: existing, presetSpecies: presetSpecies, template: template),
    ));
  }

  @override
  ConsumerState<CatchEditScreen> createState() => _CatchEditScreenState();
}

class _CatchEditScreenState extends ConsumerState<CatchEditScreen> {
  late final CatchEntry? _base = widget.existing ?? widget.template;
  late String? _speciesId = _base?.speciesId ?? widget.presetSpecies;
  late DateTime _time = widget.existing?.time ?? ref.read(clockProvider)();
  late double? _length = _base?.lengthCm;
  late double? _manualWeight = widget.existing?.weightEstimated == false ? widget.existing?.weightG : null;
  late bool _released = _base?.released ?? false;
  late String? _spotId = _base?.spotId;
  late WaterType _water = _base?.water ?? WaterType.inland;
  late final _bait = TextEditingController(text: _base?.bait ?? '');
  late String? _method = _base?.method;
  late int _count = _base?.count ?? 1;
  late final _notes = TextEditingController(text: widget.existing?.notes ?? '');
  late List<String> _photos = [...?widget.existing?.photos];
  late double? _lat = widget.existing?.latitude;
  late double? _lon = widget.existing?.longitude;
  late WeatherSnapshot? _weather = widget.existing?.weather;
  late String? _stateCode = widget.existing?.stateCode;
  bool _saveLocation = true;
  bool _locating = false;
  bool _saving = false;

  bool get _isNew => widget.existing == null;
  bool _templateApplied = false;

  void _applyTemplate(CatchEntry t) {
    setState(() {
      _templateApplied = true;
      _speciesId = t.speciesId;
      _length = t.lengthCm;
      _released = t.released;
      _spotId = t.spotId ?? _spotId;
      _water = t.water;
      _bait.text = t.bait ?? '';
      _method = t.method;
      _count = t.count;
    });
  }

  @override
  void initState() {
    super.initState();
    if (_isNew) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _captureContext();
        if (_speciesId == null) _chooseSpecies();
      });
    }
  }

  @override
  void dispose() {
    _bait.dispose();
    _notes.dispose();
    super.dispose();
  }

  /// Standort, Bundesland und Wetter automatisch erfassen.
  Future<void> _captureContext() async {
    if (!ref.read(settingsProvider).useLocation) {
      _stateCode ??= ref.read(activeStateProvider)?.code;
      setState(() {});
      return;
    }
    setState(() => _locating = true);
    final loc = ref.read(locationProvider).value ?? await ref.read(locationServiceProvider).locate();
    if (!mounted) return;
    final isPro = ref.read(isProProvider);
    setState(() {
      _locating = false;
      if (loc != null) {
        _lat = loc.point.latitude;
        _lon = loc.point.longitude;
      }
      _stateCode = (isPro ? loc?.state?.code : null) ?? ref.read(homeStateProvider)?.code;
      // Gewässer des laufenden Angeltags übernehmen, sonst das nächstgelegene (bis 1,5 km) vorschlagen.
      _spotId ??= ref.read(runningSessionProvider)?.spotId;
      if (loc != null && _spotId == null) {
        _spotId = _nearestSpot(loc.point.latitude, loc.point.longitude)?.id;
      }
    });
    await _loadWeather();
  }

  Spot? _nearestSpot(double lat, double lon) {
    Spot? best;
    var bestD = 1.5;
    for (final s in ref.read(spotsProvider)) {
      if (!s.hasLocation) continue;
      final d = _distanceKm(lat, lon, s.latitude!, s.longitude!);
      if (d < bestD) {
        bestD = d;
        best = s;
      }
    }
    return best;
  }

  static double _distanceKm(double lat1, double lon1, double lat2, double lon2) {
    const k = 111.32;
    final dx = (lon2 - lon1) * k * 0.64; // cos(50°) ≈ 0,64 für Deutschland
    final dy = (lat2 - lat1) * k;
    return (dx * dx + dy * dy).abs() < 1e-12 ? 0 : _sqrt(dx * dx + dy * dy);
  }

  static double _sqrt(double v) {
    var x = v;
    for (var i = 0; i < 20; i++) {
      x = 0.5 * (x + v / x);
    }
    return x;
  }

  Future<void> _chooseSpecies() async {
    final recent = ref.read(catchesProvider).map((c) => c.speciesId).toList();
    final id = await pickSpecies(context, recent: recent);
    if (id != null && mounted) {
      setState(() {
        _speciesId = id;
        final max = findSpecies(id)?.maxCm ?? 100;
        if (_length != null && _length! > max) _length = max.toDouble();
      });
    }
  }

  Spot? get _spot => _spotId == null ? null : ref.read(spotMapProvider)[_spotId];

  FederalState? get _ruleState => FederalState.fromCode(_spot?.stateCode ?? _stateCode) ?? ref.read(activeStateProvider);

  double? get _estimatedWeight {
    if (_speciesId == null || _length == null) return null;
    return findSpecies(_speciesId!)?.estimateWeightGrams(_length!);
  }

  RuleCheckResult? _check(StateRegulation? reg) {
    if (_speciesId == null) return null;
    final catches = ref.read(catchesProvider);
    final keptBefore = catches
        .where((c) =>
            c.id != widget.existing?.id &&
            c.speciesId == _speciesId &&
            c.kept &&
            c.time.year == _time.year &&
            c.time.month == _time.month &&
            c.time.day == _time.day)
        .fold(0, (sum, c) => sum + c.count);
    // Bei mehreren Fischen in einem Eintrag zählen alle außer dem letzten schon zum Tageslimit.
    final kept = keptBefore + (_released ? 0 : _count - 1);
    final isPro = ref.read(isProProvider);
    return const RuleChecker().check(
      speciesId: _speciesId!,
      date: _time,
      lengthCm: _length,
      regulation: reg,
      water: _water,
      waterRules: isPro ? (_spot?.rules ?? const []) : const [],
      waterName: _spot?.name,
      keptTodaySameSpecies: kept,
    );
  }

  Future<void> _addPhoto(ImageSource source) async {
    try {
      final x = await ImagePicker().pickImage(source: source, maxWidth: 2400, imageQuality: 85);
      if (x == null) return;
      final path = kIsWeb ? x.path : await files.persistPhoto(x.path);
      if (mounted) setState(() => _photos = [..._photos, path]);
    } catch (e) {
      if (mounted) showSnack(context, 'Foto konnte nicht geladen werden: $e');
    }
  }

  Future<void> _pickDateTime() async {
    // Grenzen so wählen, dass auch importierte, sehr alte Fänge den Dialog nicht sprengen.
    final last = DateTime.now().add(const Duration(days: 1));
    final first = DateTime(1950);
    final d = await showDatePicker(
      context: context,
      initialDate: _time.isAfter(last) ? last : (_time.isBefore(first) ? first : _time),
      firstDate: first,
      lastDate: last,
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_time));
    if (!mounted) return;
    final next = DateTime(d.year, d.month, d.day, t?.hour ?? _time.hour, t?.minute ?? _time.minute);
    if (next == _time) return;
    // Das beim Öffnen erfasste Wetter gehört zum alten Zeitpunkt: verwerfen und neu laden.
    setState(() {
      _time = next;
      _weather = null;
    });
    await _loadWeather();
  }

  /// Wetter zum Fangzeitpunkt (Bright Sky liefert auch zurückliegende Tage).
  Future<void> _loadWeather() async {
    final at = _time;
    final p = _lat != null && _lon != null ? GeoPoint(_lat!, _lon!) : ref.read(effectivePointProvider);
    try {
      final w = await ref.read(weatherServiceProvider).current(p.latitude, p.longitude, now: at);
      if (mounted && at == _time) setState(() => _weather = w);
    } catch (_) {
      // offline oder kein Wert für diesen Zeitpunkt – Fang trotzdem speichern
    }
  }

  Future<void> _editLength() async {
    final ctrl = TextEditingController(text: _length == null ? '' : Fmt.number(_length!, digits: 1).replaceAll(',0', ''));
    final v = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Länge in cm'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
          decoration: const InputDecoration(suffixText: 'cm'),
          onSubmitted: (s) => Navigator.pop(context, double.tryParse(s.replaceAll(',', '.'))),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
          FilledButton(
            onPressed: () => Navigator.pop(context, double.tryParse(ctrl.text.replaceAll(',', '.'))),
            child: const Text('Übernehmen'),
          ),
        ],
      ),
    );
    if (v != null && v > 0 && mounted) setState(() => _length = v.clamp(1, 500).toDouble());
  }

  Future<void> _editWeight() async {
    final ctrl = TextEditingController(text: _manualWeight?.round().toString() ?? '');
    final v = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Gewicht in Gramm'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            suffixText: 'g',
            helperText: _estimatedWeight == null ? null : 'Schätzung: ${Fmt.weight(_estimatedWeight)}',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, -1), child: const Text('Schätzung nutzen')),
          FilledButton(onPressed: () => Navigator.pop(context, double.tryParse(ctrl.text)), child: const Text('Übernehmen')),
        ],
      ),
    );
    if (v == null || !mounted) return;
    setState(() => _manualWeight = v <= 0 ? null : v);
  }

  Future<void> _save(RuleCheckResult? result) async {
    if (_speciesId == null) {
      showSnack(context, 'Bitte eine Fischart wählen.');
      return;
    }
    var released = _released;
    if (result?.status == CheckStatus.mustRelease && !released) {
      final choice = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(Icons.do_not_disturb_on_rounded, color: AppColors.danger, size: 40),
          title: const Text('Dieser Fisch muss zurück'),
          content: Text(result!.violations.map((v) => '• ${v.title}').join('\n')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, 'cancel'), child: const Text('Abbrechen')),
            TextButton(onPressed: () => Navigator.pop(context, 'kept'), child: const Text('Trotzdem als entnommen')),
            FilledButton(onPressed: () => Navigator.pop(context, 'release'), child: const Text('Zurückgesetzt')),
          ],
        ),
      );
      if (choice == null || choice == 'cancel' || !mounted) return;
      released = choice == 'release';
    }
    setState(() => _saving = true);
    final before = computeAchievements(ref.read(catchesProvider)).where((a) => a.unlocked).map((a) => a.id).toSet();
    final weight = _manualWeight ?? _estimatedWeight;
    final entry = CatchEntry(
      id: widget.existing?.id ?? newId(),
      speciesId: _speciesId!,
      time: _time,
      lengthCm: _length,
      weightG: weight?.roundToDouble(),
      weightEstimated: _manualWeight == null && weight != null,
      released: released,
      stateCode: _ruleState?.code,
      water: _water,
      latitude: _saveLocation ? _lat : null,
      longitude: _saveLocation ? _lon : null,
      spotId: _spotId,
      bait: _bait.text.trim().isEmpty ? null : _bait.text.trim(),
      method: _method,
      // Felder ohne eigenes Eingabefeld (z. B. aus einem Import) beim Bearbeiten erhalten.
      depthM: widget.existing?.depthM,
      waterTempC: widget.existing?.waterTempC,
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      photos: _photos,
      weather: _weather,
      moonPhase: const Astro().moonPhase(_time),
      ruleStatus: result?.status.name,
      count: _count,
    );
    try {
      await ref.read(appDataProvider.notifier).upsertCatch(entry);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showSnack(context, 'Der Fang konnte nicht gespeichert werden: $e');
      return;
    }
    if (!mounted) return;
    final after = computeAchievements(ref.read(catchesProvider));
    final unlocked = after.where((a) => a.unlocked && !before.contains(a.id)).toList();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (_isNew) {
      final s = findSpecies(_speciesId!);
      await showCelebration(
        context,
        speciesId: _speciesId!,
        title: 'Petri Heil!',
        subtitle: [
          '${s?.name ?? ''}${_count > 1 ? ' × $_count' : ''}',
          if (_length != null) Fmt.cm(_length),
          if (weight != null) Fmt.weight(weight),
          if (released) 'zurückgesetzt 💚',
        ].where((e) => e.isNotEmpty).join(' · '),
      );
    }
    navigator.pop();
    for (final a in unlocked) {
      messenger.showSnackBar(SnackBar(content: Text('${a.emoji} Erfolg freigeschaltet: ${a.title}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = _ruleState;
    final reg = state == null ? null : ref.watch(regulationProvider(state)).value;
    final result = _check(reg);
    final species = _speciesId == null ? null : findSpecies(_speciesId!);
    final spots = ref.watch(spotsProvider);
    final isPro = ref.watch(isProProvider);
    final recentBaits = ref
        .watch(catchesProvider)
        .map((c) => c.bait)
        .whereType<String>()
        .toSet()
        .take(6)
        .toList();
    final baitSuggestions = {...recentBaits, ...?species?.baits}.take(10).toList();
    final maxLen = (species?.maxCm ?? 100).toDouble();
    final allCatches = ref.watch(catchesProvider);
    // „Wie letzter Fang“ nur bei neuen Fängen ohne Vorlage anbieten, solange noch nichts gewählt ist.
    final lastCatch = _isNew && widget.template == null && !_templateApplied && allCatches.isNotEmpty
        ? allCatches.reduce((a, b) => a.time.isAfter(b.time) ? a : b)
        : null;
    final weight = _manualWeight ?? _estimatedWeight;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'Fang eintragen' : 'Fang bearbeiten'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton(
              onPressed: _saving ? null : () => _save(result),
              child: const Text('Speichern'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          if (lastCatch != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ActionChip(
                avatar: const Icon(Icons.content_copy_rounded, size: 18),
                label: Text(
                  'Wie letzter Fang: ${[findSpecies(lastCatch.speciesId)?.name ?? lastCatch.speciesId, if ((lastCatch.bait ?? '').isNotEmpty) lastCatch.bait!].join(' · ')}',
                  overflow: TextOverflow.ellipsis,
                ),
                onPressed: () => _applyTemplate(lastCatch),
              ),
            ),
          // ---------------------------------------------------------- Art
          SectionCard(
            onTap: _chooseSpecies,
            child: Row(
              children: [
                if (_speciesId != null) FishBadge(speciesId: _speciesId!, size: 64) else const _AddBadge(),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(species?.name ?? 'Fischart wählen', style: theme.textTheme.titleLarge),
                      Text(species?.latin ?? 'Tippen zum Auswählen',
                          style: theme.textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic)),
                    ],
                  ),
                ),
                const Icon(Icons.expand_more_rounded),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // ---------------------------------------------------------- Länge & Gewicht
          SectionCard(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: _editLength,
                        borderRadius: BorderRadius.circular(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Länge', style: theme.textTheme.labelLarge),
                            Text(_length == null ? '– cm' : Fmt.cm(_length),
                                style: theme.textTheme.displaySmall?.copyWith(color: theme.colorScheme.primary)),
                          ],
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: _editWeight,
                      borderRadius: BorderRadius.circular(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(_manualWeight == null ? 'Gewicht (geschätzt)' : 'Gewicht', style: theme.textTheme.labelLarge),
                          Text(weight == null ? '–' : '${_manualWeight == null ? '≈ ' : ''}${Fmt.weight(weight)}',
                              style: theme.textTheme.headlineSmall),
                          Text('ändern', style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.primary)),
                        ],
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    IconButton.filledTonal(
                      onPressed: () => setState(() => _length = ((_length ?? 1) - 1).clamp(1, maxLen)),
                      icon: const Icon(Icons.remove_rounded),
                    ),
                    Expanded(
                      child: Slider(
                        value: (_length ?? 0).clamp(0, maxLen),
                        max: maxLen,
                        divisions: maxLen.round(),
                        label: _length == null ? null : Fmt.cm(_length),
                        onChanged: (v) {
                          if (v.round() != _length?.round()) HapticFeedback.selectionClick();
                          setState(() => _length = v.roundToDouble());
                        },
                      ),
                    ),
                    IconButton.filledTonal(
                      onPressed: () => setState(() => _length = ((_length ?? 0) + 1).clamp(1, maxLen)),
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // ---------------------------------------------------------- Regelprüfung
          if (result != null)
            RuleCheckBanner(
              result: result,
              stateLabel: [
                state?.label ?? 'kein Bundesland',
                if (_spot != null && _spot!.rules.isNotEmpty && isPro) '+ ${_spot!.name}',
              ].join(' '),
            ),
          const SizedBox(height: 8),
          SwitchListTile(
            value: _released,
            onChanged: (v) => setState(() => _released = v),
            title: const Text('Zurückgesetzt (Catch & Release)'),
            secondary: Icon(Icons.water_drop_rounded, color: _released ? AppColors.ok : null),
          ),
          ListTile(
            leading: const Icon(Icons.format_list_numbered_rounded),
            title: Text(_count == 1 ? 'Ein Fisch' : '$_count gleiche Fische'),
            subtitle: const Text('Für mehrere ähnliche Fische, z. B. einen Barschschwarm. Länge und Gewicht gelten je Fisch.'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                tooltip: 'Weniger',
                onPressed: _count <= 1 ? null : () => setState(() => _count--),
                icon: const Icon(Icons.remove_circle_outline_rounded),
              ),
              IconButton(
                tooltip: 'Mehr',
                onPressed: _count >= 99 ? null : () => setState(() => _count++),
                icon: const Icon(Icons.add_circle_outline_rounded),
              ),
            ]),
          ),
          // ---------------------------------------------------------- Wann & Wo
          SectionTitle('Wann & wo'),
          SectionCard(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.event_rounded),
                  title: Text(Fmt.dateTime(_time)),
                  trailing: const Icon(Icons.edit_rounded, size: 18),
                  onTap: _pickDateTime,
                ),
                ListTile(
                  leading: const Icon(Icons.water_rounded),
                  title: DropdownButtonHideUnderline(
                    child: DropdownButton<String?>(
                      isExpanded: true,
                      value: spots.any((s) => s.id == _spotId) ? _spotId : null,
                      hint: const Text('Gewässer wählen (optional)'),
                      items: [
                        const DropdownMenuItem(value: null, child: Text('Kein Gewässer')),
                        for (final s in spots)
                          DropdownMenuItem(
                            value: s.id,
                            child: Text(s.rules.isNotEmpty ? '${s.name} · eigene Regeln' : s.name),
                          ),
                      ],
                      onChanged: (v) => setState(() {
                        _spotId = v;
                        final spot = v == null ? null : ref.read(spotMapProvider)[v];
                        if (spot != null) _water = spot.water;
                      }),
                    ),
                  ),
                  trailing: IconButton(
                    tooltip: 'Neues Gewässer',
                    icon: const Icon(Icons.add_location_alt_rounded),
                    onPressed: () async {
                      final id = await SpotEditScreen.open(context, initialLat: _lat, initialLon: _lon, stateCode: _stateCode);
                      if (id != null && mounted) setState(() => _spotId = id);
                    },
                  ),
                ),
                if (state?.hasCoast ?? false)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: SegmentedButton<WaterType>(
                      segments: const [
                        ButtonSegment(value: WaterType.inland, label: Text('Binnen'), icon: Icon(Icons.water_rounded)),
                        ButtonSegment(value: WaterType.coastal, label: Text('Küste'), icon: Icon(Icons.waves_rounded)),
                      ],
                      selected: {_water == WaterType.all ? WaterType.inland : _water},
                      onSelectionChanged: (v) => setState(() => _water = v.first),
                    ),
                  ),
                ListTile(
                  leading: _locating
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                      : Icon(_lat != null ? Icons.my_location_rounded : Icons.location_disabled_rounded),
                  title: Text(_lat != null
                      ? 'Position ${Fmt.number(_lat!, digits: 4)}, ${Fmt.number(_lon!, digits: 4)}'
                      : (_locating ? 'Standort wird bestimmt …' : 'Kein Standort')),
                  subtitle: const Text('Wird nur auf deinem Gerät gespeichert'),
                  trailing: Switch(value: _saveLocation, onChanged: (v) => setState(() => _saveLocation = v)),
                ),
                if (_weather != null)
                  ListTile(
                    leading: const Icon(Icons.cloud_rounded),
                    title: Text([
                      if (_weather!.temperatureC != null) '${Fmt.number(_weather!.temperatureC!)} °C',
                      _weather!.conditionLabel,
                      if (_weather!.pressureHpa != null) '${_weather!.pressureHpa!.round()} hPa ${_weather!.pressureTrendLabel}',
                    ].join(' · ')),
                    subtitle: Text(
                        'Mond: ${Astro.phaseName(const Astro().moonPhase(_time))}${_weather!.windKmh != null ? ' · Wind ${_weather!.windKmh!.round()} km/h' : ''}'),
                  ),
              ],
            ),
          ),
          // ---------------------------------------------------------- Köder & Methode
          SectionTitle('Köder & Methode'),
          TextField(
            controller: _bait,
            decoration: const InputDecoration(prefixIcon: Icon(Icons.set_meal_rounded), hintText: 'Köder, z. B. Gummifisch 12 cm'),
            textCapitalization: TextCapitalization.sentences,
          ),
          if (baitSuggestions.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final b in baitSuggestions)
                  ActionChip(label: Text(b), onPressed: () => setState(() => _bait.text = b)),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final m in fishingMethods)
                ChoiceChip(
                  label: Text(m),
                  selected: _method == m,
                  onSelected: (v) => setState(() => _method = v ? m : null),
                ),
            ],
          ),
          // ---------------------------------------------------------- Fotos
          SectionTitle('Fotos'),
          SizedBox(
            height: 96,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final p in _photos)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: PhotoImage(p, width: 96, height: 96),
                        ),
                        Positioned(
                          right: 2,
                          top: 2,
                          child: IconButton.filled(
                            iconSize: 16,
                            visualDensity: VisualDensity.compact,
                            onPressed: () => setState(() => _photos = [..._photos]..remove(p)),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ),
                      ],
                    ),
                  ),
                _PhotoButton(icon: Icons.photo_camera_rounded, label: 'Kamera', onTap: () => _addPhoto(ImageSource.camera)),
                const SizedBox(width: 8),
                _PhotoButton(icon: Icons.photo_library_rounded, label: 'Galerie', onTap: () => _addPhoto(ImageSource.gallery)),
              ],
            ),
          ),
          SectionTitle('Notizen'),
          TextField(
            controller: _notes,
            maxLines: 4,
            minLines: 2,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Tiefe, Stelle, Montage, Wassertrübung …'),
          ),
        ],
      ),
    );
  }
}

class _AddBadge extends StatelessWidget {
  const _AddBadge();
  @override
  Widget build(BuildContext context) => Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(shape: BoxShape.circle, color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12)),
        child: Icon(Icons.phishing_rounded, color: Theme.of(context).colorScheme.primary, size: 30),
      );
}

class _PhotoButton extends StatelessWidget {
  const _PhotoButton({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 96,
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [Icon(icon), const SizedBox(height: 4), Text(label, style: Theme.of(context).textTheme.labelMedium)],
            ),
          ),
        ),
      );
}
