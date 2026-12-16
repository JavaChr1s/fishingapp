import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_info.dart';
import '../core/theme.dart';
import '../models/federal_state.dart';
import '../state/providers.dart';
import '../widgets/fish_icon.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pages = PageController();
  int _page = 0;
  FederalState? _state;
  bool _accepted = false;
  bool _detecting = false;

  Future<void> _detect() async {
    setState(() => _detecting = true);
    final loc = await ref.read(locationServiceProvider).locate();
    if (!mounted) return;
    setState(() {
      _detecting = false;
      if (loc?.state != null) _state = loc!.state;
    });
    if (loc?.state == null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bundesland nicht erkannt – bitte auswählen.')),
      );
    }
  }

  Future<void> _finish() async {
    await ref.read(appDataProvider.notifier).updateSettings((s) => s.copyWith(
          homeStateCode: _state!.code,
          onboardingDone: true,
          disclaimerAccepted: true,
        ));
    if (mounted) await ref.read(notificationServiceProvider).requestPermission();
  }

  void _next() => _pages.nextPage(duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.heroGradient),
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: PageView(
                  controller: _pages,
                  physics: const NeverScrollableScrollPhysics(),
                  onPageChanged: (i) => setState(() => _page = i),
                  children: [
                    _ScrollPage(child: _welcome(theme)),
                    _statePicker(theme),
                    _ScrollPage(child: _disclaimer(theme)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: Row(
                  children: [
                    for (var i = 0; i < 3; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.only(right: 6),
                        width: _page == i ? 26 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: _page == i ? 1 : 0.4),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    const Spacer(),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.petrol),
                      onPressed: switch (_page) {
                        0 => _next,
                        1 => _state == null ? null : _next,
                        _ => _accepted ? _finish : null,
                      },
                      child: Text(_page == 2 ? 'Los geht’s' : 'Weiter'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _welcome(ThemeData theme) {
    const white = TextStyle(color: Colors.white);
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Row(
            children: [
              FishIcon(speciesId: 'hecht', size: 54),
              SizedBox(width: 8),
              FishIcon(speciesId: 'barsch', size: 40),
            ],
          ),
          const SizedBox(height: 28),
          Text(AppInfo.name, style: theme.textTheme.displaySmall?.merge(white)),
          const SizedBox(height: 6),
          Text(AppInfo.tagline, style: theme.textTheme.titleLarge?.merge(white.copyWith(fontWeight: FontWeight.w500))),
          const SizedBox(height: 28),
          for (final (icon, text) in [
            (Icons.gavel_rounded, 'Schonzeiten & Mindestmaße aller 16 Bundesländer'),
            (Icons.notifications_active_rounded, 'Warnung beim Eintragen, wenn ein Fisch zurück muss'),
            (Icons.auto_graph_rounded, 'Wetter, Luftdruck & Mond werden automatisch notiert'),
            (Icons.lock_rounded, 'Privat: deine Spots bleiben auf deinem Gerät'),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
                    child: Icon(icon, color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 14),
                  Expanded(child: Text(text, style: theme.textTheme.bodyLarge?.merge(white))),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _statePicker(ThemeData theme) {
    const white = TextStyle(color: Colors.white);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Wo angelst du meistens?', style: theme.textTheme.headlineSmall?.merge(white)),
          const SizedBox(height: 6),
          Text('Dein Heimat-Bundesland bestimmt die Schonzeiten und Mindestmaße. Du kannst es jederzeit ändern.',
              style: theme.textTheme.bodyMedium?.merge(white.copyWith(color: Colors.white70))),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
            onPressed: _detecting ? null : _detect,
            icon: _detecting
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.my_location_rounded),
            label: const Text('Per Standort erkennen'),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: GridView.count(
              crossAxisCount: 2,
              childAspectRatio: 3.2,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              children: [
                for (final s in FederalState.values)
                  Material(
                    color: _state == s ? Colors.white : Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setState(() => _state = s),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          children: [
                            Text(s.code,
                                style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    color: _state == s ? AppColors.petrol : Colors.white70)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(s.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: _state == s ? AppColors.deep : Colors.white)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _disclaimer(ThemeData theme) {
    const white = TextStyle(color: Colors.white);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.verified_user_rounded, color: Colors.white, size: 48),
          const SizedBox(height: 16),
          Text('Wichtig zu den Regeln', style: theme.textTheme.headlineSmall?.merge(white)),
          const SizedBox(height: 12),
          Text(
            'Die Schonzeiten und Mindestmaße stammen aus den Landesfischereiverordnungen und werden mit '
            'Quelle und Prüfdatum angezeigt. Trotz sorgfältiger Pflege gilt: Angaben ohne Gewähr. '
            'Maßgeblich sind die aktuelle Verordnung sowie die Gewässer- und Vereinsordnung vor Ort, '
            'die strenger sein können.',
            style: theme.textTheme.bodyLarge?.merge(white),
          ),
          const SizedBox(height: 12),
          Text(
            'Deine Fänge und Spots werden auf deinem Gerät gespeichert, nicht bei uns. Nur wenn du es '
            'einschaltest, gleicht Fangfuchs sie über deine eigene iCloud bzw. dein Google Drive ab. Für Wetterdaten wird der '
            'ungefähre Standort an den Deutschen Wetterdienst (über Bright Sky) übermittelt.',
            style: theme.textTheme.bodyMedium?.merge(white.copyWith(color: Colors.white70)),
          ),
          const SizedBox(height: 20),
          Material(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
            child: CheckboxListTile(
              value: _accepted,
              onChanged: (v) => setState(() => _accepted = v ?? false),
              checkColor: AppColors.petrol,
              activeColor: Colors.white,
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text('Verstanden – ich prüfe im Zweifel die Verordnung.', style: white),
            ),
          ),
        ],
      ),
    );
  }
}

/// Seite, die zentriert ist, auf kleinen Displays bzw. bei großer Schrift aber scrollt.
class _ScrollPage extends StatelessWidget {
  const _ScrollPage({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) => SingleChildScrollView(
          child: ConstrainedBox(constraints: BoxConstraints(minHeight: c.maxHeight), child: child),
        ),
      );
}
