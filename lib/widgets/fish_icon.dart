import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/species_catalog.dart';
import '../data/species_images.dart';
import '../models/species.dart';

/// Fisch-Abbildung einer Art.
///
/// Gibt es eine freie Fischtafel (siehe [speciesImageFor]), wird sie gezeigt,
/// sonst die gezeichnete, je Art eingefärbte Silhouette. Sehr kleine Icons
/// (unter [minImageSize]) bleiben immer gezeichnet, weil Kupferstiche dort
/// nicht mehr lesbar sind.
class FishIcon extends StatelessWidget {
  const FishIcon({
    super.key,
    required this.speciesId,
    this.size = 48,
    this.mirrored = false,
    this.drawnOnly = false,
  });

  final String speciesId;
  final double size;
  final bool mirrored;

  /// Erzwingt die gezeichnete Silhouette.
  final bool drawnOnly;

  static const double minImageSize = 20;

  @override
  Widget build(BuildContext context) {
    final drawn = _drawn();
    final image = drawnOnly || size < minImageSize ? null : speciesImageFor(speciesId);
    Widget w = image == null
        ? drawn
        : Image.asset(
            image.assetPath,
            width: size * 1.6,
            height: size,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            semanticLabel: findSpecies(speciesId)?.name,
            errorBuilder: (_, _, _) => drawn,
          );
    if (mirrored) w = Transform.flip(flipX: true, child: w);
    return SizedBox(width: size * 1.6, height: size, child: w);
  }

  Widget _drawn() {
    final s = findSpecies(speciesId);
    final painter = FishPainter(
      shape: s?.shape ?? FishShape.classic,
      color: Color(s?.color ?? 0xFF8899AA),
    );
    return CustomPaint(size: Size(size * 1.6, size), painter: painter);
  }
}

/// Runde Plakette mit Fisch, z. B. für Listen.
class FishBadge extends StatelessWidget {
  const FishBadge({super.key, required this.speciesId, this.size = 52});
  final String speciesId;
  final double size;

  @override
  Widget build(BuildContext context) {
    final s = findSpecies(speciesId);
    final c = Color(s?.color ?? 0xFF8899AA);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [c.withValues(alpha: 0.28), c.withValues(alpha: 0.10)]),
      ),
      alignment: Alignment.center,
      child: FishIcon(speciesId: speciesId, size: size * 0.42),
    );
  }
}

class FishPainter extends CustomPainter {
  FishPainter({required this.shape, required this.color});

  final FishShape shape;
  final Color color;

  Color get _dark => Color.lerp(color, Colors.black, 0.45)!;
  Color get _light => Color.lerp(color, Colors.white, 0.55)!;

  @override
  void paint(Canvas canvas, Size size) {
    switch (shape) {
      case FishShape.eel:
        _paintEel(canvas, size, thickness: 0.22);
      case FishShape.lamprey:
        _paintEel(canvas, size, thickness: 0.16, lamprey: true);
      case FishShape.flat:
        _paintFlat(canvas, size);
      case FishShape.crayfish:
        _paintCrayfish(canvas, size);
      default:
        _paintFish(canvas, size);
    }
  }

  ({double bh, double nose, double tailBase, double headBias}) _geom() => switch (shape) {
        FishShape.pike => (bh: 0.26, nose: 0.97, tailBase: 0.2, headBias: 0.0),
        FishShape.perch => (bh: 0.48, nose: 0.9, tailBase: 0.22, headBias: 0.1),
        FishShape.carp => (bh: 0.54, nose: 0.9, tailBase: 0.22, headBias: 0.15),
        FishShape.barbel => (bh: 0.34, nose: 0.93, tailBase: 0.2, headBias: 0.05),
        FishShape.trout => (bh: 0.38, nose: 0.92, tailBase: 0.2, headBias: 0.05),
        FishShape.catfish => (bh: 0.32, nose: 0.94, tailBase: 0.14, headBias: -0.15),
        FishShape.sturgeon => (bh: 0.26, nose: 0.98, tailBase: 0.2, headBias: 0.0),
        FishShape.small => (bh: 0.36, nose: 0.9, tailBase: 0.22, headBias: 0.05),
        FishShape.cod => (bh: 0.40, nose: 0.92, tailBase: 0.2, headBias: -0.05),
        FishShape.mackerel => (bh: 0.32, nose: 0.93, tailBase: 0.2, headBias: 0.0),
        _ => (bh: 0.40, nose: 0.91, tailBase: 0.21, headBias: 0.05),
      };

  void _paintFish(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cy = h * 0.52;
    final g = _geom();
    final bh = h * g.bh;
    final noseX = w * g.nose;
    final tailX = w * g.tailBase;
    final maxX = w * (0.55 + g.headBias * 0.3);
    final tailH = bh * 0.22;

    // Rückenflosse(n)
    final finPaint = Paint()..color = _dark.withValues(alpha: 0.85);
    void dorsal(double from, double to, double height, {bool spiny = false}) {
      final p = Path()
        ..moveTo(w * from, cy - bh * 0.42)
        ..lineTo(w * (from + (to - from) * 0.25), cy - bh * 0.5 - h * height)
        ..lineTo(w * to, cy - bh * 0.45)
        ..close();
      canvas.drawPath(p, finPaint);
      if (spiny) {
        final sp = Paint()
          ..color = _dark
          ..strokeWidth = 1;
        for (var i = 0; i < 5; i++) {
          final x = w * (from + (to - from) * i / 5);
          canvas.drawLine(Offset(x, cy - bh * 0.45), Offset(x + 1, cy - bh * 0.5 - h * height * 0.9), sp);
        }
      }
    }

    switch (shape) {
      case FishShape.pike:
        dorsal(0.24, 0.36, 0.14);
      case FishShape.perch:
        dorsal(0.42, 0.62, 0.2, spiny: true);
        dorsal(0.28, 0.41, 0.13);
      case FishShape.cod:
        dorsal(0.6, 0.72, 0.1);
        dorsal(0.44, 0.58, 0.1);
        dorsal(0.28, 0.42, 0.1);
      case FishShape.catfish:
        dorsal(0.56, 0.62, 0.06);
      case FishShape.sturgeon:
        dorsal(0.24, 0.32, 0.1);
      case FishShape.carp:
        dorsal(0.32, 0.6, 0.12);
      default:
        dorsal(0.42, 0.58, 0.14);
    }

    // Schwanzflosse
    final tail = Path();
    switch (shape) {
      case FishShape.catfish:
        tail
          ..moveTo(tailX + 2, cy - tailH)
          ..quadraticBezierTo(w * 0.02, cy - bh * 0.35, w * 0.03, cy)
          ..quadraticBezierTo(w * 0.02, cy + bh * 0.35, tailX + 2, cy + tailH)
          ..close();
      case FishShape.sturgeon:
        tail
          ..moveTo(tailX + 2, cy - tailH)
          ..lineTo(w * 0.02, cy - bh * 0.75)
          ..lineTo(w * 0.09, cy + bh * 0.05)
          ..lineTo(w * 0.04, cy + bh * 0.35)
          ..lineTo(tailX + 2, cy + tailH)
          ..close();
      default:
        tail
          ..moveTo(tailX + 2, cy - tailH)
          ..lineTo(w * 0.03, cy - bh * 0.62)
          ..quadraticBezierTo(w * 0.1, cy, w * 0.03, cy + bh * 0.62)
          ..lineTo(tailX + 2, cy + tailH)
          ..close();
    }
    canvas.drawPath(tail, Paint()..color = _dark.withValues(alpha: 0.9));

    // Bauch- und Afterflossen
    final lower = Path()
      ..moveTo(w * 0.36, cy + bh * 0.4)
      ..lineTo(w * 0.31, cy + bh * 0.5 + h * 0.08)
      ..lineTo(w * 0.27, cy + bh * 0.36)
      ..close()
      ..moveTo(w * 0.58, cy + bh * 0.45)
      ..lineTo(w * 0.54, cy + bh * 0.55 + h * 0.07)
      ..lineTo(w * 0.5, cy + bh * 0.45)
      ..close();
    if (shape == FishShape.catfish) {
      lower
        ..moveTo(w * 0.6, cy + bh * 0.4)
        ..lineTo(w * 0.16, cy + bh * 0.25 + h * 0.06)
        ..lineTo(w * 0.16, cy + bh * 0.2)
        ..close();
    }
    canvas.drawPath(lower, Paint()..color = _dark.withValues(alpha: 0.75));

    // Körper
    final body = Path()
      ..moveTo(noseX, cy)
      ..cubicTo(noseX - w * 0.04, cy - bh * 0.42, maxX + w * 0.1, cy - bh * 0.52, maxX, cy - bh * 0.5)
      ..cubicTo(maxX - w * 0.18, cy - bh * 0.48, tailX + w * 0.06, cy - tailH * 1.1, tailX, cy - tailH)
      ..lineTo(tailX, cy + tailH)
      ..cubicTo(tailX + w * 0.06, cy + tailH * 1.1, maxX - w * 0.18, cy + bh * 0.48, maxX, cy + bh * 0.5)
      ..cubicTo(maxX + w * 0.1, cy + bh * 0.52, noseX - w * 0.04, cy + bh * 0.42, noseX, cy)
      ..close();
    final bounds = body.getBounds();
    canvas.drawPath(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_dark, color, _light],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(bounds),
    );

    canvas.save();
    canvas.clipPath(body);
    // Musterung
    switch (shape) {
      case FishShape.perch:
        final p = Paint()..color = _dark.withValues(alpha: 0.55);
        for (var i = 0; i < 6; i++) {
          final x = w * (0.3 + i * 0.085);
          canvas.drawRect(Rect.fromLTWH(x, cy - bh * 0.55, w * 0.03, bh * 0.75), p);
        }
      case FishShape.pike:
        final p = Paint()..color = _light.withValues(alpha: 0.5);
        final rnd = math.Random(7);
        for (var i = 0; i < 18; i++) {
          canvas.drawOval(
              Rect.fromCenter(
                  center: Offset(w * (0.25 + rnd.nextDouble() * 0.55), cy + bh * (rnd.nextDouble() - 0.6) * 0.6),
                  width: w * 0.04,
                  height: h * 0.025),
              p);
        }
      case FishShape.trout:
        final rnd = math.Random(3);
        for (var i = 0; i < 14; i++) {
          final red = i % 3 == 0;
          canvas.drawCircle(
            Offset(w * (0.28 + rnd.nextDouble() * 0.5), cy + bh * (rnd.nextDouble() - 0.65) * 0.7),
            w * (red ? 0.012 : 0.01),
            Paint()..color = red ? const Color(0xFFD9483B) : _dark.withValues(alpha: 0.7),
          );
        }
      case FishShape.mackerel:
        final p = Paint()
          ..color = _dark.withValues(alpha: 0.7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.012;
        for (var i = 0; i < 7; i++) {
          final x = w * (0.28 + i * 0.075);
          final path = Path()
            ..moveTo(x, cy - bh * 0.5)
            ..quadraticBezierTo(x + w * 0.03, cy - bh * 0.3, x, cy - bh * 0.08);
          canvas.drawPath(path, p);
        }
      case FishShape.carp:
        final p = Paint()
          ..color = _dark.withValues(alpha: 0.25)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8;
        for (var r = 0; r < 4; r++) {
          for (var i = 0; i < 7; i++) {
            canvas.drawArc(
                Rect.fromCircle(center: Offset(w * (0.3 + i * 0.07), cy - bh * 0.3 + r * bh * 0.18), radius: w * 0.03),
                -math.pi / 2,
                math.pi,
                false,
                p);
          }
        }
      case FishShape.sturgeon:
        final p = Paint()..color = _light.withValues(alpha: 0.7);
        for (var i = 0; i < 9; i++) {
          canvas.drawCircle(Offset(w * (0.25 + i * 0.075), cy - bh * 0.32), w * 0.012, p);
          canvas.drawCircle(Offset(w * (0.28 + i * 0.07), cy + bh * 0.05), w * 0.009, p);
        }
      default:
        break;
    }
    // Glanzlicht
    canvas.drawOval(
      Rect.fromLTWH(w * 0.35, cy - bh * 0.38, w * 0.35, bh * 0.18),
      Paint()..color = Colors.white.withValues(alpha: 0.16),
    );
    canvas.restore();

    // Kiemenbogen
    canvas.drawArc(
      Rect.fromCircle(center: Offset(noseX - w * 0.2, cy), radius: bh * 0.34),
      -0.9,
      1.8,
      false,
      Paint()
        ..color = _dark.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, w * 0.008),
    );
    // Brustflosse
    final pec = Path()
      ..moveTo(noseX - w * 0.2, cy + bh * 0.12)
      ..lineTo(noseX - w * 0.3, cy + bh * 0.3)
      ..lineTo(noseX - w * 0.24, cy + bh * 0.08)
      ..close();
    canvas.drawPath(pec, Paint()..color = _dark.withValues(alpha: 0.5));

    // Barteln
    if (shape == FishShape.catfish || shape == FishShape.carp || shape == FishShape.barbel || shape == FishShape.cod) {
      final p = Paint()
        ..color = _dark
        ..strokeWidth = math.max(1, w * 0.008)
        ..style = PaintingStyle.stroke;
      final len = shape == FishShape.catfish ? 0.22 : 0.07;
      final path = Path()
        ..moveTo(noseX - w * 0.03, cy + bh * 0.08)
        ..quadraticBezierTo(noseX, cy + bh * 0.4, noseX - w * len, cy + bh * (shape == FishShape.catfish ? 0.75 : 0.45));
      canvas.drawPath(path, p);
    }

    // Auge
    final eyeR = math.max(2.0, h * (shape == FishShape.catfish ? 0.035 : 0.06));
    final eye = Offset(noseX - w * (shape == FishShape.pike ? 0.11 : 0.085), cy - bh * 0.12);
    canvas.drawCircle(eye, eyeR, Paint()..color = Colors.white);
    canvas.drawCircle(eye, eyeR * 0.6, Paint()..color = const Color(0xFF111111));
    canvas.drawCircle(eye.translate(-eyeR * 0.2, -eyeR * 0.25), eyeR * 0.18, Paint()..color = Colors.white);
  }

  void _paintEel(Canvas canvas, Size size, {required double thickness, bool lamprey = false}) {
    final w = size.width;
    final h = size.height;
    final cy = h * 0.5;
    final path = Path()..moveTo(w * 0.04, cy + h * 0.06);
    path.cubicTo(w * 0.25, cy - h * 0.28, w * 0.45, cy + h * 0.28, w * 0.65, cy);
    path.quadraticBezierTo(w * 0.8, cy - h * 0.14, w * 0.94, cy - h * 0.04);
    final fin = Paint()
      ..color = _dark.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = h * thickness * 1.5;
    canvas.drawPath(path, fin);
    final body = Paint()
      ..shader = LinearGradient(colors: [_dark, color, _light]).createShader(Offset.zero & size)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = h * thickness;
    canvas.drawPath(path, body);
    final eye = Offset(w * 0.9, cy - h * 0.07);
    canvas.drawCircle(eye, h * 0.04, Paint()..color = Colors.white);
    canvas.drawCircle(eye, h * 0.025, Paint()..color = Colors.black);
    if (lamprey) {
      for (var i = 0; i < 7; i++) {
        canvas.drawCircle(Offset(w * (0.78 - i * 0.025), cy - h * 0.02), h * 0.012, Paint()..color = _dark);
      }
    }
  }

  void _paintFlat(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final c = Offset(w * 0.55, h * 0.5);
    final fringe = Paint()..color = _dark.withValues(alpha: 0.6);
    canvas.drawOval(Rect.fromCenter(center: c, width: w * 0.78, height: h * 0.86), fringe);
    final tail = Path()
      ..moveTo(w * 0.18, h * 0.5)
      ..lineTo(w * 0.03, h * 0.28)
      ..lineTo(w * 0.03, h * 0.72)
      ..close();
    canvas.drawPath(tail, fringe);
    final bodyRect = Rect.fromCenter(center: c, width: w * 0.66, height: h * 0.68);
    canvas.drawOval(
      bodyRect,
      Paint()..shader = RadialGradient(colors: [_light, color, _dark], stops: const [0, 0.6, 1]).createShader(bodyRect),
    );
    final rnd = math.Random(5);
    for (var i = 0; i < 10; i++) {
      canvas.drawCircle(
        Offset(c.dx + (rnd.nextDouble() - 0.5) * w * 0.45, c.dy + (rnd.nextDouble() - 0.5) * h * 0.45),
        w * 0.014,
        Paint()..color = const Color(0xFFE57A3B).withValues(alpha: 0.7),
      );
    }
    for (final dy in [-0.1, 0.02]) {
      final e = Offset(w * 0.8, h * (0.42 + dy));
      canvas.drawCircle(e, h * 0.045, Paint()..color = Colors.white);
      canvas.drawCircle(e, h * 0.028, Paint()..color = Colors.black);
    }
  }

  void _paintCrayfish(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cy = h * 0.55;
    final shell = Paint()
      ..shader = LinearGradient(colors: [_dark, color, _light], begin: Alignment.topCenter, end: Alignment.bottomCenter)
          .createShader(Offset.zero & size);
    // Schwanzsegmente
    for (var i = 0; i < 5; i++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(w * (0.1 + i * 0.07), cy - h * 0.12, w * 0.075, h * 0.24), Radius.circular(h * 0.06)),
        shell,
      );
    }
    final fan = Path()
      ..moveTo(w * 0.12, cy - h * 0.1)
      ..lineTo(w * 0.02, cy - h * 0.2)
      ..lineTo(w * 0.02, cy + h * 0.2)
      ..lineTo(w * 0.12, cy + h * 0.1)
      ..close();
    canvas.drawPath(fan, Paint()..color = _dark);
    // Kopfbruststück
    canvas.drawOval(Rect.fromLTWH(w * 0.44, cy - h * 0.16, w * 0.3, h * 0.32), shell);
    // Scheren
    final claw = Paint()..color = _dark;
    for (final s in [-1.0, 1.0]) {
      final arm = Path()
        ..moveTo(w * 0.7, cy + s * h * 0.1)
        ..quadraticBezierTo(w * 0.8, cy + s * h * 0.3, w * 0.86, cy + s * h * 0.3);
      canvas.drawPath(
          arm,
          Paint()
            ..color = _dark
            ..style = PaintingStyle.stroke
            ..strokeWidth = h * 0.05);
      canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.9, cy + s * h * 0.3), width: w * 0.12, height: h * 0.14), claw);
    }
    // Fühler
    final ant = Paint()
      ..color = _dark
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(w * 0.74, cy - h * 0.04), Offset(w * 0.98, cy - h * 0.38), ant);
    canvas.drawLine(Offset(w * 0.74, cy + h * 0.02), Offset(w * 0.99, cy - h * 0.2), ant);
  }

  @override
  bool shouldRepaint(FishPainter old) => old.shape != shape || old.color != color;
}
