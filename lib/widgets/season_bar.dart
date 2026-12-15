import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../models/regulation.dart';

/// Jahresbalken Jan–Dez: Schonzeiten rot, ganzjährig geschützt komplett rot,
/// heutiger Tag als Markierung.
class SeasonBar extends StatelessWidget {
  const SeasonBar({super.key, required this.rules, required this.today, this.height = 14, this.showMonths = false});
  final List<SpeciesRule> rules;
  final DateTime today;
  final double height;
  final bool showMonths;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: height,
          child: CustomPaint(
            painter: _SeasonPainter(
              rules: rules,
              today: today,
              base: theme.colorScheme.primary.withValues(alpha: 0.16),
              marker: theme.colorScheme.onSurface,
            ),
          ),
        ),
        if (showMonths) ...[
          const SizedBox(height: 4),
          const MonthLabels(),
        ],
      ],
    );
  }
}

class _SeasonPainter extends CustomPainter {
  _SeasonPainter({required this.rules, required this.today, required this.base, required this.marker});
  final List<SpeciesRule> rules;
  final DateTime today;
  final Color base;
  final Color marker;

  static double _frac(int month, int day) {
    final doy = DateTime.utc(2025, month, day.clamp(1, DateUtils.getDaysInMonth(2025, month))).difference(DateTime.utc(2025)).inDays;
    return doy / 365;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    final full = RRect.fromRectAndRadius(Offset.zero & size, r);
    canvas.save();
    canvas.clipRRect(full);
    canvas.drawRect(Offset.zero & size, Paint()..color = base);

    final hard = rules.where((x) => !x.isConditional).toList();
    final cond = rules.where((x) => x.isConditional).toList();
    final protected = hard.any((x) => x.protectedYearRound);
    if (protected) {
      canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.danger.withValues(alpha: 0.85));
    } else {
      void drawSeasons(List<SpeciesRule> list, Color color) {
        final paint = Paint()..color = color;
        for (final rule in list) {
          for (final s in rule.closedSeasons) {
            final a = _frac(s.from.month, s.from.day) * size.width;
            final b = (_frac(s.to.month, s.to.day) + 1 / 365) * size.width;
            if (s.wrapsYear) {
              canvas.drawRect(Rect.fromLTRB(a, 0, size.width, size.height), paint);
              canvas.drawRect(Rect.fromLTRB(0, 0, b, size.height), paint);
            } else {
              canvas.drawRect(Rect.fromLTRB(a, 0, b, size.height), paint);
            }
          }
        }
      }

      drawSeasons(cond, AppColors.caution.withValues(alpha: 0.6));
      drawSeasons(hard, AppColors.danger.withValues(alpha: 0.85));
    }
    canvas.restore();

    final x = _frac(today.month, today.day) * size.width;
    canvas.drawLine(
      Offset(x, -2),
      Offset(x, size.height + 2),
      Paint()
        ..color = marker
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_SeasonPainter old) => old.rules != rules || old.today != today || old.base != base;
}

/// Legende für [SeasonBar].
class SeasonLegend extends StatelessWidget {
  const SeasonLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall;
    Widget dot(Color c, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 4),
          Text(t, style: style),
        ]);
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: [
        dot(AppColors.danger.withValues(alpha: 0.85), 'Schonzeit'),
        dot(AppColors.caution.withValues(alpha: 0.6), 'nur unter Bedingung'),
        dot(Theme.of(context).colorScheme.primary.withValues(alpha: 0.16), 'offen'),
        Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 2, height: 12, color: Theme.of(context).colorScheme.onSurface),
          const SizedBox(width: 4),
          Text('heute', style: style),
        ]),
      ],
    );
  }
}

/// Monatsbuchstaben J F M A … passend zur Breite eines [SeasonBar].
class MonthLabels extends StatelessWidget {
  const MonthLabels({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        for (final m in Fmt.months)
          Expanded(
            child: Text(m.substring(0, 1),
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ),
      ],
    );
  }
}
