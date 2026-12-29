import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_info.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../services/premium_service.dart';
import '../state/providers.dart';
import '../widgets/common.dart';

/// Kaufseite für Fangfuchs Pro. Wird von jeder gesperrten Funktion aus geöffnet.
class PaywallScreen extends ConsumerStatefulWidget {
  const PaywallScreen({super.key, this.highlight});
  final ProFeature? highlight;

  static Future<void> open(BuildContext context, {ProFeature? highlight}) => Navigator.of(context).push(
        MaterialPageRoute(fullscreenDialog: true, builder: (_) => PaywallScreen(highlight: highlight)),
      );

  @override
  ConsumerState<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends ConsumerState<PaywallScreen> {
  String _selected = ProProducts.yearly;

  static const _icons = {
    ProFeature.catches: Icons.menu_book_rounded,
    ProFeature.allStates: Icons.travel_explore_rounded,
    ProFeature.waterRules: Icons.rule_rounded,
    ProFeature.insights: Icons.insights_rounded,
    ProFeature.successProfile: Icons.auto_graph_rounded,
    ProFeature.forecast: Icons.calendar_view_week_rounded,
    ProFeature.fishId: Icons.center_focus_strong_rounded,
    ProFeature.documents: Icons.badge_rounded,
    ProFeature.export: Icons.picture_as_pdf_rounded,
    ProFeature.map: Icons.map_rounded,
    ProFeature.spots: Icons.water_rounded,
    ProFeature.ponds: Icons.set_meal_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final premium = ref.watch(premiumProvider);
    final theme = Theme.of(context);
    ref.listen(premiumProvider, (prev, next) {
      if (next.message != null && next.messageSeq != prev?.messageSeq) {
        if (next.messageIsError) {
          _showError(context, next.message!);
        } else {
          showSnack(context, next.message!);
        }
      }
      if (next.isPro && !(prev?.isPro ?? false)) {
        showSnack(context, 'Willkommen bei ${AppInfo.name} Pro! Petri Heil 🎣');
        Navigator.of(context).maybePop();
      }
    });

    final features = [
      if (widget.highlight != null) widget.highlight!,
      ...ProFeature.values.where((f) => f != widget.highlight && _availableHere(f)),
    ];

    return Scaffold(
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: _Header(isPro: premium.isPro, expiresAt: premium.expiresAt)),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                sliver: SliverList.list(
                  children: [
                    for (final f in features)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(9),
                              decoration: BoxDecoration(
                                color: (f == widget.highlight ? AppColors.coral : theme.colorScheme.primary)
                                    .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(_icons[f], size: 22,
                                  color: f == widget.highlight ? AppColors.coral : theme.colorScheme.primary),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(f.label,
                                  style: theme.textTheme.bodyLarge?.copyWith(
                                      fontWeight: f == widget.highlight ? FontWeight.w800 : FontWeight.w500)),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 6),
                    Text(
                      'Immer kostenlos: Fangbuch mit Fotos für bis zu ${AppInfo.freeCatchLimit} Fänge und '
                      '${AppInfo.freeSpotLimit} Gewässer, Schonzeiten & Mindestmaße deines Bundeslands, Beißzeit für heute, '
                      'Erfolge, Datensicherung. Keine Werbung – auch nicht in der Gratis-Version.',
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 20),
                    if (!premium.isPro) ...[
                      for (final plan in premium.plans)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _PlanTile(
                            plan: plan,
                            selected: plan.id == _selected,
                            badge: _badge(plan, premium.plans),
                            onTap: () => setState(() => _selected = plan.id),
                          ),
                        ),
                      if (premium.plans.any((p) => p.id == _selected && !p.available))
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.info_outline_rounded, size: 18, color: theme.colorScheme.onSurfaceVariant),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Dieses Angebot ist bei $storeName gerade nicht abrufbar. Der Preis ist ein Richtwert.',
                                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                    const SizedBox(height: 180),
                  ],
                ),
              ),
            ],
          ),
          Positioned(
            top: 0,
            right: 0,
            child: SafeArea(
              // Dunkler Kreis, damit das Kreuz auch nach dem Scrollen über hellem Grund lesbar bleibt.
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: IconButton.filled(
                  tooltip: 'Schließen',
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black.withValues(alpha: 0.32),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _BottomBar(
              isPro: premium.isPro,
              activeProductId: premium.activeProductId,
              busy: premium.busy,
              selected: _selected,
              onBuy: () => ref.read(premiumProvider.notifier).buy(_selected),
              onRestore: () => ref.read(premiumProvider.notifier).restore(),
              onRedeem: () => ref.read(premiumProvider.notifier).redeemCode(),
            ),
          ),
        ],
      ),
    );
  }

  static Future<void> _showError(BuildContext context, String text) => showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.error_outline_rounded),
          title: const Text('Das hat nicht geklappt'),
          content: Text(text),
          actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK'))],
        ),
      );

  String? _badge(ProPlan plan, List<ProPlan> plans) {
    if (plan.id == ProProducts.yearly) {
      final monthly = plans.where((p) => p.id == ProProducts.monthly).firstOrNull;
      if (monthly?.rawPrice != null && plan.rawPrice != null && monthly!.rawPrice! > 0) {
        final save = (1 - plan.rawPrice! / (monthly.rawPrice! * 12)) * 100;
        return 'Beliebt · ${save.round()} % sparen';
      }
      return 'Beliebt · 50 % sparen';
    }
    if (plan.id == ProProducts.lifetime) return 'Einmal zahlen';
    return null;
  }
}

/// Die Fischerkennung braucht Apple Intelligence und wird nur auf iPhone/iPad angeboten.
bool _availableHere(ProFeature f) =>
    f != ProFeature.fishId || (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS);

class _Header extends StatelessWidget {
  const _Header({required this.isPro, required this.expiresAt});
  final bool isPro;
  final DateTime? expiresAt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: const BoxDecoration(
        gradient: AppColors.proGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 36, 24, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(20)),
                child: const Text('PRO', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 2)),
              ),
              const SizedBox(height: 14),
              Text(
                isPro ? 'Du bist Pro. Danke! 🙌' : 'Angeln ohne Grenzen',
                style: theme.textTheme.headlineMedium?.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 6),
              Text(
                isPro
                    ? (expiresAt == null ? 'Lebenslang freigeschaltet.' : 'Aktiv bis ca. ${Fmt.date(expiresAt!)} (Abos verlängern sich, bis du sie kündigst).')
                    : 'Alle Bundesländer, deine Fangmuster, 7-Tage-Prognose, Dokumente und Export – '
                        'für weniger als eine Packung Gummifische im Jahr.',
                style: theme.textTheme.bodyLarge?.copyWith(color: Colors.white.withValues(alpha: 0.92)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlanTile extends StatelessWidget {
  const _PlanTile({required this.plan, required this.selected, required this.onTap, this.badge});
  final ProPlan plan;
  final bool selected;
  final VoidCallback onTap;
  final String? badge;

  String get _period => switch (plan.id) {
        ProProducts.monthly => 'pro Monat',
        ProProducts.yearly => 'pro Jahr · ${ProProducts.trialDays} Tage kostenlos testen',
        _ => 'einmalig, für immer',
      };

  String? get _perMonth {
    if (plan.id != ProProducts.yearly || plan.rawPrice == null) {
      return plan.id == ProProducts.yearly ? 'nur 1,50 € im Monat' : null;
    }
    return 'nur ${Fmt.number(plan.rawPrice! / 12, digits: 2)} € im Monat';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = selected ? AppColors.coral : theme.colorScheme.outlineVariant;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? AppColors.coral.withValues(alpha: 0.08) : theme.cardTheme.color,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color, width: selected ? 2.5 : 1),
        ),
        child: Row(
          children: [
            Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(plan.title, style: theme.textTheme.titleMedium),
                      if (badge != null) ...[
                        const SizedBox(width: 8),
                        Flexible(child: Pill(badge!, color: AppColors.coral, filled: true)),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(_period, style: theme.textTheme.bodySmall),
                  if (_perMonth != null)
                    Text(_perMonth!, style: theme.textTheme.bodySmall?.copyWith(color: AppColors.ok, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            Text(plan.price, style: theme.textTheme.titleLarge),
          ],
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.isPro,
    required this.busy,
    required this.selected,
    required this.onBuy,
    required this.onRestore,
    required this.onRedeem,
    this.activeProductId,
  });
  final bool isPro;
  final String? activeProductId;
  final bool busy;
  final String selected;
  final VoidCallback onBuy;
  final VoidCallback onRestore;
  final VoidCallback onRedeem;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = switch (selected) {
      ProProducts.yearly => '${ProProducts.trialDays} Tage gratis testen',
      ProProducts.lifetime => 'Lebenslang freischalten',
      _ => 'Monatlich starten',
    };
    return Container(
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 20, offset: const Offset(0, -4))],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!isPro)
                SizedBox(
                  width: double.infinity,
                  child: DecoratedBox(
                    decoration: BoxDecoration(gradient: AppColors.proGradient, borderRadius: BorderRadius.circular(16)),
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: Colors.transparent, shadowColor: Colors.transparent),
                      onPressed: busy ? null : onBuy,
                      child: busy
                          ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                          : Text(label),
                    ),
                  ),
                ),
              Text(
                selected == ProProducts.lifetime
                    ? 'Einmalzahlung, kein Abo.'
                    : 'Abo verlängert sich automatisch, jederzeit in den Store-Einstellungen kündbar.',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  TextButton(onPressed: busy ? null : onRestore, child: const Text('Käufe wiederherstellen')),
                  if (activeProductId != ProProducts.lifetime)
                    TextButton(onPressed: busy ? null : onRedeem, child: const Text('Code einlösen')),
                  if (isPro &&
                      !kIsWeb &&
                      defaultTargetPlatform == TargetPlatform.android &&
                      activeProductId != null &&
                      activeProductId != ProProducts.lifetime)
                    TextButton(
                      onPressed: () => launchUrl(AppInfo.playSubscriptionUrl(activeProductId!), mode: LaunchMode.externalApplication),
                      child: const Text('Abo verwalten'),
                    ),
                  TextButton(
                    onPressed: () => launchUrl(Uri.parse(AppInfo.termsUrlFor(defaultTargetPlatform))),
                    child: const Text('AGB'),
                  ),
                  TextButton(onPressed: () => launchUrl(Uri.parse(AppInfo.privacyUrl)), child: const Text('Datenschutz')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
