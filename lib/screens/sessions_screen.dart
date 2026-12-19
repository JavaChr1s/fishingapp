import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../models/fishing_session.dart';
import '../models/spot.dart';
import '../services/location_service.dart';
import '../services/session_stats.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'catch_edit_screen.dart';
import 'catches_screen.dart';
import 'success_profile_screen.dart';

/// Start und Ende eines Angeltags.
class SessionActions {
  const SessionActions._();

  /// Startet einen Angeltag am nächstgelegenen Gewässer (bis 1,5 km) und merkt sich das Wetter.
  static Future<FishingSession?> start(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(appDataProvider.notifier);
    final running = ref.read(runningSessionProvider);
    if (running != null) return running;
    final now = ref.read(clockProvider)();
    final settings = ref.read(settingsProvider);
    final loc = settings.useLocation ? await ref.read(locationProvider.notifier).fresh(maxAge: const Duration(minutes: 2)) : null;
    if (!context.mounted) return null;
    final startedMeanwhile = ref.read(runningSessionProvider);
    if (startedMeanwhile != null) return startedMeanwhile;
    final spot = loc == null ? null : nearestSpot(ref.read(spotsProvider), loc.point.latitude, loc.point.longitude);
    var session = FishingSession(
      id: newId(),
      start: now,
      spotId: spot?.id,
      latitude: loc?.point.latitude,
      longitude: loc?.point.longitude,
    );
    await notifier.upsertSession(session);
    // Wetter im Hintergrund nachtragen, der Start soll nicht aufs Netz warten.
    unawaited(() async {
      try {
        final GeoPoint p = loc?.point ?? ref.read(effectivePointProvider);
        final w = await ref.read(weatherServiceProvider).current(p.latitude, p.longitude, now: now);
        final current = ref.read(sessionsProvider).where((s) => s.id == session.id).firstOrNull;
        if (current != null) await notifier.upsertSession(current.copyWith(weather: w));
      } catch (_) {
        // offline: Angeltag ohne Wetter
      }
    }());
    return session;
  }

  static Future<void> end(BuildContext context, WidgetRef ref, FishingSession session) async {
    final now = ref.read(clockProvider)();
    final ended = session.copyWith(end: now.isBefore(session.start) ? session.start : now);
    await ref.read(appDataProvider.notifier).upsertSession(ended);
    if (!context.mounted) return;
    final summary = SessionSummary(ended, ref.read(catchesProvider), now);
    final spot = ended.spotId == null ? null : ref.read(spotMapProvider)[ended.spotId];
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(summary.fish == 0 ? Icons.sentiment_neutral_rounded : Icons.emoji_events_rounded,
            size: 40, color: summary.fish == 0 ? AppColors.caution : AppColors.ok),
        title: Text(summary.fish == 0 ? 'Schneidertag' : 'Petri Heil!'),
        content: Text([
          '${formatDuration(summary.duration)} am Wasser${spot != null ? ' · ${spot.name}' : ''}',
          if (summary.fish > 0)
            '${summary.fish} ${summary.fish == 1 ? 'Fisch' : 'Fische'} · ${Fmt.number(summary.fishPerHour)} pro Stunde'
          else
            'Kein Fisch heute. Der Tag zählt trotzdem: Gerade Tage ohne Fang machen dein Erfolgsprofil ehrlich.',
        ].join('\n')),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fertig'))],
      ),
    );
  }
}

/// Nächstes Gewässer mit Koordinaten im Umkreis von [maxKm].
Spot? nearestSpot(List<Spot> spots, double lat, double lon, {double maxKm = 1.5}) {
  Spot? best;
  var bestD = maxKm;
  for (final s in spots) {
    if (!s.hasLocation) continue;
    const k = 111.32;
    final dx = (s.longitude! - lon) * k * 0.64; // cos(50°) ≈ 0,64 für Deutschland
    final dy = (s.latitude! - lat) * k;
    final d2 = dx * dx + dy * dy;
    if (d2 < bestD * bestD) {
      bestD = _sqrt(d2);
      best = s;
    }
  }
  return best;
}

double _sqrt(double v) {
  if (v <= 0) return 0;
  var x = v;
  for (var i = 0; i < 30; i++) {
    x = 0.5 * (x + v / x);
  }
  return x;
}

String formatDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes % 60;
  if (h == 0) return '$m Min.';
  return '$h:${m.toString().padLeft(2, '0')} h';
}

/// Karte auf dem Startbildschirm: Angeltag starten bzw. laufenden Angeltag zeigen.
class SessionCard extends ConsumerStatefulWidget {
  const SessionCard({super.key});

  @override
  ConsumerState<SessionCard> createState() => _SessionCardState();
}

class _SessionCardState extends ConsumerState<SessionCard> {
  Timer? _tick;

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final running = ref.watch(runningSessionProvider);
    if (running == null) {
      _tick?.cancel();
      _tick = null;
      return SectionCard(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        onTap: () => SessionActions.start(context, ref),
        child: Row(children: [
          const Icon(Icons.play_circle_fill_rounded, color: AppColors.teal, size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Angeltag starten', style: theme.textTheme.titleMedium),
              Text('Erfasst deine Zeit am Wasser. Auch Tage ohne Fang zählen für dein Erfolgsprofil.',
                  style: theme.textTheme.bodySmall),
            ]),
          ),
          IconButton(
            tooltip: 'Alle Angeltage',
            icon: const Icon(Icons.history_rounded),
            onPressed: () => SessionsScreen.open(context),
          ),
        ]),
      );
    }
    _tick ??= Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
    final now = ref.watch(clockProvider)();
    final summary = SessionSummary(running, ref.watch(catchesProvider), now);
    final spot = running.spotId == null ? null : ref.watch(spotMapProvider)[running.spotId];
    return SectionCard(
      color: AppColors.teal.withValues(alpha: 0.14),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.timer_rounded, color: AppColors.teal),
          const SizedBox(width: 8),
          Expanded(
            child: Text('Am Wasser seit ${formatDuration(summary.duration)}', style: theme.textTheme.titleMedium),
          ),
          Text('${summary.fish} ${summary.fish == 1 ? 'Fisch' : 'Fische'}',
              style: theme.textTheme.titleMedium?.copyWith(color: AppColors.teal)),
        ]),
        const SizedBox(height: 2),
        Text(
          [
            'seit ${Fmt.time(running.start)} Uhr',
            if (spot != null) spot.name,
            if (running.weather?.pressureTrend3h != null) 'Luftdruck ${running.weather!.pressureTrendLabel}',
          ].join(' · '),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: () => CatchEditScreen.open(context),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Fang'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => SessionActions.end(context, ref, running),
              icon: const Icon(Icons.stop_rounded),
              label: const Text('Beenden'),
            ),
          ),
        ]),
      ]),
    );
  }
}

/// Liste aller Angeltage, mit Nachtragen, Bearbeiten und Löschen.
class SessionsScreen extends ConsumerWidget {
  const SessionsScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SessionsScreen()));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final sessions = ref.watch(sessionsProvider);
    final catches = ref.watch(catchesProvider);
    final spots = ref.watch(spotMapProvider);
    final now = ref.watch(clockProvider)();
    final profile = SuccessProfile(sessions: sessions, catches: catches, now: now);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Angeltage'),
        actions: [
          IconButton(
            tooltip: 'Erfolgsprofil',
            icon: const Icon(Icons.auto_graph_rounded),
            onPressed: () => SuccessProfileScreen.open(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add-session',
        onPressed: () => editSession(context, ref),
        icon: const Icon(Icons.more_time_rounded),
        label: const Text('Nachtragen'),
      ),
      body: sessions.isEmpty
          ? const EmptyState(
              icon: Icons.timer_outlined,
              title: 'Noch keine Angeltage',
              text: 'Starte auf dem Startbildschirm einen Angeltag, wenn du ans Wasser gehst, '
                  'oder trag einen vergangenen nach. So zählen auch Tage ohne Fang.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
              children: [
                SessionTotals(profile: profile),
                const SizedBox(height: 12),
                for (final s in profile.summaries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SectionCard(
                      padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
                      onTap: () => _showDay(context, s),
                      child: Row(children: [
                        Icon(
                          s.session.isRunning
                              ? Icons.timer_rounded
                              : (s.isSkunk ? Icons.sentiment_neutral_rounded : Icons.phishing_rounded),
                          color: s.session.isRunning ? AppColors.teal : (s.isSkunk ? AppColors.caution : AppColors.petrol),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(
                              '${Fmt.weekdayShort(s.session.start)}, ${Fmt.date(s.session.start)}',
                              style: theme.textTheme.titleSmall,
                            ),
                            Text(
                              [
                                '${Fmt.time(s.session.start)}–${s.session.isRunning ? 'läuft' : Fmt.time(s.session.end)}',
                                formatDuration(s.duration),
                                if (spots[s.session.spotId] != null) spots[s.session.spotId]!.name,
                              ].join(' · '),
                              style: theme.textTheme.bodySmall,
                            ),
                          ]),
                        ),
                        Text(
                          s.isSkunk ? 'Schneider' : '${s.fish} ${s.fish == 1 ? 'Fisch' : 'Fische'}',
                          style: theme.textTheme.titleSmall?.copyWith(color: s.isSkunk ? AppColors.caution : AppColors.teal),
                        ),
                        PopupMenuButton<String>(
                          onSelected: (v) async {
                            if (v == 'edit') await editSession(context, ref, existing: s.session);
                            if (v == 'delete') await ref.read(appDataProvider.notifier).deleteSession(s.session.id);
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('Bearbeiten')),
                            PopupMenuItem(value: 'delete', child: Text('Löschen (Fänge bleiben)')),
                          ],
                        ),
                      ]),
                    ),
                  ),
              ],
            ),
    );
  }

  void _showDay(BuildContext context, SessionSummary s) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.5,
        builder: (ctx, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Text('${Fmt.date(s.session.start)} · ${formatDuration(s.duration)}',
                style: Theme.of(ctx).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (s.catches.isEmpty) const Text('An diesem Angeltag wurde nichts gefangen.'),
            for (final c in s.catches)
              Padding(padding: const EdgeInsets.only(bottom: 8), child: CatchCard(entry: c)),
          ],
        ),
      ),
    );
  }
}

/// Kennzahlen über alle Angeltage.
class SessionTotals extends StatelessWidget {
  const SessionTotals({super.key, required this.profile});
  final SuccessProfile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget tile(String value, String label) => Expanded(
          child: Column(children: [
            Text(value, style: theme.textTheme.titleLarge?.copyWith(color: theme.colorScheme.primary)),
            Text(label, style: theme.textTheme.bodySmall, textAlign: TextAlign.center),
          ]),
        );
    return SectionCard(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      child: Row(children: [
        tile('${profile.sessionCount}', 'Angeltage'),
        tile(Fmt.number(profile.totalHours, digits: 0), 'Stunden'),
        tile(Fmt.number(profile.fishPerHour), 'Fische/Std.'),
        tile('${profile.skunkDays}', 'Schneidertage'),
      ]),
    );
  }
}

/// Angeltag nachtragen oder bearbeiten.
Future<void> editSession(BuildContext context, WidgetRef ref, {FishingSession? existing}) async {
  final now = ref.read(clockProvider)();
  var start = existing?.start ?? DateTime(now.year, now.month, now.day, 6);
  var end = existing?.end ?? (existing == null ? DateTime(now.year, now.month, now.day, 9) : null);
  var spotId = existing?.spotId;
  final spots = ref.read(spotsProvider);

  Future<DateTime?> pick(BuildContext ctx, DateTime initial) async {
    final d = await showDatePicker(
      context: ctx,
      initialDate: initial,
      firstDate: DateTime(1990),
      lastDate: now.add(const Duration(days: 1)),
    );
    if (d == null || !ctx.mounted) return null;
    final t = await showTimePicker(context: ctx, initialTime: TimeOfDay.fromDateTime(initial));
    if (t == null) return null;
    return DateTime(d.year, d.month, d.day, t.hour, t.minute);
  }

  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(existing == null ? 'Angeltag nachtragen' : 'Angeltag bearbeiten'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.play_arrow_rounded),
            title: const Text('Beginn'),
            subtitle: Text(Fmt.dateTime(start)),
            onTap: () async {
              final v = await pick(ctx, start);
              if (v != null) {
                setState(() {
                  final len = (end ?? v).difference(start);
                  start = v;
                  if (end != null && !end!.isAfter(start)) end = start.add(len.isNegative ? const Duration(hours: 2) : len);
                });
              }
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.stop_rounded),
            title: const Text('Ende'),
            subtitle: Text(end == null ? 'läuft noch' : Fmt.dateTime(end!)),
            onTap: () async {
              final v = await pick(ctx, end ?? now);
              if (v != null) setState(() => end = v);
            },
          ),
          DropdownButtonFormField<String?>(
            initialValue: spots.any((s) => s.id == spotId) ? spotId : null,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Gewässer'),
            items: [
              const DropdownMenuItem(value: null, child: Text('Kein Gewässer')),
              for (final s in spots) DropdownMenuItem(value: s.id, child: Text(s.name)),
            ],
            onChanged: (v) => setState(() => spotId = v),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
          FilledButton(
            onPressed: end != null && !end!.isAfter(start) ? null : () => Navigator.pop(ctx, true),
            child: const Text('Speichern'),
          ),
        ],
      ),
    ),
  );
  if (ok != true) return;
  final notifier = ref.read(appDataProvider.notifier);
  if (existing == null) {
    final s = FishingSession(id: newId(), start: start, end: end, spotId: spotId);
    await notifier.upsertSession(s);
    // Wetter zum Beginn nachladen (Bright Sky liefert auch vergangene Tage).
    try {
      final spot = spotId == null ? null : ref.read(spotMapProvider)[spotId];
      final p = spot != null && spot.hasLocation
          ? (spot.latitude!, spot.longitude!)
          : (ref.read(effectivePointProvider).latitude, ref.read(effectivePointProvider).longitude);
      final w = await ref.read(weatherServiceProvider).current(p.$1, p.$2, now: start);
      await notifier.upsertSession(s.copyWith(weather: w));
    } catch (_) {}
  } else {
    await notifier.upsertSession(FishingSession(
      id: existing.id,
      start: start,
      end: end,
      spotId: spotId,
      latitude: existing.latitude,
      longitude: existing.longitude,
      weather: existing.start == start ? existing.weather : null,
      notes: existing.notes,
    ));
  }
}
