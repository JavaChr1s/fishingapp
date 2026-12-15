import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_info.dart';
import '../core/theme.dart';
import '../screens/paywall_screen.dart';
import '../services/rule_checker.dart';
import '../state/providers.dart';

class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.onTap, this.color});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: color,
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing, this.padding = const EdgeInsets.fromLTRB(4, 22, 4, 10)});
  final String text;
  final Widget? trailing;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(child: Text(text, style: Theme.of(context).textTheme.titleMedium)),
          ?trailing,
        ],
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, required this.color, this.icon, this.filled = false});
  final String text;
  final Color color;
  final IconData? icon;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final fg = filled ? Colors.white : color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: filled ? color : color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14, color: fg), const SizedBox(width: 4)],
          Flexible(
            child: Text(text,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

Color statusColor(CheckStatus s) => switch (s) {
      CheckStatus.allowed => AppColors.ok,
      CheckStatus.caution => AppColors.caution,
      CheckStatus.mustRelease => AppColors.danger,
      CheckStatus.noRules => Colors.blueGrey,
    };

IconData statusIcon(CheckStatus s) => switch (s) {
      CheckStatus.allowed => Icons.check_circle_rounded,
      CheckStatus.caution => Icons.info_rounded,
      CheckStatus.mustRelease => Icons.do_not_disturb_on_rounded,
      CheckStatus.noRules => Icons.help_rounded,
    };

/// Große, farbige Ampel mit dem Ergebnis der Regelprüfung.
class RuleCheckBanner extends StatelessWidget {
  const RuleCheckBanner({super.key, required this.result, this.stateLabel, this.compact = false});
  final RuleCheckResult result;
  final String? stateLabel;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = statusColor(result.status);
    final theme = Theme.of(context);
    final shown = compact ? result.findings.take(3).toList() : result.findings;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.5), width: 1.5),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(statusIcon(result.status), color: color, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(result.headline,
                        style: theme.textTheme.titleMedium?.copyWith(color: color, fontWeight: FontWeight.w800)),
                    if (stateLabel != null)
                      Text('Regeln: $stateLabel', style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          if (shown.isNotEmpty) const SizedBox(height: 8),
          for (final f in shown)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      switch (f.level) {
                        FindingLevel.violation => Icons.close_rounded,
                        FindingLevel.caution => Icons.warning_amber_rounded,
                        FindingLevel.info => Icons.info_outline_rounded,
                      },
                      size: 16,
                      color: switch (f.level) {
                        FindingLevel.violation => AppColors.danger,
                        FindingLevel.caution => AppColors.caution,
                        FindingLevel.info => theme.colorScheme.onSurfaceVariant,
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(f.title, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                        if (f.detail != null && !compact)
                          Text(f.detail!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Zeigt [child] für Pro-Nutzer, sonst eine Vorschau mit Schloss.
class ProGate extends ConsumerWidget {
  const ProGate({super.key, required this.feature, required this.child, this.preview, this.height});
  final ProFeature feature;
  final Widget child;
  final Widget? preview;
  final double? height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(isProProvider)) return child;
    return ProLockedCard(feature: feature, preview: preview, height: height);
  }
}

class ProLockedCard extends StatelessWidget {
  const ProLockedCard({super.key, required this.feature, this.preview, this.height});
  final ProFeature feature;
  final Widget? preview;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Die Karte füllt die ganze Fläche, damit die runden Ecken auch dann
    // stimmen, wenn der Inhalt kleiner ist als der verfügbare Platz.
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Container(
        height: height,
        width: double.infinity,
        color: theme.cardTheme.color ?? theme.colorScheme.surface,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (preview != null)
              Positioned.fill(
                child: Opacity(opacity: 0.22, child: IgnorePointer(child: preview!)),
              ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.proGradient),
                    child: const Icon(Icons.lock_rounded, color: Colors.white),
                  ),
                  const SizedBox(height: 10),
                  Text(feature.label, textAlign: TextAlign.center, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 10),
                  FilledButton.tonal(
                    onPressed: () => PaywallScreen.open(context, highlight: feature),
                    child: const Text('Mit Pro freischalten'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.text, this.action});
  final IconData icon;
  final String title;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(shape: BoxShape.circle, color: theme.colorScheme.primary.withValues(alpha: 0.1)),
              child: Icon(icon, size: 44, color: theme.colorScheme.primary),
            ),
            const SizedBox(height: 16),
            Text(title, style: theme.textTheme.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(text, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant), textAlign: TextAlign.center),
            if (action != null) ...[const SizedBox(height: 18), action!],
          ],
        ),
      ),
    );
  }
}

/// Halbkreis-Anzeige für den Beißindex.
class ScoreGauge extends StatelessWidget {
  const ScoreGauge({super.key, required this.score, this.size = 120, this.label, this.foreground});
  final int score;
  final double size;
  final String? label;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final fg = foreground ?? Theme.of(context).colorScheme.onSurface;
    return SizedBox(
      width: size,
      height: size * 0.66,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: score.toDouble()),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => CustomPaint(
          painter: _GaugePainter(v / 100, fg),
          child: Align(
            alignment: const Alignment(0, 0.9),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${v.round()}', style: TextStyle(fontSize: size * 0.26, fontWeight: FontWeight.w900, color: fg, height: 1)),
                if (label != null)
                  Text(label!, style: TextStyle(fontSize: size * 0.1, fontWeight: FontWeight.w700, color: fg.withValues(alpha: 0.8))),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  _GaugePainter(this.value, this.fg);
  final double value;
  final Color fg;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.09;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.width - stroke);
    canvas.drawArc(rect, math.pi, math.pi, false,
        Paint()
          ..color = fg.withValues(alpha: 0.15)
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round);
    canvas.drawArc(
      rect,
      math.pi,
      math.pi * value.clamp(0, 1),
      false,
      Paint()
        ..shader = const SweepGradient(
          startAngle: math.pi,
          endAngle: 2 * math.pi,
          colors: [AppColors.coral, AppColors.sun, AppColors.ok],
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_GaugePainter old) => old.value != value || old.fg != fg;
}

/// Mond mit korrekt dargestellter Phase.
class MoonIcon extends StatelessWidget {
  const MoonIcon({super.key, required this.phase, this.size = 28});
  final double phase;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _MoonPainter(phase));
}

class _MoonPainter extends CustomPainter {
  _MoonPainter(this.phase);
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final c = Offset(r, r);
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF2B3A40));
    final lit = Paint()..color = const Color(0xFFF6E7B0);
    final p = phase % 1;
    // Beleuchteter Teil: Halbkreis + Ellipse (Terminator)
    final k = math.cos(2 * math.pi * p); // 1 bei Neumond, -1 bei Vollmond
    final path = Path();
    final waxing = p < 0.5;
    final rect = Rect.fromCircle(center: c, radius: r);
    path.addArc(rect, -math.pi / 2, waxing ? math.pi : -math.pi);
    final ellipseW = r * k.abs();
    final ell = Rect.fromCenter(center: c, width: ellipseW * 2, height: r * 2);
    final ellPath = Path()..addOval(ell);
    Path litPath;
    if ((waxing && k > 0) || (!waxing && k > 0)) {
      litPath = Path.combine(PathOperation.difference, path, ellPath);
    } else {
      litPath = Path.combine(PathOperation.union, path, ellPath);
    }
    canvas.drawPath(litPath, lit);
  }

  @override
  bool shouldRepaint(_MoonPainter old) => old.phase != phase;
}

void showSnack(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}
