import 'package:material_ui/material_ui.dart';

import '../models/rig.dart';

/// Schematische Skizze einer Montage: Schnur von oben nach unten mit allen
/// Bauteilen und Beschriftung rechts daneben.
class RigDiagram extends StatelessWidget {
  const RigDiagram({super.key, required this.parts, this.compact = false});
  final List<RigPart> parts;

  /// Ohne Beschriftung, z. B. als Vorschaubild in Listen.
  final bool compact;

  static const double rowHeight = 46;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final h = compact ? 18.0 * parts.length + 20 : rowHeight * parts.length + 24;
    return SizedBox(
      height: h,
      child: CustomPaint(
        size: Size.infinite,
        painter: _RigPainter(
          parts: parts,
          compact: compact,
          lineColor: theme.colorScheme.onSurfaceVariant,
          labelStyle: theme.textTheme.bodySmall!.copyWith(color: theme.colorScheme.onSurface),
          accent: theme.colorScheme.primary,
        ),
      ),
    );
  }
}

class _RigPainter extends CustomPainter {
  _RigPainter({required this.parts, required this.compact, required this.lineColor, required this.labelStyle, required this.accent});

  final List<RigPart> parts;
  final bool compact;
  final Color lineColor;
  final TextStyle labelStyle;
  final Color accent;

  static const _lead = Color(0xFF6B7280);
  static const _float = Color(0xFFFF6B4A);
  static const _brass = Color(0xFFC9A227);
  static const _steel = Color(0xFF9CA3AF);
  static const _bait = Color(0xFFD97757);
  static const _soft = Color(0xFF14A3A0);
  static const _feed = Color(0xFF8B6B3D);

  @override
  void paint(Canvas canvas, Size size) {
    final x = compact ? size.width / 2 : 46.0;
    final row = compact ? 18.0 : RigDiagram.rowHeight;
    final top = compact ? 6.0 : 10.0;
    final scale = compact ? 0.45 : 1.0;
    final line = Paint()
      ..color = lineColor.withValues(alpha: 0.7)
      ..strokeWidth = 1.4;

    // Durchgehende Schnur bis zum letzten Bauteil.
    final endY = top + row * (parts.length - 0.5);
    canvas.drawLine(Offset(x, 0), Offset(x, endY), line);

    for (var i = 0; i < parts.length; i++) {
      final p = parts[i];
      final cy = top + row * (i + 0.5);
      canvas.save();
      canvas.translate(x, cy);
      canvas.scale(scale);
      _part(canvas, p.kind, line);
      canvas.restore();
      if (!compact && p.label.isNotEmpty) {
        final tp = TextPainter(
          text: TextSpan(text: p.label, style: labelStyle),
          textDirection: TextDirection.ltr,
          maxLines: 2,
          ellipsis: '…',
        )..layout(maxWidth: size.width - x - 44);
        final lx = x + 36;
        canvas.drawLine(
          Offset(x + 16, cy),
          Offset(lx - 4, cy),
          Paint()
            ..color = lineColor.withValues(alpha: 0.25)
            ..strokeWidth = 1,
        );
        tp.paint(canvas, Offset(lx, cy - tp.height / 2));
      }
    }
  }

  void _part(Canvas c, RigPartKind kind, Paint line) {
    final fill = Paint()..style = PaintingStyle.fill;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = lineColor;
    switch (kind) {
      case RigPartKind.mainLine:
        c.drawLine(const Offset(-8, -14), const Offset(8, -14), stroke..strokeWidth = 2.4);
        c.drawCircle(const Offset(0, -14), 3, fill..color = lineColor);
      case RigPartKind.stopper:
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 10, height: 5), const Radius.circular(2)),
            fill..color = _float);
      case RigPartKind.bead:
        c.drawCircle(Offset.zero, 4.5, fill..color = accent);
      case RigPartKind.slidingFloat:
      case RigPartKind.fixedFloat:
        _floatBody(c, fill, stroke, 30, 10);
        if (kind == RigPartKind.fixedFloat) {
          c.drawRect(Rect.fromCenter(center: const Offset(0, 10), width: 6, height: 3), fill..color = lineColor);
        }
      case RigPartKind.waggler:
        _floatBody(c, fill, stroke, 36, 7);
      case RigPartKind.subFloat:
        c.drawOval(Rect.fromCenter(center: Offset.zero, width: 14, height: 30), fill..color = const Color(0xFF374151));
      case RigPartKind.sbirolino:
        final path = Path()
          ..moveTo(0, -18)
          ..quadraticBezierTo(8, -4, 4, 14)
          ..lineTo(-4, 14)
          ..quadraticBezierTo(-8, -4, 0, -18);
        c.drawPath(path, fill..color = const Color(0xCC5FD3C6));
        c.drawPath(path, stroke);
      case RigPartKind.sinkerSliding:
        c.drawOval(Rect.fromCenter(center: Offset.zero, width: 16, height: 22), fill..color = _lead);
        c.drawLine(const Offset(0, -11), const Offset(0, 11), Paint()..color = Colors.white70..strokeWidth = 1);
      case RigPartKind.sinkerFixed:
        final path = Path()
          ..moveTo(0, -10)
          ..quadraticBezierTo(12, 6, 0, 14)
          ..quadraticBezierTo(-12, 6, 0, -10);
        c.drawPath(path, fill..color = _lead);
      case RigPartKind.sinkerDropshot:
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(0, 4), width: 9, height: 20), const Radius.circular(5)),
            fill..color = _lead);
      case RigPartKind.shot:
        for (final dy in [-10.0, -2.0, 6.0, 12.0]) {
          c.drawCircle(Offset(0, dy), dy > 8 ? 2.4 : 3.4, fill..color = _lead);
        }
      case RigPartKind.feeder:
        final r = Rect.fromCenter(center: Offset.zero, width: 18, height: 26);
        c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(4)), fill..color = _feed.withValues(alpha: 0.35));
        c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(4)), stroke..color = _feed);
        for (final dy in [-6.0, 2.0, 10.0]) {
          c.drawLine(Offset(-9, dy), Offset(9, dy), stroke);
        }
        c.drawRect(Rect.fromCenter(center: const Offset(0, 11), width: 18, height: 4), fill..color = _lead);
      case RigPartKind.method:
        c.drawOval(Rect.fromCenter(center: Offset.zero, width: 24, height: 26), fill..color = _feed);
        c.drawCircle(const Offset(3, 2), 3, fill..color = const Color(0xFFFFC145));
      case RigPartKind.swivel:
        final s = stroke..color = _brass..strokeWidth = 2;
        c.drawOval(Rect.fromCenter(center: const Offset(0, -6), width: 7, height: 9), s);
        c.drawRect(Rect.fromCenter(center: Offset.zero, width: 5, height: 5), fill..color = _brass);
        c.drawOval(Rect.fromCenter(center: const Offset(0, 6), width: 7, height: 9), s);
      case RigPartKind.boom:
        final s = stroke..color = lineColor;
        c.drawLine(const Offset(0, -6), const Offset(18, -10), s);
        c.drawLine(const Offset(0, 8), const Offset(18, 4), s);
        c.drawCircle(const Offset(0, -6), 3, fill..color = accent);
        c.drawCircle(const Offset(0, 8), 3, fill..color = accent);
      case RigPartKind.leader:
        c.drawLine(const Offset(0, -18), const Offset(0, 18), Paint()..color = _soft..strokeWidth = 1.2);
      case RigPartKind.wireLeader:
        c.drawLine(const Offset(0, -18), const Offset(0, 18), Paint()..color = _steel..strokeWidth = 2.4);
      case RigPartKind.hook:
        _hook(c, stroke);
      case RigPartKind.hair:
        c.drawLine(const Offset(4, -12), const Offset(10, 0), Paint()..color = lineColor..strokeWidth = 1);
        c.drawCircle(const Offset(11, 6), 7, fill..color = const Color(0xFFE8B04A));
      case RigPartKind.jighead:
        c.drawCircle(Offset.zero, 9, fill..color = const Color(0xFFFF6B4A));
        c.drawCircle(const Offset(3, -2), 2.5, fill..color = Colors.white);
        c.drawCircle(const Offset(3.5, -2), 1.2, fill..color = Colors.black);
      case RigPartKind.softbait:
        final path = Path()
          ..moveTo(-10, -16)
          ..quadraticBezierTo(10, -6, 4, 8)
          ..quadraticBezierTo(12, 16, 0, 20)
          ..quadraticBezierTo(-6, 8, -10, -16);
        c.drawPath(path, fill..color = _soft);
      case RigPartKind.spoon:
      case RigPartKind.spinner:
        c.drawOval(Rect.fromCenter(center: const Offset(6, -2), width: 14, height: 22), fill..color = const Color(0xFFD4D4D8));
        c.drawOval(Rect.fromCenter(center: const Offset(6, -2), width: 14, height: 22), stroke..color = _steel);
        c.drawLine(const Offset(0, -14), const Offset(0, 14), Paint()..color = _steel..strokeWidth = 2);
        _hook(c, stroke..color = lineColor, dy: 14, small: true);
      case RigPartKind.fly:
        c.drawLine(const Offset(0, -6), const Offset(0, 8), Paint()..color = const Color(0xFF6B4F2A)..strokeWidth = 4);
        final wing = Path()
          ..moveTo(0, -4)
          ..lineTo(12, -14)
          ..lineTo(8, 2)
          ..close();
        c.drawPath(wing, fill..color = const Color(0xCC9CA3AF));
        _hook(c, stroke..color = lineColor, dy: 6, small: true);
      case RigPartKind.pilker:
        final path = Path()
          ..moveTo(0, -18)
          ..lineTo(6, -4)
          ..lineTo(4, 14)
          ..lineTo(-4, 14)
          ..lineTo(-6, -4)
          ..close();
        c.drawPath(path, fill..color = const Color(0xFFB8C4CC));
        c.drawPath(path, stroke..color = _steel);
      case RigPartKind.sideHooks:
        for (final dy in [-12.0, 6.0]) {
          c.drawLine(Offset(0, dy), Offset(16, dy + 4), Paint()..color = lineColor..strokeWidth = 1);
          c.save();
          c.translate(18, dy + 4);
          c.scale(0.6);
          _hook(c, stroke..color = lineColor);
          c.restore();
          c.drawCircle(Offset(20, dy + 10), 3, fill..color = _bait);
        }
    }
  }

  void _floatBody(Canvas c, Paint fill, Paint stroke, double h, double w) {
    final body = Path()
      ..moveTo(0, -h / 2)
      ..quadraticBezierTo(w, -h / 6, 0, h / 2)
      ..quadraticBezierTo(-w, -h / 6, 0, -h / 2);
    c.drawPath(body, fill..color = const Color(0xFFF4EBDD));
    c.drawPath(body, stroke..color = lineColor);
    c.drawRect(Rect.fromLTWH(-1.6, -h / 2 - 8, 3.2, 10), fill..color = _float);
  }

  void _hook(Canvas c, Paint stroke, {double dy = -8, bool small = false}) {
    final s = small ? 0.6 : 1.0;
    final p = Path()
      ..moveTo(0, dy)
      ..lineTo(0, dy + 16 * s)
      ..arcToPoint(Offset(9 * s, dy + 16 * s), radius: Radius.circular(4.5 * s), clockwise: false)
      ..lineTo(9 * s, dy + 10 * s);
    c.drawPath(p, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF52525B));
  }

  @override
  bool shouldRepaint(covariant _RigPainter old) => old.parts != parts || old.lineColor != lineColor;
}
