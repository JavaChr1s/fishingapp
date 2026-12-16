import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_info.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../data/rigs_catalog.dart';
import '../services/statistics.dart';
import '../state/providers.dart';
import 'achievements_screen.dart';
import 'documents_screen.dart';
import 'forecast_screen.dart';
import 'lexikon_screen.dart';
import 'paywall_screen.dart';
import 'ponds_screen.dart';
import 'rigs_screen.dart';
import 'settings_screen.dart';
import 'spots_screen.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final premium = ref.watch(premiumProvider);
    final catches = ref.watch(catchesProvider);
    final spots = ref.watch(spotsProvider);
    final docs = ref.watch(documentsProvider);
    final now = ref.watch(clockProvider)();
    final achievements = computeAchievements(catches);
    final docWarn = docs.where((d) => d.isExpired(now) || d.expiresSoon(now)).length;
    final theme = Theme.of(context);

    final tiles = [
      _TileData(Icons.water_rounded, 'Gewässer',
          premium.isPro ? '${spots.length} gespeichert' : '${spots.length} von ${AppInfo.freeSpotLimit} gespeichert', AppColors.teal, () => SpotsScreen.open(context)),
      _TileData(Icons.badge_rounded, 'Dokumente', docWarn > 0 ? '$docWarn läuft ab' : 'Schein & Karten', docWarn > 0 ? AppColors.danger : AppColors.petrol,
          () => DocumentsScreen.open(context), pro: true),
      _TileData(Icons.auto_graph_rounded, 'Beißprognose', '7 Tage & Luftdruck', AppColors.coral, () => ForecastScreen.open(context)),
      _TileData(Icons.menu_book_rounded, 'Fischlexikon', 'Arten & Köder', AppColors.lagoon, () => LexikonScreen.open(context)),
      _TileData(Icons.set_meal_rounded, 'Forellenhöfe', 'Angelteiche in der Nähe', AppColors.coral, () => PondsScreen.open(context)),
      _TileData(Icons.account_tree_rounded, 'Montagen', '${rigCatalog.length} Bauanleitungen', AppColors.petrol, () => RigsScreen.open(context)),
      _TileData(Icons.emoji_events_rounded, 'Erfolge',
          '${achievements.where((a) => a.unlocked).length}/${achievements.length}', AppColors.sun, () => AchievementsScreen.open(context)),
      _TileData(Icons.settings_rounded, 'Einstellungen', 'Export & Backup', Colors.blueGrey, () => SettingsScreen.open(context)),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Mehr')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: () => PaywallScreen.open(context),
            child: Ink(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: premium.isPro ? AppColors.heroGradient : AppColors.proGradient,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: Colors.white24,
                  child: Text(
                    (settings.anglerName?.isNotEmpty == true ? settings.anglerName![0] : '🎣').toUpperCase(),
                    style: const TextStyle(fontSize: 24, color: Colors.white, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(settings.anglerName?.isNotEmpty == true ? settings.anglerName! : 'Petri Heil!',
                        style: theme.textTheme.titleLarge?.copyWith(color: Colors.white)),
                    Text(
                      premium.isPro
                          ? '${AppInfo.name} Pro${premium.expiresAt != null ? ' · bis ${Fmt.date(premium.expiresAt!)}' : ' · lebenslang'}'
                          : 'Jetzt Pro werden – ${ProProducts.trialDays} Tage gratis',
                      style: const TextStyle(color: Colors.white),
                    ),
                    Text('${catches.length} Fänge im Fangbuch', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  ]),
                ),
                Icon(premium.isPro ? Icons.workspace_premium_rounded : Icons.chevron_right_rounded, color: Colors.white),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          GridView(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              // Kachelhöhe folgt der Schriftgröße, damit nichts abgeschnitten wird.
              mainAxisExtent: 84 + MediaQuery.textScalerOf(context).scale(40),
            ),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (final t in tiles)
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: t.onTap,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(color: t.color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(14)),
                              child: Icon(t.icon, color: t.color),
                            ),
                            const Spacer(),
                            if (t.pro && !premium.isPro)
                              Icon(Icons.lock_rounded, size: 16, color: theme.colorScheme.onSurfaceVariant),
                          ]),
                          const Spacer(),
                          Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium),
                          Text(t.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Kein Tracking, keine Werbung. Deine Fänge und Hotspots gehören dir und bleiben auf deinem Gerät oder in deiner eigenen Cloud.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _TileData {
  const _TileData(this.icon, this.title, this.subtitle, this.color, this.onTap, {this.pro = false});
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;
  final bool pro;
}
