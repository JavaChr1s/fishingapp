import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/rig.dart';

/// Wie die Montage im Wasser liegt. Bestimmt die Szene der Illustration.
enum RigScene {
  /// Pose an der Oberfläche, Köder darunter.
  float,

  /// Senkrecht ins Wasser (Dropshot, Pilker, Nymphe, U-Pose).
  vertical,

  /// Schräg zum Grund, Blei liegt, Vorfach am Boden entlang.
  bottom,

  /// Kunstköder wird geführt, Sprünge über Grund.
  lure,

  /// Fliege treibt auf der Oberfläche.
  surface,
}

RigScene sceneFor(Rig rig) => switch (rig.id) {
      'dropshot' || 'nymphe' || 'pilker' || 'heringspaternoster' || 'wels_u_pose' || 'sbirolino' => RigScene.vertical,
      'trockenfliege' => RigScene.surface,
      _ => switch (rig.category) {
          RigCategory.float => RigScene.float,
          RigCategory.bottom => RigScene.bottom,
          RigCategory.lure => RigScene.lure,
          RigCategory.fly => RigScene.vertical,
          RigCategory.sea => RigScene.bottom,
        },
    };

/// Illustration einer Montage im Wasser: Himmel, Oberfläche, Grund, alle
/// Bauteile an ihrem Platz und (außer in [compact]) beschriftet.
class RigDiagram extends StatelessWidget {
  const RigDiagram({super.key, required this.rig, this.compact = false, this.height});
  final Rig rig;

  /// Kleine Vorschau ohne Beschriftung, z. B. in Listen.
  final bool compact;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final h = height ?? (compact ? 90.0 : math.max(260.0, rig.parts.length * 40.0 + 40));
    return ClipRRect(
      borderRadius: BorderRadius.circular(compact ? 12 : 18),
      child: SizedBox(
        height: h,
        width: double.infinity,
        child: CustomPaint(
          painter: _RigScenePainter(
            parts: rig.parts,
            scene: sceneFor(rig),
            compact: compact,
            labelStyle: theme.textTheme.bodySmall!.copyWith(color: const Color(0xFF0B2A33), fontWeight: FontWeight.w600, height: 1.15),
            accent: theme.colorScheme.primary,
          ),
        ),
      ),
    );
  }
}

class _RigScenePainter extends CustomPainter {
  _RigScenePainter({required this.parts, required this.scene, required this.compact, required this.labelStyle, required this.accent});

  final List<RigPart> parts;
  final RigScene scene;
  final bool compact;
  final TextStyle labelStyle;
  final Color accent;

  final Color lineColor = const Color(0xFF38474F);

  static const _lead = Color(0xFF6B7280);
  static const _float = Color(0xFFFF6B4A);
  static const _brass = Color(0xFFC9A227);
  static const _steel = Color(0xFF9CA3AF);
  static const _bait = Color(0xFFD97757);
  static const _soft = Color(0xFF14A3A0);
  static const _feed = Color(0xFF8B6B3D);

  static const _sky1 = Color(0xFFE9F6F7);
  static const _sky2 = Color(0xFFD3EEF0);
  static const _water1 = Color(0xFF9ED9D6);
  static const _water2 = Color(0xFF2E8C95);
  static const _sand = Color(0xFFD9C49A);
  static const _sandDark = Color(0xFFB89E6E);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final sceneW = compact ? w : math.min(w * (scene == RigScene.bottom ? 0.56 : 0.5), 260.0);
    final surfaceY = h * (scene == RigScene.surface ? 0.36 : 0.2);
    final bottomY = h * 0.86;

    _background(canvas, Size(w, h), surfaceY, bottomY);

    final pos = _layout(sceneW, h, surfaceY, bottomY);

    // Schnur durch alle Bauteile (bei Grundmontagen am Blei abknickend).
    final line = Paint()
      ..color = lineColor.withValues(alpha: 0.85)
      ..strokeWidth = compact ? 1.2 : 1.6
      ..style = PaintingStyle.stroke;
    final path = Path()..moveTo(pos.first.dx, pos.first.dy - (compact ? 6 : 14));
    for (final p in pos) {
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path, line);

    // Vorfächer als farbiger Abschnitt bis zum nächsten Bauteil.
    for (var i = 0; i < parts.length - 1; i++) {
      final k = parts[i].kind;
      if (k == RigPartKind.leader || k == RigPartKind.wireLeader) {
        canvas.drawLine(
          pos[i],
          pos[i + 1],
          Paint()
            ..color = k == RigPartKind.wireLeader ? _steel : _soft
            ..strokeWidth = compact ? 1.6 : (k == RigPartKind.wireLeader ? 3 : 2.2)
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    if (scene == RigScene.lure && !compact) _hopTrail(canvas, pos.last, bottomY);

    final scale = compact ? 0.55 : 1.15;
    for (var i = 0; i < parts.length; i++) {
      final k = parts[i].kind;
      if (k == RigPartKind.leader || k == RigPartKind.wireLeader) {
        canvas.drawCircle(pos[i], compact ? 1.5 : 2.5, Paint()..color = k == RigPartKind.wireLeader ? _steel : _soft);
        continue;
      }
      canvas.save();
      canvas.translate(pos[i].dx, pos[i].dy);
      canvas.scale(scale);
      _part(canvas, parts[i].kind, line, label: parts[i].label);
      canvas.restore();
    }

    if (!compact) _labels(canvas, size, sceneW, pos);
  }

  // ------------------------------------------------------------ Hintergrund

  void _background(Canvas c, Size s, double surfaceY, double bottomY) {
    final sky = Rect.fromLTWH(0, 0, s.width, surfaceY);
    c.drawRect(sky, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_sky1, _sky2]).createShader(sky));
    final water = Rect.fromLTWH(0, surfaceY, s.width, s.height - surfaceY);
    c.drawRect(water, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_water1, _water2]).createShader(water));

    // Lichtstreifen im Wasser
    final ray = Paint()..color = Colors.white.withValues(alpha: 0.07);
    for (var i = 0; i < 4; i++) {
      final x = s.width * (0.12 + i * 0.24);
      c.drawPath(
        Path()
          ..moveTo(x, surfaceY)
          ..lineTo(x + 18, surfaceY)
          ..lineTo(x + 46, bottomY)
          ..lineTo(x + 20, bottomY)
          ..close(),
        ray,
      );
    }

    // Wellige Oberfläche
    final wave = Path()..moveTo(0, surfaceY);
    for (double x = 0; x <= s.width; x += 6) {
      wave.lineTo(x, surfaceY + math.sin(x / 14) * 1.6);
    }
    c.drawPath(wave, Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = compact ? 1.2 : 2);

    // Grund mit Sand, Steinen und Pflanzen
    final ground = Path()..moveTo(0, bottomY);
    for (double x = 0; x <= s.width; x += 8) {
      ground.lineTo(x, bottomY + math.sin(x / 37) * 4 + math.cos(x / 13) * 1.5);
    }
    ground
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    c.drawPath(ground, Paint()..color = _sand);
    final rnd = math.Random(7);
    for (var i = 0; i < (compact ? 6 : 14); i++) {
      final x = rnd.nextDouble() * s.width;
      final y = bottomY + 4 + rnd.nextDouble() * (s.height - bottomY - 6);
      c.drawOval(Rect.fromCenter(center: Offset(x, y), width: 5 + rnd.nextDouble() * 7, height: 3 + rnd.nextDouble() * 4), Paint()..color = _sandDark);
    }
    if (!compact) {
      final weed = Paint()
        ..color = const Color(0xFF3F7F4F).withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3;
      for (final (x, hgt) in [(s.width * 0.06, 46.0), (s.width * 0.1, 30.0), (s.width * 0.93, 52.0), (s.width * 0.97, 34.0)]) {
        c.drawPath(
          Path()
            ..moveTo(x, bottomY + 2)
            ..quadraticBezierTo(x + 10, bottomY - hgt / 2, x - 2, bottomY - hgt),
          weed,
        );
      }
    }
  }

  void _hopTrail(Canvas c, Offset lure, double bottomY) {
    final dash = Paint()
      ..color = Colors.white.withValues(alpha: 0.75)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    // Zwei Sprünge vor dem Köder, gestrichelt
    var x = lure.dx + 70;
    final path = Path()..moveTo(x, bottomY - 2);
    for (var i = 0; i < 2; i++) {
      final nx = x - 34;
      path.quadraticBezierTo((x + nx) / 2, bottomY - 54, nx, bottomY - 2);
      x = nx;
    }
    path.quadraticBezierTo((x + lure.dx) / 2, bottomY - 40, lure.dx, lure.dy);
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 7) {
        c.drawPath(m.extractPath(d, d + 3.5), dash);
      }
    }
  }

  // ------------------------------------------------------------ Anordnung

  List<Offset> _layout(double sceneW, double h, double surfaceY, double bottomY) {
    final n = parts.length;
    final top = compact ? 8.0 : 18.0;
    List<Offset> spread(Offset a, Offset b, int count) => [
          for (var i = 0; i < count; i++) Offset.lerp(a, b, count == 1 ? 1 : i / (count - 1))!,
        ];

    switch (scene) {
      case RigScene.float:
        final fi = parts.indexWhere((p) => p.kind == RigPartKind.slidingFloat || p.kind == RigPartKind.fixedFloat || p.kind == RigPartKind.waggler);
        final x = sceneW * 0.5;
        if (fi < 0) return spread(Offset(x, top), Offset(x, bottomY - 22), n);
        final above = fi == 0 ? <Offset>[] : spread(Offset(x, top), Offset(x, surfaceY - 22), fi);
        final below = spread(Offset(x, surfaceY + 34), Offset(x, bottomY - 24), n - fi - 1);
        return [...above, Offset(x, surfaceY + 2), ...below];
      case RigScene.vertical:
        final x = sceneW * 0.5;
        final lastOnGround = parts.last.kind == RigPartKind.sinkerDropshot || parts.last.kind == RigPartKind.sinkerFixed || parts.last.kind == RigPartKind.pilker;
        return [Offset(x, top), ...spread(Offset(x, surfaceY + 22), Offset(x, bottomY - (lastOnGround ? 10 : 30)), n - 1)];
      case RigScene.bottom:
        var si = parts.indexWhere((p) => p.kind == RigPartKind.sinkerSliding || p.kind == RigPartKind.sinkerFixed || p.kind == RigPartKind.feeder || p.kind == RigPartKind.method);
        if (si < 0) si = n - 1;
        final start = Offset(sceneW * 0.12, top);
        final sinker = Offset(sceneW * 0.34, bottomY - 8);
        final before = spread(start, sinker, si + 1);
        final after = spread(Offset(sceneW * 0.52, bottomY - 8), Offset(sceneW * 0.94, bottomY - 8), n - si - 1);
        // Alles nach dem Blei liegt auf dem Grund; zwischen Blei und Haken ein
        // kurzer Bogen, damit Wirbel und Vorfach sichtbar bleiben.
        return [...before, for (var i = 0; i < after.length; i++) after[i].translate(0, i == after.length - 1 ? 0 : -10)];
      case RigScene.lure:
        final start = Offset(sceneW * 0.12, top);
        final lure = Offset(sceneW * 0.62, bottomY - 22);
        return spread(start, lure, n);
      case RigScene.surface:
        final start = Offset(sceneW * 0.08, top + 10);
        final land = Offset(sceneW * 0.3, surfaceY);
        final rest = spread(land, Offset(sceneW * 0.9, surfaceY - 2), n - 1);
        return [start, ...rest];
    }
  }

  // ------------------------------------------------------------ Beschriftung

  void _labels(Canvas c, Size size, double sceneW, List<Offset> pos) {
    final x0 = sceneW + 14;
    final maxW = size.width - x0 - 10;
    if (maxW < 60) return;
    final painters = [
      for (final p in parts)
        TextPainter(text: TextSpan(text: p.label, style: labelStyle), textDirection: TextDirection.ltr, maxLines: 3, ellipsis: '…')
          ..layout(maxWidth: maxW - 12),
    ];
    // Etiketten in Reihenfolge der Montage (von der Rute zum Haken), ohne Überlappung.
    final order = List<int>.generate(parts.length, (i) => i);
    final ys = List<double>.filled(parts.length, 0);
    var cursor = 6.0;
    for (final i in order) {
      final hgt = painters[i].height + 8;
      final y = math.max(cursor, pos[i].dy - hgt / 2);
      ys[i] = y;
      cursor = y + hgt + 4;
    }
    // Wenn unten zu wenig Platz ist, alles gleichmäßig hochschieben.
    final overflow = cursor - size.height;
    if (overflow > 0) {
      for (final i in order) {
        ys[i] = math.max(4, ys[i] - overflow);
      }
    }
    final leader = Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..strokeWidth = 1.2;
    final dot = Paint()..color = Colors.white;
    for (final i in order) {
      if (parts[i].label.isEmpty) continue;
      final tp = painters[i];
      final box = Rect.fromLTWH(x0, ys[i], tp.width + 12, tp.height + 8);
      final anchor = Offset(box.left, box.center.dy);
      c.drawLine(pos[i].translate(16, 0), anchor, leader);
      c.drawCircle(pos[i].translate(16, 0), 2, dot);
      c.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(8)), Paint()..color = Colors.white.withValues(alpha: 0.88));
      tp.paint(c, Offset(box.left + 6, box.top + 4));
    }
  }

  // ------------------------------------------------------------ Bauteile

  void _part(Canvas c, RigPartKind kind, Paint line, {String label = ''}) {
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
        _drawBait(c, label.toLowerCase());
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

  /// Köder am Haken, abgeleitet aus der Beschriftung.
  void _drawBait(Canvas c, String label) {
    final fill = Paint()..style = PaintingStyle.fill;
    if (label.contains('köderfisch') || label.contains('fischfetzen')) {
      final body = Path()
        ..moveTo(-16, 4)
        ..quadraticBezierTo(-2, -6, 14, 4)
        ..quadraticBezierTo(-2, 13, -16, 4)
        ..close();
      c.drawPath(body, fill..color = const Color(0xFFC0C8CC));
      c.drawPath(
        Path()
          ..moveTo(-16, 4)
          ..lineTo(-24, -2)
          ..lineTo(-24, 10)
          ..close(),
        fill..color = const Color(0xFFA8B2B8),
      );
      c.drawCircle(const Offset(9, 3), 1.6, fill..color = Colors.black87);
    } else if (label.contains('wurm')) {
      final worm = Path()
        ..moveTo(-4, -6)
        ..cubicTo(-14, 0, 8, 6, -2, 12)
        ..cubicTo(-10, 17, 6, 22, 10, 16);
      c.drawPath(worm, Paint()
        ..color = const Color(0xFFC2566B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round);
    } else if (label.contains('mais')) {
      for (final o in [const Offset(4, 6), const Offset(10, 2)]) {
        c.drawOval(Rect.fromCenter(center: o, width: 7, height: 8), fill..color = const Color(0xFFFFC145));
      }
    } else if (label.contains('made')) {
      c.drawOval(Rect.fromCenter(center: const Offset(6, 6), width: 6, height: 11), fill..color = const Color(0xFFF4EBDD));
    } else if (label.contains('teig')) {
      c.drawCircle(const Offset(5, 6), 6, fill..color = const Color(0xFFFF8FB1));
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
  bool shouldRepaint(covariant _RigScenePainter old) => old.parts != parts || old.scene != scene || old.compact != compact;
}
