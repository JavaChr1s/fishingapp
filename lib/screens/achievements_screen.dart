import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../services/statistics.dart';
import '../state/providers.dart';

class AchievementsScreen extends ConsumerWidget {
  const AchievementsScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AchievementsScreen()));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = computeAchievements(ref.watch(catchesProvider));
    final done = list.where((a) => a.unlocked).length;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Erfolge')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(gradient: AppColors.heroGradient, borderRadius: BorderRadius.circular(24)),
            child: Row(children: [
              const Text('🏆', style: TextStyle(fontSize: 44)),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('$done von ${list.length}', style: theme.textTheme.headlineSmall?.copyWith(color: Colors.white)),
                  const Text('Erfolge freigeschaltet', style: TextStyle(color: Colors.white70)),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: done / list.length,
                      minHeight: 8,
                      color: AppColors.sun,
                      backgroundColor: Colors.white24,
                    ),
                  ),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.05,
            children: [for (final a in list) _AchievementCard(a: a)],
          ),
        ],
      ),
    );
  }
}

class _AchievementCard extends StatelessWidget {
  const _AchievementCard({required this.a});
  final Achievement a;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Opacity(
              opacity: a.unlocked ? 1 : 0.35,
              child: Text(a.emoji, style: const TextStyle(fontSize: 38)),
            ),
            const SizedBox(height: 6),
            Text(a.title, textAlign: TextAlign.center, style: theme.textTheme.titleSmall),
            Text(a.description,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            const Spacer(),
            if (a.unlocked)
              const Icon(Icons.verified_rounded, color: AppColors.ok)
            else ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(value: a.ratio, minHeight: 6, color: AppColors.teal),
              ),
              const SizedBox(height: 4),
              Text('${a.progress.clamp(0, a.target)} / ${a.target}', style: theme.textTheme.labelSmall),
            ],
          ],
        ),
      ),
    );
  }
}
