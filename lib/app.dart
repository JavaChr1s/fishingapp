import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/app_info.dart';
import 'core/theme.dart';
import 'screens/catch_edit_screen.dart';
import 'screens/catches_screen.dart';
import 'screens/home_screen.dart';
import 'screens/more_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/rules_screen.dart';
import 'state/providers.dart';
import 'state/sync_controller.dart';

class FangfuchsApp extends ConsumerWidget {
  const FangfuchsApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: AppInfo.name,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      locale: const Locale('de', 'DE'),
      supportedLocales: const [Locale('de', 'DE')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const _Root(),
    );
  }
}

class _Root extends ConsumerWidget {
  const _Root();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(appDataProvider);
    return data.when(
      loading: () => const _Splash(),
      error: (e, _) => Scaffold(body: Center(child: Text('Fehler beim Laden: $e'))),
      data: (d) => d.settings.onboardingDone ? const AppShell() : const OnboardingScreen(),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) => const Scaffold(
        body: DecoratedBox(
          decoration: BoxDecoration(gradient: AppColors.heroGradient),
          child: Center(child: Icon(Icons.phishing_rounded, size: 72, color: Colors.white)),
        ),
      );
}

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _index = 0;
  late final AppLifecycleListener _lifecycle;
  Timer? _locationTimer;

  /// Standort im Vordergrund regelmäßig erneuern, im Hintergrund nicht (spart Akku).
  void _startLocationTimer() {
    _locationTimer?.cancel();
    _locationTimer = Timer.periodic(LocationNotifier.maxAge, (_) => ref.read(locationProvider.notifier).fresh());
  }

  @override
  void initState() {
    super.initState();
    // Erinnerungen im Hintergrund planen, Abgleich beim Start (nur wenn eingeschaltet)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(reminderSyncProvider);
      if (ref.read(settingsProvider).cloudSync) ref.read(syncControllerProvider.notifier).schedule(const Duration(seconds: 2));
    });
    _startLocationTimer();
    _lifecycle = AppLifecycleListener(
      onHide: () => _locationTimer?.cancel(),
      onResume: () {
        // Nach der Rückkehr in die App neu messen, falls der Fix älter als wenige Minuten ist
        // (die App kann tagelang im Hintergrund liegen, der Angler ist inzwischen woanders).
        ref.read(locationProvider.notifier).fresh(maxAge: const Duration(minutes: 2));
        _startLocationTimer();
        // Vielleicht wurde inzwischen im Store ein Code eingelöst oder ein Abo beendet.
        unawaited(ref.read(premiumProvider.notifier).refresh());
        if (ref.read(settingsProvider).cloudSync) ref.read(syncControllerProvider.notifier).schedule(const Duration(seconds: 1));
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _locationTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(reminderSyncProvider, (_, _) {});
    ref.listen(syncControllerProvider, (_, _) {});
    final pages = [
      HomeScreen(onOpenTab: (i) => setState(() => _index = i)),
      const CatchesScreen(),
      const RulesScreen(),
      const MoreScreen(),
    ];
    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      floatingActionButton: SizedBox.square(
        dimension: 64,
        child: FloatingActionButton(
          heroTag: 'add-catch',
          tooltip: 'Fang eintragen',
          shape: const CircleBorder(),
          onPressed: () => CatchEditScreen.open(context),
          child: const Icon(Icons.add_rounded, size: 32),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: BottomAppBar(
        shape: const CircularNotchedRectangle(),
        notchMargin: 8,
        padding: EdgeInsets.zero,
        height: 72,
        child: Row(
          children: [
            _NavItem(icon: Icons.wb_twilight_rounded, label: 'Heute', selected: _index == 0, onTap: () => setState(() => _index = 0)),
            _NavItem(icon: Icons.menu_book_rounded, label: 'Fangbuch', selected: _index == 1, onTap: () => setState(() => _index = 1)),
            const SizedBox(width: 76),
            _NavItem(icon: Icons.gavel_rounded, label: 'Regeln', selected: _index == 2, onTap: () => setState(() => _index = 2)),
            _NavItem(icon: Icons.grid_view_rounded, label: 'Mehr', selected: _index == 3, onTap: () => setState(() => _index = 3)),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.icon, required this.label, required this.selected, required this.onTap});
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected ? scheme.primary : scheme.onSurfaceVariant;
    return Expanded(
      child: InkResponse(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: selected ? scheme.primary.withValues(alpha: 0.14) : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
          ],
        ),
      ),
    );
  }
}
