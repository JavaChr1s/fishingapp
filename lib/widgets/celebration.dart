import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import 'fish_icon.dart';

/// "Petri Heil!"-Animation nach dem Speichern eines Fangs.
Future<void> showCelebration(BuildContext context, {required String speciesId, required String title, String? subtitle}) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Schließen',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 250),
    pageBuilder: (context, _, _) => _Celebration(speciesId: speciesId, title: title, subtitle: subtitle),
  );
}

class _Celebration extends StatefulWidget {
  const _Celebration({required this.speciesId, required this.title, this.subtitle});
  final String speciesId;
  final String title;
  final String? subtitle;

  @override
  State<_Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<_Celebration> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))
    ..forward().whenComplete(() {
      if (mounted) Navigator.of(context).maybePop();
    });
  final _particles = List.generate(70, (i) => _Particle(math.Random(i)));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).maybePop(),
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          final pop = Curves.elasticOut.transform((t * 1.6).clamp(0, 1));
          return Stack(
            children: [
              Positioned.fill(child: CustomPaint(painter: _ConfettiPainter(_particles, t))),
              Center(
                child: Transform.scale(
                  scale: 0.6 + 0.4 * pop,
                  child: Material(
                    color: Colors.transparent,
                    child: Container(
                      padding: const EdgeInsets.all(28),
                      margin: const EdgeInsets.all(40),
                      decoration: BoxDecoration(gradient: AppColors.heroGradient, borderRadius: BorderRadius.circular(32)),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Transform.rotate(angle: math.sin(t * math.pi * 6) * 0.08, child: FishIcon(speciesId: widget.speciesId, size: 70)),
                          const SizedBox(height: 16),
                          Text(widget.title,
                              style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: Colors.white)),
                          if (widget.subtitle != null) ...[
                            const SizedBox(height: 6),
                            Text(widget.subtitle!,
                                textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 16)),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Particle {
  _Particle(math.Random r)
      : x = r.nextDouble(),
        speed = 0.5 + r.nextDouble(),
        drift = (r.nextDouble() - 0.5) * 0.3,
        size = 4 + r.nextDouble() * 6,
        rot = r.nextDouble() * math.pi,
        color = [AppColors.coral, AppColors.sun, AppColors.lagoon, AppColors.ok, Colors.white][r.nextInt(5)];
  final double x, speed, drift, size, rot;
  final Color color;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.particles, this.t);
  final List<_Particle> particles;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      final y = -20 + t * p.speed * size.height * 1.2;
      final x = (p.x + p.drift * t) * size.width;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.rot + t * 8 * p.speed);
      canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.5),
          Paint()..color = p.color.withValues(alpha: (1 - t * 0.6)));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
