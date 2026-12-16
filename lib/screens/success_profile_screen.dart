import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_info.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../services/session_stats.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'sessions_screen.dart';

/// Persönliches Erfolgsprofil: Wann und unter welchen Bedingungen fängst du an einem Gewässer am besten?
class SuccessProfileScreen extends ConsumerStatefulWidget {
  const SuccessProfileScreen({super.key, this.spotId});
  final String? spotId;

  static Future<void> open(BuildContext context, {String? spotId}) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => SuccessProfileScreen(spotId: spotId)));

  @override
  ConsumerState<SuccessProfileScreen> createState() => _SuccessProfileScreenState();
}

class _SuccessProfileScreenState extends ConsumerState<SuccessProfileScreen> {
  late String? _spotId = widget.spotId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final spots = ref.watch(spotsProvider);
    final sessions = ref.watch(sessionsProvider);
    final profile = SuccessProfile(
      sessions: sessions,
      catches: ref.watch(catchesProvider),
      now: ref.watch(clockProvider)(),
      spotId: _spotId,
    );
    final usedSpots = {for (final s in sessions) s.spotId}.whereType<String>().toSet();
    final temp = profile.temperatureRange();

    return Scaffold(
      appBar: AppBar(title: const Text('Erfolgsprofil')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          DropdownButtonFormField<String?>(
            initialValue: spots.any((s) => s.id == _spotId) ? _spotId : null,
            isExpanded: true,
            decoration: const InputDecoration(prefixIcon: Icon(Icons.water_rounded), labelText: 'Gewässer'),
            items: [
              const DropdownMenuItem(value: null, child: Text('Alle Gewässer')),
              for (final s in spots.where((s) => usedSpots.contains(s.id) || s.id == _spotId))
                DropdownMenuItem(value: s.id, child: Text(s.name)),
            ],
            onChanged: (v) => setState(() => _spotId = v),
          ),
          const SizedBox(height: 12),
          ProGate(
            feature: ProFeature.successProfile,
            height: 300,
            preview: const _Preview(),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SessionTotals(profile: profile),
              const SizedBox(height: 12),
              if (!profile.enoughData)
                SectionCard(
                  color: AppColors.caution.withValues(alpha: 0.12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Noch zu wenig Angeltage', style: theme.textTheme.titleSmall),
                    const SizedBox(height: 4),
                    Text(
                      'Für verlässliche Muster brauchst du mindestens ${SuccessProfile.minSessions} Angeltage '
                      'und ${SuccessProfile.minHours.round()} Stunden am Wasser'
                      '${_spotId == null ? '' : ' an diesem Gewässer'}. '
                      'Bisher: ${profile.sessionCount} Angeltage, ${Fmt.number(profile.totalHours)} Stunden. '
                      'Starte beim nächsten Mal auf dem Startbildschirm einen Angeltag, oder trag vergangene nach.',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => SessionsScreen.open(context),
                      icon: const Icon(Icons.more_time_rounded),
                      label: const Text('Angeltage ansehen'),
                    ),
                  ]),
                )
              else ...[
                SectionTitle('Dein Muster', padding: const EdgeInsets.fromLTRB(4, 4, 4, 8)),
                SectionCard(
                  child: profile.highlights().isEmpty
                      ? Text('Noch kein deutliches Muster: Du fängst unter allen Bedingungen ähnlich gut.',
                          style: theme.textTheme.bodyMedium)
                      : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          for (final h in profile.highlights())
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                const Icon(Icons.auto_awesome_rounded, color: AppColors.sun, size: 20),
                                const SizedBox(width: 10),
                                Expanded(child: Text(h, style: theme.textTheme.bodyMedium)),
                              ]),
                            ),
                        ]),
                ),
              ],
              for (final f in profile.factors) ...[
                const SizedBox(height: 10),
                _FactorCard(factor: f, average: profile.fishPerHour),
              ],
              const SizedBox(height: 10),
              _ListCard(
                title: 'Fängigste Köder',
                entries: [for (final e in profile.catchStats.byBait().take(5)) (e.key, '${e.count}')],
              ),
              const SizedBox(height: 10),
              _ListCard(
                title: 'Wind beim Fang',
                entries: [for (final e in profile.byWind().take(4)) (e.key, '${e.count}')],
              ),
              if (temp != null) ...[
                const SizedBox(height: 10),
                SectionCard(
                  child: Row(children: [
                    const Icon(Icons.thermostat_rounded, color: AppColors.coral),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Die Hälfte deiner Fische hast du bei ${Fmt.number(temp.$1, digits: 0)} '
                        'bis ${Fmt.number(temp.$2, digits: 0)} °C Lufttemperatur gefangen.',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ]),
                ),
              ],
              const SizedBox(height: 12),
              Text(
                'Die Fangrate ist Fische pro Stunde am Wasser. Sie wird nur aus deinen Angeltagen berechnet, '
                'komplett auf deinem Gerät. Köder, Wind und Temperatur stammen aus allen eingetragenen Fängen.',
                style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}

class _FactorCard extends StatelessWidget {
  const _FactorCard({required this.factor, required this.average});
  final ProfileFactor factor;
  final double average;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final best = factor.best();
    final maxRate = factor.buckets.fold<double>(0, (m, b) => b.hours >= 1 && b.rate > m ? b.rate : m);
    return SectionCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(factor.title, style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        for (final b in factor.buckets)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              SizedBox(
                width: 132,
                child: Text(b.label,
                    style: theme.textTheme.bodySmall?.copyWith(fontWeight: identical(b, best) ? FontWeight.w800 : null),
                    overflow: TextOverflow.ellipsis),
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: b.hours < 1 || maxRate == 0 ? 0 : b.rate / maxRate,
                    minHeight: 10,
                    backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.1),
                    color: identical(b, best) ? AppColors.sun : AppColors.teal,
                  ),
                ),
              ),
              SizedBox(
                width: 86,
                child: Text(
                  b.hours < 1 ? 'zu wenig' : '${Fmt.number(b.rate)}/h · ${Fmt.number(b.hours, digits: 0)} h',
                  textAlign: TextAlign.right,
                  style: theme.textTheme.labelSmall,
                ),
              ),
            ]),
          ),
      ]),
    );
  }
}

class _ListCard extends StatelessWidget {
  const _ListCard({required this.title, required this.entries});
  final String title;
  final List<(String, String)> entries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SectionCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: theme.textTheme.titleSmall),
        const SizedBox(height: 6),
        if (entries.isEmpty)
          Text('Noch keine Daten.', style: theme.textTheme.bodySmall)
        else
          for (final (k, v) in entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Expanded(child: Text(k, overflow: TextOverflow.ellipsis)),
                Text(v, style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
            ),
      ]),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Morgens (4–8 Uhr) fängst du hier 1,4 Fische pro Stunde, 2-mal so viel wie im Schnitt.'),
          SizedBox(height: 8),
          Text('Bei fallendem Luftdruck fängst du 0,9 Fische pro Stunde, 45 % mehr als im Schnitt.'),
        ]),
      );
}
