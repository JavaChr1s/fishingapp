import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_info.dart';
import '../core/theme.dart';
import '../models/federal_state.dart';
import '../state/providers.dart';
import '../widgets/common.dart';
import 'spot_edit_screen.dart';

class SpotsScreen extends ConsumerWidget {
  const SpotsScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SpotsScreen()));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final spots = [...ref.watch(spotsProvider)]..sort((a, b) => (b.favorite ? 1 : 0).compareTo(a.favorite ? 1 : 0));
    final catches = ref.watch(catchesProvider);
    final theme = Theme.of(context);
    final isPro = ref.watch(isProProvider);
    final full = !AppInfo.canAddSpot(isPro: isPro, count: spots.length);
    return Scaffold(
      appBar: AppBar(title: const Text('Gewässer')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'spot-add',
        onPressed: () => SpotEditScreen.open(context),
        icon: const Icon(Icons.add_location_alt_rounded),
        label: const Text('Gewässer'),
      ),
      body: spots.isEmpty
          ? EmptyState(
              icon: Icons.water_rounded,
              title: 'Deine Gewässer',
              text: 'Leg deine Seen, Flüsse und Kanäle an – mit Erlaubnisschein und eigenen Regeln aus der Gewässerordnung. '
                  'Alles bleibt privat auf deinem Gerät.',
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
              itemCount: spots.length + (isPro ? 0 : 1),
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                if (i == spots.length) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                    child: Text(
                      full
                          ? '${spots.length} von ${AppInfo.freeSpotLimit} Gewässern gespeichert. '
                              'Mit Pro legst du beliebig viele an.'
                          : '${spots.length} von ${AppInfo.freeSpotLimit} Gewässern in der Gratis-Version gespeichert.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  );
                }
                final s = spots[i];
                final count = catches.where((c) => c.spotId == s.id).length;
                return SectionCard(
                  onTap: () => SpotEditScreen.open(context, existing: s),
                  child: Row(children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: AppColors.teal.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
                      child: Icon(s.favorite ? Icons.star_rounded : Icons.water_rounded, color: s.favorite ? AppColors.sun : AppColors.teal),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s.name, style: theme.textTheme.titleMedium),
                        Text(
                          [
                            if (FederalState.fromCode(s.stateCode) != null) FederalState.fromCode(s.stateCode)!.label,
                            '$count ${count == 1 ? 'Fang' : 'Fänge'}',
                            if (s.rules.isNotEmpty) '${s.rules.length} eigene Regeln',
                          ].join(' · '),
                          style: theme.textTheme.bodySmall,
                        ),
                      ]),
                    ),
                    const Icon(Icons.chevron_right_rounded),
                  ]),
                );
              },
            ),
    );
  }
}
