import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/rig.dart';

/// Wie die Montage im Wasser liegt. Bestimmt die Szene der Illustration.
enum RigScene {
  /// Pose an der Oberfläche, Köder darunter.
  float,

  /// Senkrecht ins Wasser (Dropshot, Pilker, Paternoster).
  vertical,

  /// Schräg zum Grund, Blei liegt, Vorfach am Boden entlang.
  bottom,

  /// Wurfgewicht im Mittelwasser, langes Vorfach dahinter.
  trail,

  /// Kunstköder wird über den Grund geführt.
  lure,

  /// Fliege treibt auf der Oberfläche.
  surface,

  /// Feste Positionen aus [RigPart.at].
  custom,
}

RigScene sceneFor(Rig rig) {
  if (rig.parts.every((p) => p.at != null)) return RigScene.custom;
  final kinds = rig.parts.map((p) => p.kind).toSet();
  if (kinds.contains(RigPartKind.sbirolino)) return RigScene.trail;
  if (kinds.any(_isFloat)) return RigScene.float;
  if (kinds.contains(RigPartKind.sinkerDropshot) || kinds.contains(RigPartKind.pilker)) return RigScene.vertical;
  if (rig.id == 'heringspaternoster') return RigScene.vertical;
  if (rig.id == 'trockenfliege') return RigScene.surface;
  if (kinds.contains(RigPartKind.jighead) || kinds.contains(RigPartKind.spinner) || rig.id == 'texas') return RigScene.lure;
  return RigScene.bottom;
}

bool _isFloat(RigPartKind k) =>
    k == RigPartKind.slidingFloat || k == RigPartKind.fixedFloat || k == RigPartKind.waggler || k == RigPartKind.indicator;

bool _isAnchorSinker(RigPartKind k) =>
    k == RigPartKind.sinkerSliding || k == RigPartKind.sinkerFixed || k == RigPartKind.feeder || k == RigPartKind.method || k == RigPartKind.sbirolino;

/// Köder und Haar hängen am vorherigen Bauteil und bekommen keinen eigenen Platz.
bool _isAttached(List<RigPart> parts, int i) {
  final k = parts[i].kind;
  if (k != RigPartKind.hair && k != RigPartKind.softbait) return false;
  if (i == 0) return false;
  final p = parts[i - 1].kind;
  return p == RigPartKind.hook || p == RigPartKind.jighead || p == RigPartKind.hair;
}

/// Wie Haken und Köder gezeichnet werden.
enum _Terminal { hanging, lying, jig, offset, dropshot, lure }

enum _Bait { none, worm, maggots, corn, dough, fish, strip, bundle }

_Bait _baitOf(String label) {
  final l = label.toLowerCase();
  if (l.contains('köderfisch')) return _Bait.fish;
  if (l.contains('fischfetzen')) return _Bait.strip;
  if (l.contains('bündel')) return _Bait.bundle;
  if (l.contains('wurm')) return _Bait.worm;
  if (l.contains('made')) return _Bait.maggots;
  if (l.contains('mais')) return _Bait.corn;
  if (l.contains('teig')) return _Bait.dough;
  return _Bait.none;
}

const _ink = Color(0xFF22323A);
const _badge = Color(0xFF0B2A33);

/// Nummer eines Bauteils, wie sie in Skizze, Teileliste und Schritten erscheint.
class RigNumber extends StatelessWidget {
  const RigNumber(this.number, {super.key, this.size = 22});
  final int number;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: _badge, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.5)),
        child: Text('$number', style: TextStyle(color: Colors.white, fontSize: size * 0.52, fontWeight: FontWeight.w700, height: 1)),
      );
}

/// Illustration einer Montage im Wasser: Himmel, Oberfläche, Grund und alle
/// Bauteile an ihrem Platz. Außer in [compact] trägt jedes Bauteil seine Nummer.
class RigDiagram extends StatelessWidget {
  const RigDiagram({super.key, required this.rig, this.compact = false, this.height});
  final Rig rig;

  /// Kleine Vorschau ohne Nummern, z. B. in Listen.
  final bool compact;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final scene = sceneFor(rig);
    final h = height ??
        (compact
            ? 90.0
            : switch (scene) {
                RigScene.float => 400.0,
                RigScene.vertical || RigScene.custom => 350.0,
                RigScene.surface => 230.0,
                _ => 290.0,
              });
    return Semantics(
      label: 'Skizze: ${rig.name}',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(compact ? 12 : 18),
        child: SizedBox(
          height: h,
          width: double.infinity,
          child: CustomPaint(
            painter: _RigScenePainter(
              rig: rig,
              scene: scene,
              compact: compact,
              accent: Theme.of(context).colorScheme.primary,
              numberStyle: Theme.of(context).textTheme.labelMedium!,
            ),
          ),
        ),
      ),
    );
  }
}

/// Nahansicht: wie Köder und Haken sitzen.
class RigCloseUp extends StatelessWidget {
  const RigCloseUp({super.key, required this.rig, this.height = 170});
  final Rig rig;
  final double height;

  /// Hat die Montage ein Bauteil, bei dem sich eine Nahansicht lohnt?
  static bool available(Rig rig) => rig.detail != null && _terminalIndex(rig.parts) >= 0;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Nahansicht: ${rig.detail ?? rig.name}',
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: CustomPaint(
              painter: _CloseUpPainter(rig: rig, accent: Theme.of(context).colorScheme.primary, numberStyle: Theme.of(context).textTheme.labelMedium!),
            ),
          ),
        ),
      );
}

int _terminalIndex(List<RigPart> parts) => parts.lastIndexWhere((p) =>
    p.kind == RigPartKind.hook || p.kind == RigPartKind.jighead || p.kind == RigPartKind.fly || p.kind == RigPartKind.spinner);

_Terminal _terminalStyle(List<RigPart> parts, int i, {required bool lying}) {
  final k = parts[i].kind;
  if (k == RigPartKind.jighead) return _Terminal.jig;
  if (k != RigPartKind.hook) return _Terminal.lure;
  final next = i + 1 < parts.length ? parts[i + 1].kind : null;
  if (next == RigPartKind.softbait) {
    final inline = parts.skip(i + 2).any((p) => !p.kind.isSegment);
    return inline ? _Terminal.dropshot : _Terminal.offset;
  }
  return lying ? _Terminal.lying : _Terminal.hanging;
}

// ---------------------------------------------------------------- Layout

class _Node {
  _Node(this.part);

  /// Index des Bauteils, -1 für die Verbindung zweier Schnurabschnitte.
  final int part;

  /// Bei einer Verbindung: der Schnurabschnitt, der hier endet.
  int seg = -1;
  double fixedGap = 0;
  double flex = 0;
  Offset pos = Offset.zero;
  double rot = 0;
  bool branch = false;
}

class _Layout {
  final nodes = <_Node>[];

  /// Für Schnurabschnitte: Knoten davor (-1 = Rutenspitze) und danach.
  final segA = <int, int>{};
  final segB = <int, int>{};

  /// Für anhängende Bauteile: Index des Trägers.
  final host = <int, int>{};
  final waypoints = <Offset>[];
  Offset rodTip = Offset.zero;

  int nodeOf(int part) => nodes.indexWhere((n) => n.part == part);

  List<Offset> get polyline => [rodTip, ...waypoints, for (final n in nodes) if (!n.branch) n.pos];
}

double? _tightGap(RigPartKind a, RigPartKind b) => switch ((a, b)) {
      (RigPartKind.stopper, RigPartKind.bead) => 7,
      (RigPartKind.sinkerSliding, RigPartKind.bead) => 14,
      (RigPartKind.sinkerSliding, RigPartKind.swivel) => 18,
      (RigPartKind.bead, RigPartKind.swivel) => 10,
      (RigPartKind.bead, RigPartKind.hook) => 6,
      (RigPartKind.sinkerFixed, RigPartKind.swivel) => 15,
      (RigPartKind.feeder, RigPartKind.swivel) => 24,
      (RigPartKind.sbirolino, RigPartKind.bead) => 21,
      (RigPartKind.swivel, RigPartKind.spinner) => 16,
      (RigPartKind.swivel, RigPartKind.pilker) => 16,
      _ => null,
    };

// ---------------------------------------------------------------- Szene

class _RigScenePainter extends CustomPainter {
  _RigScenePainter({required this.rig, required this.scene, required this.compact, required this.accent, required this.numberStyle});

  final Rig rig;
  final RigScene scene;
  final bool compact;
  final Color accent;
  final TextStyle numberStyle;

  List<RigPart> get parts => rig.parts;
  double get s => compact ? 0.55 : 1.4;

  static const _sky1 = Color(0xFFEAF7F8);
  static const _sky2 = Color(0xFFCDEBEE);
  static const _water1 = Color(0xFF8FD3D0);
  static const _water2 = Color(0xFF237C88);
  static const _sand = Color(0xFFDCC79C);
  static const _sandDark = Color(0xFFBCA273);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final surfaceY = h *
        switch (scene) {
          RigScene.surface => 0.45,
          RigScene.float => compact ? 0.24 : 0.22,
          _ => 0.2,
        };
    final bottomY = h * (compact ? 0.84 : 0.87);

    _background(canvas, size, surfaceY, bottomY);
    final lay = _layout(size, surfaceY, bottomY);
    final art = _Art(canvas, accent);

    if (scene == RigScene.lure && !compact) _hopTrail(canvas, lay.nodes.last.pos, bottomY, w);
    if (!compact) art.rod(lay.rodTip);

    // Schnur von der Rute bis zum letzten Bauteil. Jeder Abschnitt trägt die
    // Farbe des Schnurstücks, zu dem er gehört (Hauptschnur, Vorfach, Stahl).
    var from = lay.rodTip;
    var style = _lineStyle(parts.first);
    if (lay.waypoints.isNotEmpty) {
      final path = Path()..moveTo(from.dx, from.dy);
      for (final p in lay.waypoints) {
        path.lineTo(p.dx, p.dy);
      }
      _strokeLine(canvas, path, style.$1, style.$2);
      from = lay.waypoints.last;
    }
    for (final n in lay.nodes) {
      if (n.branch) continue;
      final seg = n.part < 0 ? n.seg : parts.sublist(0, n.part).lastIndexWhere((p) => p.kind.isSegment);
      if (seg >= 0) style = _lineStyle(parts[seg]);
      _strokeLine(canvas, Path()..moveTo(from.dx, from.dy)..lineTo(n.pos.dx, n.pos.dy), style.$1, style.$2);
      from = n.pos;
    }
    // Verbindungsknoten zwischen zwei Schnurabschnitten.
    for (final n in lay.nodes.where((n) => n.part < 0)) {
      canvas.drawCircle(n.pos, 2.2 * s, Paint()..color = _ink);
    }
    // Sollbruchstelle zu einem abzweigenden Blei.
    for (var ni = 0; ni < lay.nodes.length; ni++) {
      final n = lay.nodes[ni];
      if (!n.branch || ni == 0) continue;
      _strokeLine(canvas, Path()..moveTo(lay.nodes[ni - 1].pos.dx, lay.nodes[ni - 1].pos.dy)..lineTo(n.pos.dx, n.pos.dy), const Color(0xFFF5F5F5), 1);
    }

    for (final n in lay.nodes) {
      if (n.part < 0) continue;
      _drawPart(canvas, art, lay, n);
    }

    if (!compact) _markers(canvas, size, lay);
  }

  (Offset, Offset) _segmentEnds(_Layout lay, int i) {
    final b = lay.segB[i]!;
    var a = lay.segA[i]!;
    while (a >= 0 && lay.nodes[a].branch) {
      a--;
    }
    final start = a < 0 ? (lay.waypoints.isEmpty ? lay.rodTip : lay.waypoints.last) : lay.nodes[a].pos;
    return (start, lay.nodes[b].pos);
  }

  (Color, double) _lineStyle(RigPart p) {
    final l = p.label.toLowerCase();
    final thin = compact ? 0.75 : 1.0;
    if (p.kind == RigPartKind.wireLeader) return (const Color(0xFF6B7680), 2.4 * thin);
    if (l.contains('fliegenschnur')) return (const Color(0xFFF2B134), 3.2 * thin);
    if (p.kind == RigPartKind.leader) {
      if (l.contains('geflochten')) return (const Color(0xFF5D4E37), 2.2 * thin);
      return (const Color(0xFFF4FDFF), 1.9 * thin);
    }
    if (l.contains('geflecht') || l.contains('geflochten')) return (const Color(0xFF3E7A3A), 1.7 * thin);
    return (const Color(0xFF34454E), 1.5 * thin);
  }

  void _strokeLine(Canvas c, Path path, Color color, double width) {
    c.drawPath(path, Paint()
      ..color = _ink.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width + 1.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round);
    c.drawPath(path, Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round);
  }

  // ------------------------------------------------------------ Hintergrund

  void _background(Canvas c, Size sz, double surfaceY, double bottomY) {
    final sky = Rect.fromLTWH(0, 0, sz.width, surfaceY);
    c.drawRect(sky, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_sky1, _sky2]).createShader(sky));
    final water = Rect.fromLTWH(0, surfaceY, sz.width, sz.height - surfaceY);
    c.drawRect(water, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_water1, _water2]).createShader(water));

    // Lichtstreifen im Wasser
    final ray = Paint()..color = Colors.white.withValues(alpha: 0.06);
    for (var i = 0; i < 4; i++) {
      final x = sz.width * (0.1 + i * 0.26);
      c.drawPath(
        Path()
          ..moveTo(x, surfaceY)
          ..lineTo(x + sz.width * 0.05, surfaceY)
          ..lineTo(x + sz.width * 0.13, bottomY)
          ..lineTo(x + sz.width * 0.06, bottomY)
          ..close(),
        ray,
      );
    }

    // Wellige Oberfläche
    final wave = Path()..moveTo(0, surfaceY);
    for (double x = 0; x <= sz.width; x += 6) {
      wave.lineTo(x, surfaceY + math.sin(x / 14) * 1.5);
    }
    c.drawPath(wave, Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = compact ? 1.2 : 2);

    // Grund mit Sand, Steinen und Pflanzen
    final ground = Path()..moveTo(0, bottomY);
    for (double x = 0; x <= sz.width; x += 8) {
      ground.lineTo(x, bottomY + math.sin(x / 37) * 3 + math.cos(x / 13) * 1.2);
    }
    ground
      ..lineTo(sz.width, sz.height)
      ..lineTo(0, sz.height)
      ..close();
    c.drawPath(ground, Paint()..color = _sand);
    final rnd = math.Random(7);
    for (var i = 0; i < (compact ? 5 : 16); i++) {
      final x = rnd.nextDouble() * sz.width;
      final y = bottomY + 6 + rnd.nextDouble() * math.max(1, sz.height - bottomY - 9);
      c.drawOval(Rect.fromCenter(center: Offset(x, y), width: 4 + rnd.nextDouble() * 7, height: 2.5 + rnd.nextDouble() * 3), Paint()..color = _sandDark);
    }
    if (!compact) {
      final weed = Paint()
        ..color = const Color(0xFF2F6F4A).withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3;
      for (final (x, hgt, lean) in [(sz.width * 0.035, 40.0, 8.0), (sz.width * 0.07, 26.0, -6.0), (sz.width * 0.955, 46.0, -9.0), (sz.width * 0.985, 30.0, 6.0)]) {
        c.drawPath(
          Path()
            ..moveTo(x, bottomY + 3)
            ..quadraticBezierTo(x + lean, bottomY - hgt / 2, x - lean / 3, bottomY - hgt),
          weed,
        );
      }
    }
  }

  void _hopTrail(Canvas c, Offset lure, double bottomY, double w) {
    final dash = Paint()
      ..color = Colors.white.withValues(alpha: 0.7)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    // Die Bahn, auf der der Köder gleich weiterhüpft (zur Rute hin).
    var x = lure.dx - 16 * s;
    final path = Path()..moveTo(x, lure.dy + 4 * s);
    for (final hop in [40.0, 34.0]) {
      final nx = x - hop;
      path.quadraticBezierTo((x + nx) / 2, bottomY - 58, nx, bottomY - 5);
      x = nx;
      path.moveTo(x, bottomY - 5);
    }
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 7) {
        c.drawPath(m.extractPath(d, d + 3.5), dash);
      }
    }
  }

  // ------------------------------------------------------------ Anordnung

  double _tailLength(_Terminal? t, RigPart? p) => switch (t) {
        _Terminal.jig => 60,
        _Terminal.offset => 66,
        _Terminal.dropshot => 60,
        _Terminal.lying => p != null && _baitOf(p.label) == _Bait.fish ? 66 : 44,
        _Terminal.lure => 58,
        _ => 26,
      };

  void _run(List<_Node> ns, int from, int to, Offset a, Offset b, {bool stretch = false, double? lead, double unit = 30}) {
    if (from > to) return;
    final total = (b - a).distance;
    final dir = total == 0 ? Offset.zero : (b - a) / total;
    final gaps = <double>[];
    final flex = <double>[];
    var fixed = 0.0, flexSum = 0.0;
    for (var i = from; i <= to; i++) {
      var f = ns[i].flex;
      var g = ns[i].fixedGap * s;
      if (i == from && lead != null) {
        f = lead;
        g = 0;
      }
      flex.add(f);
      gaps.add(g);
      fixed += g;
      flexSum += f;
    }
    var u = unit * s;
    if (flexSum > 0) {
      final fit = (total - fixed) / flexSum;
      if (stretch || fit < u) u = math.max(fit, 3);
    }
    var d = 0.0;
    for (var i = from; i <= to; i++) {
      d += gaps[i - from] + flex[i - from] * u;
      ns[i].pos = a + dir * d;
    }
  }

  _Layout _layout(Size size, double surfaceY, double bottomY) {
    final w = size.width;
    final lay = _Layout();
    final ns = lay.nodes;

    // Knoten aufbauen: Bauteile bekommen einen Platz, Schnurabschnitte
    // spannen sich dazwischen, Köder hängen an ihrem Haken.
    int? openSeg;
    int? lastPoint;
    for (var i = 0; i < parts.length; i++) {
      final k = parts[i].kind;
      if (k.isSegment) {
        if (openSeg != null) {
          final j = _Node(-1)
            ..flex = parts[openSeg].span
            ..seg = openSeg;
          ns.add(j);
          lay.segB[openSeg] = ns.length - 1;
        }
        lay.segA[i] = ns.length - 1;
        openSeg = i;
        continue;
      }
      if (_isAttached(parts, i) && lastPoint != null) {
        lay.host[i] = lastPoint;
        continue;
      }
      final n = _Node(i);
      if (openSeg != null) {
        n.flex = parts[openSeg].span;
        lay.segB[openSeg] = ns.length;
        openSeg = null;
      } else if (lastPoint != null) {
        final tight = _tightGap(parts[lastPoint].kind, k);
        if (tight != null) {
          n.fixedGap = tight;
        } else {
          n.flex = 1;
        }
      } else {
        n.flex = 1;
      }
      ns.add(n);
      lastPoint = i;
    }

    final ti = _terminalIndex(parts);
    final lyingScene = scene == RigScene.bottom || scene == RigScene.trail;
    final term = ti < 0 ? null : _terminalStyle(parts, ti, lying: lyingScene);
    final tail = _tailLength(term, ti < 0 ? null : parts[ti]) * s;
    final top = compact ? 4.0 : 16.0;

    switch (scene) {
      case RigScene.float:
        final x = w * (compact ? 0.5 : 0.42);
        lay.rodTip = Offset(compact ? x - 12 : w * 0.09, top);
        final fi = ns.indexWhere((n) => n.part >= 0 && _isFloat(parts[n.part].kind));
        final fk = parts[ns[fi].part].kind;
        final (double fTop, double fBottom) = switch (fk) {
          RigPartKind.waggler => (-60, 6),
          RigPartKind.indicator => (-7, 7),
          RigPartKind.fixedFloat => (-27, 38),
          _ => (-25, 38),
        };
        final anchorY = fk == RigPartKind.waggler ? surfaceY + 46 * s : surfaceY;
        ns[fi].pos = Offset(x, anchorY);
        if (fk == RigPartKind.waggler) {
          lay.waypoints.add(Offset(x - 62 * s, surfaceY + 6 * s));
        }
        // Stopper und Perle sitzen direkt auf der Pose.
        var y = anchorY + fTop * s - 4 * s;
        for (var i = fi - 1; i >= 0; i--) {
          if (ns[i].part >= 0) {
            ns[i].pos = Offset(x, y);
            y -= 8 * s;
          } else {
            ns[i].pos = Offset.lerp(lay.rodTip, Offset(x, anchorY + fTop * s), 0.55)!;
          }
        }
        final lift = (parts.last.kind == RigPartKind.fly ? 34 : (term == _Terminal.hanging && _baitOf(parts[ti].label) == _Bait.fish ? 46 : 40)) * s;
        _run(ns, fi + 1, ns.length - 1, Offset(x, anchorY + fBottom * s), Offset(x, bottomY - lift), stretch: true);
      case RigScene.vertical:
        final x = w * (compact ? 0.42 : 0.4);
        lay.rodTip = Offset(compact ? x : x - w * 0.16, top);
        if (!compact) lay.waypoints.add(Offset(x, surfaceY - 4));
        final endLift = switch (parts.last.kind) {
          RigPartKind.sinkerDropshot => 28,
          RigPartKind.pilker => 56,
          _ => 26,
        };
        _run(ns, 0, ns.length - 1, Offset(x, surfaceY + 6), Offset(x, bottomY - endLift * s), stretch: true, lead: parts.last.kind == RigPartKind.pilker ? 0.6 : 1);
      case RigScene.bottom:
      case RigScene.trail:
        final si = ns.indexWhere((n) => n.part >= 0 && _isAnchorSinker(parts[n.part].kind));
        final trail = scene == RigScene.trail;
        lay.rodTip = Offset(w * (compact ? 0.06 : 0.09), top);
        final clip = si >= 0 && parts[ns[si].part].label.toLowerCase().contains('clip');
        final sinker = trail ? Offset(w * 0.3, surfaceY + (bottomY - surfaceY) * 0.42) : Offset(w * (clip ? 0.3 : 0.3), bottomY - (clip ? 19 : 9) * s);
        // Sitzt das Blei ganz am Ende (Paternoster), liegt die ganze Montage
        // ab dem ersten Bauteil am Grund.
        final anchor = si < 0 ? ns.length - 1 : (si == ns.length - 1 && si > 0 ? 0 : si);
        ns[anchor].pos = sinker;
        if (anchor > 0) {
          _run(ns, 0, anchor - 1, lay.rodTip, Offset.lerp(lay.rodTip, sinker, 0.8)!, stretch: true, lead: 3);
        }
        final floating = parts.last.kind == RigPartKind.softbait && parts.last.label.toLowerCase().contains('schwimm');
        final end = Offset(w - (compact ? 6 : 12) - tail, trail ? sinker.dy + 26 * s : bottomY - (floating ? 22 : 7) * s);
        _run(ns, anchor + 1, ns.length - 1, sinker, end, stretch: trail || anchor != si, unit: 30);
      case RigScene.lure:
        lay.rodTip = Offset(w * (compact ? 0.06 : 0.09), top);
        final lure = Offset(compact ? w * 0.34 : math.min(w * 0.56, w - 16 - tail), bottomY - (term == _Terminal.offset ? 12 : 30) * s);
        _run(ns, 0, ns.length - 1, lay.rodTip, lure, stretch: true, lead: 4);
      case RigScene.surface:
        lay.rodTip = Offset(w * 0.07, top);
        lay.waypoints.add(Offset(w * 0.2, surfaceY - 1));
        _run(ns, 0, ns.length - 1, lay.waypoints.last, Offset(w * 0.86, surfaceY - 1), stretch: true, lead: 1.2);
      case RigScene.custom:
        lay.rodTip = Offset(w * 0.09, top);
        for (var ni = 0; ni < ns.length; ni++) {
          final n = ns[ni];
          final at = parts[n.part].at!;
          n.pos = Offset(w * at.$1, size.height * at.$2);
          if (ni > 0 && parts[n.part].kind == RigPartKind.sinkerFixed && parts[ns[ni - 1].part].kind == RigPartKind.swivel) n.branch = true;
        }
    }

    // Ausrichtung entlang der Schnur.
    final line = lay.polyline;
    for (final n in ns) {
      if (n.part < 0) continue;
      final k = parts[n.part].kind;
      Offset prev;
      if (n.branch) {
        prev = ns[ns.indexOf(n) - 1].pos;
      } else {
        final idx = line.indexOf(n.pos);
        prev = idx > 0 ? line[idx - 1] : lay.rodTip;
      }
      final d = n.pos - prev;
      final along = d.distance < 0.01 ? 0.0 : math.atan2(d.dy, d.dx) - math.pi / 2;
      n.rot = switch (k) {
        RigPartKind.slidingFloat || RigPartKind.fixedFloat || RigPartKind.waggler || RigPartKind.indicator => 0,
        RigPartKind.subFloat || RigPartKind.pilker || RigPartKind.jighead || RigPartKind.spinner || RigPartKind.sideHooks || RigPartKind.sinkerDropshot => 0,
        RigPartKind.fly => 0,
        RigPartKind.hook => switch (_terminalStyle(parts, n.part, lying: lyingScene)) {
            _Terminal.offset || _Terminal.dropshot => 0,
            _Terminal.lying => -math.pi / 2,
            _ => scene == RigScene.custom ? 0 : along,
          },
        RigPartKind.sinkerFixed || RigPartKind.feeder || RigPartKind.method || RigPartKind.sinkerSliding
            when scene == RigScene.bottom && _isAnchorSinker(k) =>
          -math.pi / 2,
        RigPartKind.sinkerFixed when scene == RigScene.vertical || n.branch => 0,
        _ => along,
      };
    }
    return lay;
  }

  // ------------------------------------------------------------ Bauteile

  void _drawPart(Canvas c, _Art art, _Layout lay, _Node n) {
    final p = parts[n.part];
    final label = p.label.toLowerCase();
    if (p.kind == RigPartKind.sideHooks) {
      final idx = lay.polyline.indexOf(n.pos);
      final prev = idx > 0 ? lay.polyline[idx - 1] : lay.rodTip;
      final d = n.pos - prev;
      art.sideHooks(n.pos, d.distance == 0 ? const Offset(0, 1) : d / d.distance, label, s);
      return;
    }
    c.save();
    c.translate(n.pos.dx, n.pos.dy);
    c.rotate(n.rot);
    c.scale(s);
    final lyingScene = scene == RigScene.bottom || scene == RigScene.trail;
    switch (p.kind) {
      case RigPartKind.hook:
        final next = n.part + 1 < parts.length ? parts[n.part + 1] : null;
        art.terminal(_terminalStyle(parts, n.part, lying: lyingScene), label, attached: next != null && lay.host[n.part + 1] == n.part ? next.label.toLowerCase() : null);
      case RigPartKind.jighead:
        art.jig(withBait: n.part + 1 < parts.length && parts[n.part + 1].kind == RigPartKind.softbait);
      case RigPartKind.fly:
        label.contains('nymphe') ? art.nymph() : art.dryFly();
      default:
        art.part(p.kind, label);
    }
    c.restore();
  }

  // ------------------------------------------------------------ Nummern

  /// Punkt, auf den die Nummer zeigt (Mitte des Bauteils).
  Offset _anchorOf(_Layout lay, int i) {
    final p = parts[i];
    if (p.kind.isSegment) {
      if (p.at != null) return Offset.zero; // wird vom Aufrufer ersetzt
      final (a, b) = _segmentEnds(lay, i);
      if (i == 0) return Offset.lerp(lay.rodTip, lay.waypoints.isEmpty ? b : lay.waypoints.first, lay.waypoints.isEmpty ? 0.45 : 0.6)!;
      return Offset.lerp(a, b, 0.5)!;
    }
    final lyingScene = scene == RigScene.bottom || scene == RigScene.trail;
    final hostIdx = lay.host[i];
    if (hostIdx != null) {
      final n = lay.nodes[lay.nodeOf(_rootHost(lay, hostIdx))];
      final style = parts[n.part].kind == RigPartKind.jighead ? _Terminal.jig : _terminalStyle(parts, n.part, lying: lyingScene);
      final local = p.kind == RigPartKind.hair
          ? const Offset(1, 34)
          : switch (style) {
              _Terminal.jig => const Offset(34, 10),
              _Terminal.offset => const Offset(42, 0),
              _Terminal.dropshot => const Offset(40, -5),
              _ => const Offset(1, 34),
            };
      return n.pos + _rotate(local * s, n.rot);
    }
    final n = lay.nodes[lay.nodeOf(i)];
    final local = switch (p.kind) {
      RigPartKind.slidingFloat || RigPartKind.fixedFloat => const Offset(0, 10),
      RigPartKind.waggler => const Offset(0, -24),
      RigPartKind.sinkerDropshot => const Offset(0, 16),
      RigPartKind.pilker => const Offset(0, 20),
      RigPartKind.jighead => const Offset(1, 8),
      RigPartKind.spinner => const Offset(24, 0),
      RigPartKind.fly => const Offset(9, 4),
      RigPartKind.hook => switch (_terminalStyle(parts, i, lying: lyingScene)) {
          _Terminal.offset => const Offset(10, 8),
          _Terminal.dropshot => const Offset(9, 0),
          _ => const Offset(0, 11),
        },
      RigPartKind.sinkerFixed when p.label.toLowerCase().contains('clip') => const Offset(-11, -19),
      _ => Offset.zero,
    };
    return n.pos + _rotate(local * s, n.rot);
  }

  int _rootHost(_Layout lay, int i) {
    var h = i;
    while (lay.host[h] != null) {
      h = lay.host[h]!;
    }
    return h;
  }

  Offset _rotate(Offset o, double a) => Offset(o.dx * math.cos(a) - o.dy * math.sin(a), o.dx * math.sin(a) + o.dy * math.cos(a));

  void _markers(Canvas c, Size size, _Layout lay) {
    const r = 10.5;
    final line = lay.polyline;
    // Hindernisse: Schnurverlauf und alle Bauteile.
    final obstacles = <Offset>[];
    for (var i = 0; i < line.length - 1; i++) {
      final len = (line[i + 1] - line[i]).distance;
      for (double d = 0; d <= len; d += 9) {
        obstacles.add(Offset.lerp(line[i], line[i + 1], len == 0 ? 0 : d / len)!);
      }
    }
    final lyingScene = scene == RigScene.bottom || scene == RigScene.trail;
    for (final n in lay.nodes) {
      if (n.part < 0) continue;
      final p = parts[n.part];
      final baited = n.part + 1 < parts.length && lay.host[n.part + 1] == n.part;
      final List<Offset> extent = switch (p.kind) {
        RigPartKind.spinner => const [Offset(10, -9), Offset(22, -11), Offset(12, 0), Offset(26, 0), Offset(40, 0), Offset(52, 0), Offset(50, -8), Offset(50, 8)],
        RigPartKind.jighead => const [Offset(12, 8), Offset(24, 8), Offset(36, 8), Offset(46, 8), Offset(55, 2), Offset(55, 14), Offset(34, -5)],
        RigPartKind.slidingFloat || RigPartKind.fixedFloat => const [Offset(0, -22), Offset(0, -10), Offset(0, 4), Offset(0, 16), Offset(0, 30)],
        RigPartKind.waggler => const [Offset(0, -12), Offset(0, -26), Offset(0, -40), Offset(0, -54)],
        RigPartKind.pilker => const [Offset(0, 10), Offset(0, 22), Offset(0, 34), Offset(0, 46)],
        RigPartKind.sinkerDropshot => const [Offset(0, 10), Offset(0, 22)],
        RigPartKind.feeder => const [Offset(0, 12), Offset(0, 24)],
        RigPartKind.sinkerFixed when p.label.toLowerCase().contains('clip') => const [Offset(-11, -10), Offset(-11, -24)],
        RigPartKind.fly => const [Offset(6, -8), Offset(16, 2), Offset(8, 12)],
        RigPartKind.hook => switch (_terminalStyle(parts, n.part, lying: lyingScene)) {
            _Terminal.offset => const [Offset(10, 0), Offset(22, 0), Offset(34, 0), Offset(46, 0), Offset(58, 5), Offset(20, 8)],
            _Terminal.dropshot => const [Offset(20, -5), Offset(32, -5), Offset(44, -5), Offset(56, -5), Offset(18, -13)],
            _ => switch (_baitOf(p.label)) {
                _Bait.fish when lyingScene => const [Offset(-4, 24), Offset(-4, 36), Offset(-4, 48), Offset(-4, 60)],
                _Bait.fish => const [Offset(-16, 27), Offset(-4, 27), Offset(14, 27), Offset(24, 27)],
                _Bait.none => baited ? const [Offset(5, 20), Offset(1, 34)] : const [Offset(5, 20)],
                _ => const [Offset(5, 20), Offset(8, 32), Offset(-4, 40)],
              },
          },
        _ => const [],
      };
      for (final e in extent) {
        obstacles.add(n.pos + _rotate(e * s, n.rot));
      }
    }
    final anchors = <Offset>[];
    for (var i = 0; i < parts.length; i++) {
      var a = _anchorOf(lay, i);
      if (parts[i].kind.isSegment && parts[i].at != null) {
        final (p, q) = _segmentEnds(lay, i);
        a = Offset.lerp(p, q, 0.5)!;
      }
      anchors.add(a);
    }
    final placed = <Offset>[];
    for (var i = 0; i < parts.length; i++) {
      final a = anchors[i];
      final k = parts[i].kind;
      // Abstand je nach Größe des Bauteils.
      final clear = switch (k) {
            RigPartKind.stopper || RigPartKind.bead || RigPartKind.swivel => 9.0,
            RigPartKind.mainLine || RigPartKind.leader || RigPartKind.wireLeader => 6.0,
            RigPartKind.softbait || RigPartKind.hair => 12.0,
            RigPartKind.sideHooks => 30.0,
            _ => 15.0,
          } *
          s +
          r +
          5;
      // Richtung der Schnur am Bauteil, damit die Nummer seitlich davon sitzt.
      var nearest = 0;
      var best = double.infinity;
      for (var j = 0; j < line.length - 1; j++) {
        final mid = Offset.lerp(line[j], line[j + 1], 0.5)!;
        final dist = (mid - a).distance;
        if (dist < best) {
          best = dist;
          nearest = j;
        }
      }
      final v = line[nearest + 1] - line[nearest];
      final dir = v.distance == 0 ? const Offset(0, 1) : v / v.distance;
      final upright = _isFloat(k) || k == RigPartKind.subFloat || k == RigPartKind.sinkerDropshot || k == RigPartKind.pilker;
      final normal = upright
          ? const Offset(1, 0)
          : dir.dx.abs() > dir.dy.abs()
              ? Offset(0, -dir.dx.abs())
              : Offset(dir.dy.abs(), 0);
      final candidates = <Offset>[
        for (final f in [1.0, 1.5, 2.1])
          for (final o in [normal, -normal, (normal + dir * 0.8), (normal - dir * 0.8), (-normal + dir * 0.8), (-normal - dir * 0.8), dir, -dir])
            a + (o / o.distance) * clear * f,
      ];
      double score(Offset p) {
        if (p.dx < r + 3 || p.dx > size.width - r - 3 || p.dy < r + 3 || p.dy > size.height - r - 3) return -1;
        var m = double.infinity;
        for (final q in placed) {
          m = math.min(m, (q - p).distance - 2 * r - 3);
        }
        for (final q in obstacles) {
          m = math.min(m, (q - p).distance - r - 3);
        }
        for (var j = 0; j < anchors.length; j++) {
          if (j == i) continue;
          m = math.min(m, (anchors[j] - p).distance - r - 7 * s);
        }
        return m;
      }

      var pos = candidates.first;
      var bestScore = -double.infinity;
      for (final cand in candidates) {
        final sc = score(cand);
        if (sc >= 0) {
          pos = cand;
          bestScore = sc;
          break;
        }
        if (sc > bestScore) {
          bestScore = sc;
          pos = cand;
        }
      }
      placed.add(pos);

      final toward = a - pos;
      final edge = pos + toward / toward.distance * r;
      c.drawLine(edge, a, Paint()
        ..color = _badge.withValues(alpha: 0.35)
        ..strokeWidth = 2.6);
      c.drawLine(edge, a, Paint()
        ..color = Colors.white
        ..strokeWidth = 1.3);
      c.drawCircle(a, 2.4, Paint()..color = Colors.white);
      c.drawCircle(a, 2.4, Paint()
        ..color = _badge
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8);
      _badgeAt(c, pos, i + 1, r, numberStyle);
    }
  }

  @override
  bool shouldRepaint(covariant _RigScenePainter old) => old.rig != rig || old.scene != scene || old.compact != compact || old.accent != accent;
}

void _badgeAt(Canvas c, Offset pos, int number, double r, TextStyle style) {
  c.drawCircle(pos, r + 1.4, Paint()..color = Colors.white);
  c.drawCircle(pos, r, Paint()..color = _badge);
  final tp = TextPainter(
    text: TextSpan(text: '$number', style: style.copyWith(color: Colors.white, fontSize: r * 1.12, fontWeight: FontWeight.w700, height: 1)),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(c, pos - Offset(tp.width / 2, tp.height / 2));
}

// ---------------------------------------------------------------- Nahansicht

class _CloseUpPainter extends CustomPainter {
  _CloseUpPainter({required this.rig, required this.accent, required this.numberStyle});
  final Rig rig;
  final Color accent;
  final TextStyle numberStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final parts = rig.parts;
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFBFE6E4), Color(0xFF6DB9BE)]).createShader(rect));
    // Lupenrand als Hinweis auf die Vergrößerung
    canvas.drawRRect(RRect.fromRectAndRadius(rect.deflate(1.5), const Radius.circular(17)), Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3);

    final ti = _terminalIndex(parts);
    if (ti < 0) return;
    final scene = sceneFor(rig);
    final style = _terminalStyle(parts, ti, lying: scene == RigScene.bottom || scene == RigScene.trail);
    final label = parts[ti].label.toLowerCase();
    final attachedIdx = <int>[for (var i = ti + 1; i < parts.length && _isAttached(parts, i); i++) i];
    final art = _Art(canvas, accent);

    // Ursprung, Maßstab, Drehung, Herkunft der Schnur und Nummernplätze.
    late Offset o;
    late double k;
    var rot = 0.0;
    late Offset lineFrom;
    Offset? lineTo;
    final marks = <(int, Offset, Offset)>[]; // Bauteil, Ziel, Nummer (lokal)
    final fish = _baitOf(label) == _Bait.fish;
    switch (style) {
      case _Terminal.jig:
        k = math.min(3.3, (w - 60) / 62);
        o = Offset((w - 58 * k) / 2 + 2 * k, h * 0.34);
        lineFrom = Offset(o.dx - h * 0.5, 0);
        marks.add((ti, const Offset(1.6, 13.4), const Offset(-7, 24)));
        if (attachedIdx.isNotEmpty) marks.add((attachedIdx.first, const Offset(34, 11), const Offset(34, 26)));
      case _Terminal.offset:
        k = math.min(3.1, (w - 70) / 70);
        o = Offset((w - 66 * k) / 2 + 4 * k, h * 0.46);
        lineFrom = Offset(0, o.dy);
        marks.add((ti, const Offset(16, 7), const Offset(14, 21)));
        if (attachedIdx.isNotEmpty) marks.add((attachedIdx.first, const Offset(46, -2), const Offset(46, -17)));
      case _Terminal.dropshot:
        k = math.min(3.2, (w - 80) / 62);
        o = Offset((w - 60 * k) / 2, h * 0.62);
        lineFrom = Offset(o.dx, 0);
        lineTo = Offset(o.dx, h);
        marks.add((ti, const Offset(9, 0), const Offset(9, 12)));
        if (attachedIdx.isNotEmpty) marks.add((attachedIdx.first, const Offset(40, -5), const Offset(40, -20)));
      case _Terminal.lying:
        k = 2.9;
        final len = fish ? 66.0 : (attachedIdx.isNotEmpty ? 44.0 : 36.0);
        o = Offset((w - len * k) / 2, h * 0.56);
        rot = -math.pi / 2;
        lineFrom = Offset(0, o.dy);
        marks.add((ti, const Offset(0, 10), const Offset(-15, 6)));
        if (attachedIdx.isNotEmpty) marks.add((attachedIdx.first, const Offset(1, 34), const Offset(-15, 34)));
      case _Terminal.hanging:
        k = fish ? 2.5 : 3.0;
        o = Offset(w / 2 - (fish ? 0 : 4 * k), h * (fish ? 0.1 : 0.12));
        lineFrom = Offset(o.dx, 0);
        marks.add((ti, const Offset(0, 9), const Offset(-16, 9)));
      case _Terminal.lure:
        k = 3.2;
        o = Offset(w * 0.3, h * 0.5);
        lineFrom = Offset(0, o.dy);
        marks.add((ti, const Offset(16, 0), const Offset(16, -16)));
    }

    // Schnur
    final lead = parts.take(ti).lastWhere((p) => p.kind.isSegment, orElse: () => parts.first);
    final lineColor = lead.kind == RigPartKind.wireLeader
        ? const Color(0xFF6B7680)
        : lead.label.toLowerCase().contains('geflochten') && lead.kind == RigPartKind.leader
            ? const Color(0xFF5D4E37)
            : lead.kind == RigPartKind.leader
                ? const Color(0xFFF4FDFF)
                : const Color(0xFF34454E);
    void line(Offset a, Offset b) {
      canvas.drawLine(a, b, Paint()
        ..color = _ink.withValues(alpha: 0.35)
        ..strokeWidth = 4.4
        ..strokeCap = StrokeCap.round);
      canvas.drawLine(a, b, Paint()
        ..color = lineColor
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round);
    }

    line(lineFrom, o);
    if (lineTo != null) line(o, lineTo);

    canvas.save();
    canvas.translate(o.dx, o.dy);
    canvas.rotate(rot);
    canvas.scale(k);
    if (style == _Terminal.jig) {
      art.jig(withBait: attachedIdx.isNotEmpty);
    } else if (parts[ti].kind == RigPartKind.fly) {
      label.contains('nymphe') ? art.nymph() : art.dryFly();
    } else if (parts[ti].kind == RigPartKind.spinner) {
      art.part(RigPartKind.spinner, label);
    } else {
      art.terminal(style, label, attached: attachedIdx.isEmpty ? null : parts[attachedIdx.first].label.toLowerCase());
    }
    canvas.restore();

    Offset world(Offset local) {
      final sc = local * k;
      return o + Offset(sc.dx * math.cos(rot) - sc.dy * math.sin(rot), sc.dx * math.sin(rot) + sc.dy * math.cos(rot));
    }

    for (final (idx, target, at) in marks) {
      final a = world(target);
      final p = world(at);
      final toward = a - p;
      final edge = p + toward / toward.distance * 11;
      canvas.drawLine(edge, a, Paint()
        ..color = Colors.white
        ..strokeWidth = 1.4);
      canvas.drawCircle(a, 2.4, Paint()..color = Colors.white);
      _badgeAt(canvas, p, idx + 1, 11, numberStyle);
    }
  }

  @override
  bool shouldRepaint(covariant _CloseUpPainter old) => old.rig != rig || old.accent != accent;
}

// ---------------------------------------------------------------- Zeichnungen

/// Zeichnet einzelne Bauteile um den Ursprung. Die Schnur kommt von oben
/// (lokal −y) und läuft nach unten (+y) weiter, sofern nicht anders vermerkt.
class _Art {
  _Art(this.c, this.accent);
  final Canvas c;
  final Color accent;

  static const steel = Color(0xFF4F5A62);
  static const steelLight = Color(0xFFC7D0D6);
  static const lead = Color(0xFF7F8990);
  static const leadDark = Color(0xFF5B656C);
  static const leadLight = Color(0xFFB4BCC2);
  static const brass = Color(0xFFC79A2B);
  static const wormC = Color(0xFFB4536A);
  static const wormLight = Color(0xFFD98A9B);
  static const feed = Color(0xFF94713F);

  Paint _f(Color color) => Paint()..color = color;
  Paint _s(Color color, double w) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void _outlined(Path p, Color fill, {Color outline = _ink, double w = 1}) {
    c.drawPath(p, _f(fill));
    c.drawPath(p, _s(outline, w));
  }

  // ------------------------------------------------------------ Rute

  void rod(Offset tip) {
    final base = Offset(-10, tip.dy + 20);
    final d = tip - base;
    final n = Offset(-d.dy, d.dx) / d.distance;
    final blank = Path()
      ..moveTo(base.dx + n.dx * 2.6, base.dy + n.dy * 2.6)
      ..lineTo(tip.dx + n.dx * 0.8 - 3, tip.dy + n.dy * 0.8 - 1)
      ..lineTo(tip.dx - n.dx * 0.8 - 3, tip.dy - n.dy * 0.8 - 1)
      ..lineTo(base.dx - n.dx * 2.6, base.dy - n.dy * 2.6)
      ..close();
    c.drawPath(blank, _f(const Color(0xFF26343B)));
    c.drawCircle(tip, 2.6, _s(steel, 1.5));
  }

  // ------------------------------------------------------------ Haken & Köder

  static final Path _hookPath = Path()
    ..moveTo(0, 4.2)
    ..lineTo(0, 18.5)
    ..cubicTo(0, 26, 9.5, 26, 9.5, 18.5)
    ..lineTo(9.5, 12);

  void hook() {
    c.drawPath(_hookPath, _s(steel, 1.9));
    _point();
    c.drawCircle(const Offset(0, 2.2), 2.1, _s(steel, 1.5));
  }

  /// Hakenspitze mit Widerhaken, über den Köder gezeichnet.
  void _point() {
    c.drawLine(const Offset(9.5, 18.5), const Offset(9.5, 12), _s(steel, 1.9));
    c.drawLine(const Offset(9.5, 14.4), const Offset(7.7, 16.6), _s(steel, 1.3));
  }

  void terminal(_Terminal style, String label, {String? attached}) {
    switch (style) {
      case _Terminal.offset:
        offsetRig();
      case _Terminal.dropshot:
        dropshotHook();
      case _Terminal.hanging:
      case _Terminal.lying:
        final bait = _baitOf(label);
        if (bait == _Bait.fish) {
          if (style == _Terminal.lying) {
            // Köderfisch liegt waagerecht am Grund, Haken durch die Lippen.
            c.save();
            c.rotate(math.pi / 2);
            fish(const Offset(41, -4), headLeft: true);
            c.restore();
            hook();
          } else {
            // Bogen steckt im Rücken: außerhalb des Fischs voll, innen gestrichelt.
            const center = Offset(4, 27);
            fish(center);
            final body = _fishBody.shift(center);
            c.save();
            c.clipPath(Path.combine(PathOperation.difference, Path()..addRect(const Rect.fromLTRB(-60, -20, 60, 80)), body));
            hook();
            c.restore();
            c.save();
            c.clipPath(body);
            for (final m in _hookPath.computeMetrics()) {
              for (double d = 0; d < m.length; d += 2.6) {
                c.drawPath(m.extractPath(d, d + 1.4), _s(steel.withValues(alpha: 0.9), 1.3));
              }
            }
            c.restore();
          }
        } else {
          hook();
          final lying = style == _Terminal.lying;
          switch (bait) {
            case _Bait.worm:
              worm(lying: lying);
            case _Bait.maggots:
              maggots(lying: lying);
            case _Bait.corn:
              corn();
            case _Bait.dough:
              dough();
            case _Bait.strip:
              strip();
            case _Bait.bundle:
              bundle();
            default:
              break;
          }
          if (bait != _Bait.none) _point();
        }
        if (attached != null) hair(attached);
      default:
        hook();
    }
  }

  /// Wurm auf dem Haken. [lying]: die Enden liegen am Grund (lokal −x ist unten).
  void worm({bool lying = false}) {
    final body = Path()
      ..moveTo(-7, 2)
      ..cubicTo(-10, 8, -1, 7, 0, 12)
      ..lineTo(0, 18.5)
      ..cubicTo(0, 26, 9.5, 26, 9.5, 19.5);
    if (lying) {
      body.cubicTo(13, 26, 1, 30, -2, 36);
      body.cubicTo(-4, 40, 0, 44, -3, 48);
    } else {
      body.cubicTo(15, 22, 10, 30, 16, 36);
    }
    c.drawPath(body, _s(wormC, 4.6));
    for (final m in body.computeMetrics()) {
      c.drawPath(m.extractPath(m.length * 0.16, m.length * 0.3), _s(wormLight, 5.2));
      c.drawPath(m.extractPath(m.length * 0.02, m.length * 0.98), _s(Colors.white.withValues(alpha: 0.22), 1.2));
    }
  }

  void bundle() {
    var i = 0;
    for (final (dx, dy, bend) in [(-13.0, 15.0, 5.0), (-5.0, 23.0, -4.0), (7.0, 22.0, 4.0), (15.0, 13.0, -5.0), (-15.0, 2.0, -5.0), (17.0, 1.0, 5.0)]) {
      final p = Path()
        ..moveTo(5, 22)
        ..quadraticBezierTo(5 + dx / 2 + bend, 22 + dy / 2, 5 + dx, 22 + dy);
      c.drawPath(p, _s(i.isEven ? wormC : const Color(0xFFA2485F), 4.2));
      i++;
    }
    c.drawCircle(const Offset(5, 22), 3.4, _f(wormLight));
  }

  void _maggot(Offset at, double angle) {
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(angle);
    final p = Path()
      ..moveTo(-2, 0)
      ..quadraticBezierTo(-2.4, 6.5, 0, 11)
      ..quadraticBezierTo(2.4, 6.5, 2, 0)
      ..quadraticBezierTo(0, -1.8, -2, 0);
    _outlined(p, const Color(0xFFF8EED6), outline: const Color(0xFFA9976C), w: 0.6);
    for (final y in [2.6, 5.0, 7.4]) {
      c.drawLine(Offset(-1.7, y), Offset(1.7, y), _s(const Color(0xFFCDBB8E), 0.5));
    }
    c.restore();
  }

  void maggots({bool lying = false}) {
    _maggot(const Offset(9.3, 18.6), lying ? 0.9 : -0.4);
    _maggot(const Offset(5.6, 23.6), lying ? 0.35 : 0.45);
  }

  void corn() {
    for (final o in [const Offset(9.6, 19), const Offset(6.6, 23.6)]) {
      final r = Rect.fromCenter(center: o, width: 6.6, height: 7.6);
      c.drawOval(r, _f(const Color(0xFFF7C948)));
      c.drawOval(r, _s(const Color(0xFFB98A16), 0.6));
      c.drawOval(Rect.fromCenter(center: o.translate(-1, -1.4), width: 2.2, height: 2.6), _f(Colors.white.withValues(alpha: 0.55)));
    }
  }

  void dough() {
    c.drawCircle(const Offset(4.8, 20.5), 8, _f(const Color(0xFFFFB03A)));
    c.drawCircle(const Offset(4.8, 20.5), 8, _s(const Color(0xFFC97A12), 0.7));
    c.drawCircle(const Offset(2.2, 17.6), 2.3, _f(Colors.white.withValues(alpha: 0.5)));
    for (final o in [const Offset(7, 23), const Offset(3, 24.5), const Offset(8.5, 19)]) {
      c.drawCircle(o, 0.7, _f(Colors.white.withValues(alpha: 0.8)));
    }
  }

  void strip() {
    final p = Path()
      ..moveTo(8, 18)
      ..cubicTo(15, 25, 3, 31, 9, 40)
      ..cubicTo(12, 45, 7, 50, 10, 54);
    c.drawPath(p, _s(const Color(0xFF8E9AA3), 6));
    c.drawPath(p, _s(const Color(0xFFE9EEF1), 4.4));
    for (final m in p.computeMetrics()) {
      c.drawPath(m.extractPath(0, m.length), _s(Colors.white.withValues(alpha: 0.7), 1));
    }
  }

  static final Path _fishBody = Path()
    ..moveTo(22, 1)
    ..cubicTo(14, -8.5, -4, -9.5, -16, -2.5)
    ..lineTo(-16, 2.5)
    ..cubicTo(-4, 9.5, 14, 9, 22, 1)
    ..close();

  /// Toter Köderfisch (Rotauge), waagerecht um [center].
  void fish(Offset center, {bool headLeft = false}) {
    c.save();
    c.translate(center.dx, center.dy);
    if (headLeft) c.scale(-1, 1);
    const fin = Color(0xFFD9694A);
    c.drawPath(
        Path()
          ..moveTo(-15, 0)
          ..lineTo(-25, -7.5)
          ..lineTo(-21.5, 0)
          ..lineTo(-25, 7.5)
          ..close(),
        _f(fin));
    c.drawPath(
        Path()
          ..moveTo(1, -7)
          ..lineTo(-5, -12.5)
          ..lineTo(-9, -6.5)
          ..close(),
        _f(const Color(0xFF8E9AA3)));
    for (final p in [
      Path()
        ..moveTo(4, 7)
        ..lineTo(0, 12.5)
        ..lineTo(-3, 7.5)
        ..close(),
      Path()
        ..moveTo(-8, 6)
        ..lineTo(-12, 10.5)
        ..lineTo(-13.5, 5)
        ..close(),
    ]) {
      c.drawPath(p, _f(fin));
    }
    final body = _fishBody;
    c.drawPath(
        body,
        Paint()
          ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF7F8D97), Color(0xFFDCE3E8), Color(0xFFFAFBFC)], stops: [0, 0.45, 1])
              .createShader(const Rect.fromLTRB(-16, -9, 22, 9)));
    c.drawPath(body, _s(const Color(0xFF5E6A73), 0.7));
    c.drawPath(
        Path()
          ..moveTo(11.5, -5)
          ..quadraticBezierTo(9, 0.5, 11.5, 6),
        _s(const Color(0xFF7F8D97), 0.7));
    c.drawLine(const Offset(9, 0.5), const Offset(-14, 0.2), _s(const Color(0xFF9AA7B0).withValues(alpha: 0.7), 0.5));
    c.drawCircle(const Offset(16, -1.2), 1.9, _f(const Color(0xFFE8563A)));
    c.drawCircle(const Offset(16, -1.2), 1, _f(Colors.black));
    c.restore();
  }

  /// Haar mit Boilie oder Pellet, hängt hinter dem Hakenbogen.
  void hair(String label) {
    c.drawLine(const Offset(0.3, 15), const Offset(1, 27), _s(_ink, 0.9));
    if (label.contains('pellet')) {
      final r = RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(1, 32.5), width: 8.5, height: 10), const Radius.circular(2.2));
      c.drawRRect(r, _f(const Color(0xFF5C4129)));
      c.drawRRect(r, _s(const Color(0xFF3A2817), 0.6));
      for (final o in [const Offset(-1, 30), const Offset(2.6, 33), const Offset(0, 35.5)]) {
        c.drawCircle(o, 0.6, _f(const Color(0xFF8A6A47)));
      }
    } else {
      c.drawCircle(const Offset(1, 34), 6.8, _f(const Color(0xFFC0692B)));
      c.drawCircle(const Offset(1, 34), 6.8, _s(const Color(0xFF7E3F14), 0.7));
      c.drawCircle(const Offset(-1.4, 31.6), 2, _f(Colors.white.withValues(alpha: 0.35)));
      for (final o in [const Offset(3.5, 36), const Offset(-1.5, 37.5), const Offset(4, 32)]) {
        c.drawCircle(o, 0.6, _f(const Color(0xFF7E3F14)));
      }
    }
    c.drawLine(const Offset(-1.6, 41.6), const Offset(3.6, 41.6), _s(const Color(0xFFF4F4F4), 1.6));
  }

  /// Jigkopf mit Gummifisch, waagerecht. Ursprung = Öse des Jigkopfs.
  void jig({bool withBait = true}) {
    // Verdeckter Hakenschenkel im Gummi, Bogen und Spitze frei über dem Rücken.
    final hidden = Path()
      ..moveTo(8, 8)
      ..lineTo(31, 8);
    final open = Path()
      ..moveTo(31, 8)
      ..cubicTo(39.5, 8, 39.5, -5.5, 31, -5.5)
      ..lineTo(25.5, -5);
    if (withBait) {
      final body = Path()
        ..moveTo(7, 2.2)
        ..cubicTo(18, -0.2, 32, 1.6, 44, 6.2)
        ..lineTo(51, 7)
        ..lineTo(51, 9.2)
        ..lineTo(44, 10)
        ..cubicTo(32, 15.6, 18, 16.4, 7, 13.8)
        ..close();
      c.drawPath(
          body,
          Paint()
            ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF4E7F34), Color(0xFFA9C95A), Color(0xFFF3EFC0)], stops: [0, 0.45, 1])
                .createShader(const Rect.fromLTRB(7, 0, 51, 16)));
      c.drawPath(body, _s(const Color(0xFF355B25), 0.8));
      // Rippen vor dem Schwanz und Glitter
      for (final x in [39.0, 42.0, 45.0]) {
        c.drawLine(Offset(x, 5.4 + (x - 39) * 0.2), Offset(x, 10.8 - (x - 39) * 0.2), _s(const Color(0xFF355B25).withValues(alpha: 0.6), 0.6));
      }
      for (final o in [const Offset(14, 6), const Offset(20, 11), const Offset(26, 5), const Offset(31, 11.5), const Offset(36, 7)]) {
        c.drawCircle(o, 0.55, _f(Colors.white.withValues(alpha: 0.85)));
      }
      // Schaufelschwanz: Teller quer zum Körper
      c.save();
      c.translate(53.4, 8.4);
      c.rotate(0.16);
      final paddle = Rect.fromCenter(center: Offset.zero, width: 7, height: 17);
      c.drawOval(paddle, _f(const Color(0xFF6FA043)));
      c.drawOval(paddle, _s(const Color(0xFF355B25), 0.8));
      c.drawOval(Rect.fromCenter(center: const Offset(-0.8, -2), width: 2, height: 6), _f(Colors.white.withValues(alpha: 0.3)));
      c.restore();
      // Schenkel im Körper gestrichelt
      for (final m in hidden.computeMetrics()) {
        for (double d = 0; d < m.length; d += 3.6) {
          c.drawPath(m.extractPath(d, d + 2), _s(steel.withValues(alpha: 0.75), 1.3));
        }
      }
    } else {
      c.drawPath(hidden, _s(steel, 1.9));
    }
    c.drawPath(open, _s(steel, 1.9));
    c.drawLine(const Offset(27.6, -5.2), const Offset(29.6, -3.2), _s(steel, 1.2));
    // Bleikopf mit Auge
    c.drawCircle(const Offset(1, 8), 7.4, _f(lead));
    c.drawCircle(const Offset(1, 8), 7.4, _s(leadDark, 0.8));
    c.drawCircle(const Offset(-1.6, 5.2), 2.2, _f(Colors.white.withValues(alpha: 0.35)));
    c.drawCircle(const Offset(-0.4, 8.6), 2.3, _f(const Color(0xFFFFD23F)));
    c.drawCircle(const Offset(-0.6, 8.6), 1.1, _f(Colors.black));
    // Öse oben am Kopf
    c.drawLine(const Offset(0.6, 1.4), const Offset(0, 0), _s(steel, 1.6));
    c.drawCircle(Offset.zero, 2, _s(steel, 1.4));
  }

  /// Offset-Haken mit weedless aufgezogenem Gummiwurm. Ursprung = Öhr.
  void offsetRig() {
    final body = Path()
      ..moveTo(-1.5, -1)
      ..cubicTo(2, -5.4, 14, -4.6, 30, -4.2)
      ..cubicTo(40, -4, 46, -3, 52, -1.6)
      ..lineTo(52, 1.4)
      ..cubicTo(46, 3, 40, 4.2, 30, 4.4)
      ..cubicTo(14, 4.8, 2, 5.4, -1.5, 1)
      ..close();
    c.drawPath(
        body,
        Paint()
          ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5B3A78), Color(0xFF8E5FAF), Color(0xFFB98FD0)])
              .createShader(const Rect.fromLTRB(0, -5, 52, 5)));
    c.drawPath(body, _s(const Color(0xFF3E2553), 0.8));
    for (double x = 8; x < 50; x += 3.6) {
      c.drawLine(Offset(x, -3.6 + x * 0.02), Offset(x, 3.8 - x * 0.03), _s(const Color(0xFF3E2553).withValues(alpha: 0.35), 0.5));
    }
    // Sichelschwanz
    c.drawPath(
        Path()
          ..moveTo(52, 0)
          ..cubicTo(58, -1, 62, 3, 60, 8)
          ..cubicTo(58.5, 12, 53, 11, 54.5, 7),
        _s(const Color(0xFF8E5FAF), 2.6));
    for (final o in [const Offset(12, -1.5), const Offset(22, 1.6), const Offset(38, -1), const Offset(45, 1.2)]) {
      c.drawCircle(o, 0.55, _f(Colors.white.withValues(alpha: 0.8)));
    }
    // Haken: Öhr und Knick in der Nase, Schenkel unter dem Bauch, Spitze im Rücken.
    final inside = Path()
      ..moveTo(2, 0)
      ..lineTo(5.5, 0)
      ..lineTo(7.6, 4.6);
    final under = Path()
      ..moveTo(7.6, 4.6)
      ..lineTo(9, 8.2)
      ..lineTo(28, 8.2)
      ..cubicTo(36.5, 8.2, 37.5, 0, 33.5, -0.6);
    final point = Path()
      ..moveTo(33.5, -0.6)
      ..lineTo(26, -1.4);
    void dashed(Path p) {
      for (final m in p.computeMetrics()) {
        for (double d = 0; d < m.length; d += 3.2) {
          c.drawPath(m.extractPath(d, d + 1.8), _s(Colors.white.withValues(alpha: 0.85), 1.2));
        }
      }
    }

    dashed(inside);
    c.drawPath(under, _s(steel, 1.9));
    dashed(point);
    c.drawCircle(Offset.zero, 2, _s(steel, 1.4));
  }

  /// Dropshot: Haken steht waagerecht von der senkrechten Schnur ab, der
  /// Köder hängt nur mit der Nase am Hakenbogen.
  void dropshotHook() {
    final bait = Path()
      ..moveTo(15.5, -5)
      ..cubicTo(19, -10.6, 32, -9.6, 46, -6.6)
      ..lineTo(53, -5.9)
      ..lineTo(60, -10)
      ..lineTo(57.4, -5)
      ..lineTo(60, 0)
      ..lineTo(53, -4.1)
      ..lineTo(46, -3.4)
      ..cubicTo(32, 0.2, 19, 0.6, 15.5, -5)
      ..close();
    c.drawPath(
        bait,
        Paint()
          ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2F8F7A), Color(0xFFBFEBD6), Color(0xFFFDFDF2)], stops: [0, 0.5, 1])
              .createShader(const Rect.fromLTRB(15, -10.6, 60, 0.6)));
    c.drawPath(bait, _s(const Color(0xFF1F6557), 0.8));
    c.drawCircle(const Offset(22.5, -5.8), 1.5, _f(Colors.white));
    c.drawCircle(const Offset(22.7, -5.8), 0.8, _f(Colors.black));
    for (final o in [const Offset(30, -4), const Offset(36, -6.5), const Offset(42, -4.6)]) {
      c.drawCircle(o, 0.5, _f(Colors.white.withValues(alpha: 0.85)));
    }
    // Schenkel frei, Bogen steckt in der Nase (gestrichelt), Spitze schaut oben heraus
    c.drawLine(const Offset(2, 0), const Offset(12, 0), _s(steel, 1.9));
    final bend = Path()
      ..moveTo(12, 0)
      ..cubicTo(18.6, 0, 20.4, -4.4, 19.2, -9.6);
    for (final m in bend.computeMetrics()) {
      c.drawPath(m.extractPath(0, m.length * 0.42), _s(steel, 1.9));
      for (double d = m.length * 0.42; d < m.length; d += 2.8) {
        c.drawPath(m.extractPath(d, d + 1.5), _s(steel.withValues(alpha: 0.85), 1.3));
      }
    }
    c.drawLine(const Offset(19.2, -9.6), const Offset(18.2, -14.6), _s(steel, 1.9));
    c.drawLine(const Offset(18.7, -12.2), const Offset(16.4, -10.8), _s(steel, 1.2));
    // Palomar-Knoten am Öhr
    c.drawCircle(Offset.zero, 2.1, _s(steel, 1.5));
    c.drawCircle(const Offset(-0.2, 0), 1.3, _f(_ink));
  }

  // ------------------------------------------------------------ Kunstköder

  void dryFly() {
    c.scale(1.5);
    // Haken waagerecht, Öhr links am Ursprung
    final hk = Path()
      ..moveTo(1.5, 1)
      ..lineTo(13, 2)
      ..cubicTo(17.5, 2.4, 17.5, 8.4, 13, 8.2)
      ..lineTo(10.5, 7.8);
    c.drawPath(hk, _s(steel, 1.3));
    // Schwanzfäden
    for (final dy in [-3.0, -1.0, 1.0]) {
      c.drawLine(const Offset(13, 1.6), Offset(21, dy), _s(const Color(0xFF7A5A32), 0.6));
    }
    c.drawLine(const Offset(3, 1), const Offset(13, 1.8), _s(const Color(0xFF8A6A3A), 3.2));
    // Hechelkranz und Flügel
    for (var i = 0; i < 9; i++) {
      final a = -math.pi * 0.95 + i * math.pi * 0.9 / 8;
      c.drawLine(const Offset(4, 1), Offset(4 + math.cos(a) * 7.5, 1 + math.sin(a) * 7.5), _s(const Color(0xFF6B4F2A), 0.6));
      c.drawLine(const Offset(4, 1), Offset(4 - math.cos(a) * 4, 1 - math.sin(a) * 5), _s(const Color(0xFF6B4F2A), 0.5));
    }
    final wing = Path()
      ..moveTo(6, 0)
      ..quadraticBezierTo(5, -9, 10.5, -11)
      ..quadraticBezierTo(11.5, -4, 8, 0)
      ..close();
    c.drawPath(wing, _f(const Color(0xDDE7ECEF)));
    c.drawPath(wing, _s(const Color(0xFF8E9AA3), 0.5));
    c.drawCircle(Offset.zero, 1.2, _s(steel, 1));
  }

  void nymph() {
    c.scale(1.5);
    final hk = Path()
      ..moveTo(1, 2)
      ..quadraticBezierTo(5, 9, 3, 14)
      ..cubicTo(1.6, 18.6, 8.6, 19.6, 9, 14.6)
      ..lineTo(8.8, 12.6);
    c.drawPath(hk, _s(steel, 1.3));
    final body = Path()
      ..moveTo(1.4, 3)
      ..quadraticBezierTo(5.4, 9, 3.2, 14.5);
    c.drawPath(body, _s(const Color(0xFF5E4A2B), 3.6));
    for (final m in body.computeMetrics()) {
      for (double d = 2; d < m.length; d += 2.6) {
        c.drawPath(m.extractPath(d, d + 0.8), _s(const Color(0xFFD9B44A), 3.6));
      }
    }
    for (final dx in [-2.0, 0.0]) {
      c.drawLine(const Offset(3, 15), Offset(1 + dx, 20), _s(const Color(0xFF5E4A2B), 0.6));
    }
    c.drawCircle(const Offset(1, 1.6), 2.6, _f(const Color(0xFFE0B13A)));
    c.drawCircle(const Offset(0.2, 0.8), 0.8, _f(Colors.white.withValues(alpha: 0.7)));
  }

  /// Haken mit Twister oder Glitzerfaden an einem Seitenarm.
  void sideHooks(Offset p, Offset dir, String label, double s) {
    final herring = label.contains('hering');
    final twister = label.contains('twister');
    final n = herring ? 5 : 2;
    final spacing = (herring ? 14.0 : 30.0) * s;
    for (var i = 0; i < n; i++) {
      final o = p + dir * ((i - (n - 1) / 2) * spacing);
      final flat = dir.dx.abs() > dir.dy.abs();
      final end = o + (flat ? const Offset(12, -27) : Offset(herring ? 13 : 18, herring ? 4 : 8)) * s;
      c.drawLine(o, end, _s(const Color(0xFFF4FDFF), 1.2 * s));
      c.drawCircle(o, 1.9 * s, _f(herring ? const Color(0xFFE8563A) : accent));
      c.save();
      c.translate(end.dx, end.dy);
      c.scale(s * (herring ? 0.5 : 0.72));
      hook();
      if (herring) {
        c.drawPath(
            Path()
              ..moveTo(0, 5)
              ..lineTo(-4, 20)
              ..lineTo(2, 16)
              ..close(),
            _f(const Color(0xCCF4FDFF)));
        c.drawLine(const Offset(0, 4), const Offset(0, 9), _s(const Color(0xFFE8563A), 3));
      } else if (twister) {
        c.drawLine(const Offset(0, 5), const Offset(0, 17), _s(const Color(0xFFE8563A), 5));
        c.drawPath(
            Path()
              ..moveTo(0, 18)
              ..cubicTo(-9, 22, -8, 32, 0, 30)
              ..cubicTo(5, 29, 3, 24, -1, 25),
            _s(const Color(0xFFE8563A), 2.4));
        _point();
      } else {
        worm();
        _point();
      }
      c.restore();
    }
  }

  // ------------------------------------------------------------ Übrige Bauteile

  void part(RigPartKind kind, String label) {
    switch (kind) {
      case RigPartKind.stopper:
        c.drawLine(const Offset(-0.5, -2.4), const Offset(-4.4, -5.6), _s(const Color(0xFFE4572E), 1));
        c.drawLine(const Offset(0.5, 2.4), const Offset(4.4, 5.6), _s(const Color(0xFFE4572E), 1));
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 4.4, height: 6.4), const Radius.circular(1.8)), _f(const Color(0xFFE4572E)));
        for (final y in [-1.6, 0.0, 1.6]) {
          c.drawLine(Offset(-2.2, y), Offset(2.2, y), _s(const Color(0xFF9E3515), 0.5));
        }
      case RigPartKind.bead:
        final color = label.contains('glas')
            ? const Color(0xFFBFE3F5)
            : label.contains('gummi')
                ? const Color(0xFF2F3E46)
                : const Color(0xFFF2B134);
        c.drawCircle(Offset.zero, 3.4, _f(color));
        c.drawCircle(Offset.zero, 3.4, _s(_ink.withValues(alpha: 0.6), 0.6));
        c.drawCircle(const Offset(-1.1, -1.1), 1, _f(Colors.white.withValues(alpha: 0.7)));
      case RigPartKind.slidingFloat:
        _float(fat: label.contains('hecht'), fixed: false);
      case RigPartKind.fixedFloat:
        _float(fat: false, fixed: true);
      case RigPartKind.waggler:
        _waggler();
      case RigPartKind.indicator:
        c.drawCircle(const Offset(0, -1), 5.4, _f(const Color(0xFFFF5A7A)));
        for (var i = 0; i < 10; i++) {
          final a = i * math.pi / 5;
          c.drawLine(Offset(math.cos(a) * 4, -1 + math.sin(a) * 4), Offset(math.cos(a) * 7.4, -1 + math.sin(a) * 7.4), _s(const Color(0xFFFF8FA5), 0.9));
        }
        c.drawCircle(const Offset(-1.6, -2.6), 1.6, _f(Colors.white.withValues(alpha: 0.45)));
      case RigPartKind.sbirolino:
        c.drawLine(const Offset(0, -28), const Offset(0, -6), _s(const Color(0xCCE9FBFA), 2.6));
        c.drawLine(const Offset(0, -28), const Offset(0, -6), _s(const Color(0xFF2E8C95), 0.6));
        final body = Path()
          ..moveTo(0, -9)
          ..cubicTo(7.4, -3, 6.6, 12, 0, 17)
          ..cubicTo(-6.6, 12, -7.4, -3, 0, -9);
        c.drawPath(body, _f(const Color(0xB37FE0D6)));
        c.drawPath(body, _s(const Color(0xFF1F7C86), 1));
        c.drawLine(const Offset(-2.6, -2), const Offset(-3, 8), _s(Colors.white.withValues(alpha: 0.7), 1.2));
      case RigPartKind.subFloat:
        final body = Path()
          ..moveTo(0, -16)
          ..cubicTo(9, -9, 9, 9, 0, 16)
          ..cubicTo(-9, 9, -9, -9, 0, -16);
        c.drawPath(body, _f(const Color(0xFF2B3740)));
        c.save();
        c.clipPath(body);
        c.drawRect(const Rect.fromLTRB(-10, -5, 10, 3), _f(const Color(0xFFE4572E)));
        c.restore();
        c.drawPath(body, _s(Colors.black.withValues(alpha: 0.6), 0.8));
        c.drawLine(const Offset(-3.4, -9), const Offset(-4, 7), _s(Colors.white.withValues(alpha: 0.35), 1.4));
      case RigPartKind.sinkerSliding:
        if (label.contains('bullet')) {
          final cone = Path()
            ..moveTo(0, -9)
            ..cubicTo(3, -6, 5.6, 2, 5.6, 7)
            ..lineTo(-5.6, 7)
            ..cubicTo(-5.6, 2, -3, -6, 0, -9);
          _lead(cone, const Rect.fromLTRB(-5.6, -9, 5.6, 7));
        } else if (label.contains('olive')) {
          final r = Rect.fromCenter(center: Offset.zero, width: 9.6, height: 19);
          _lead(Path()..addOval(r), r);
        } else {
          c.drawLine(const Offset(0, -13), const Offset(0, 13), _s(const Color(0xFF2B2B2B), 2.6));
          final r = Rect.fromCenter(center: Offset.zero, width: 14, height: 19);
          _lead(Path()..addOval(r), r);
        }
      case RigPartKind.sinkerFixed:
        if (label.contains('clip')) {
          _safetyClip();
        } else {
          c.drawCircle(const Offset(0, -10.5), 1.9, _s(steel, 1.3));
          final pear = Path()
            ..moveTo(0, -9)
            ..cubicTo(2.4, -4, 8, 2, 8, 8)
            ..cubicTo(8, 16.5, -8, 16.5, -8, 8)
            ..cubicTo(-8, 2, -2.4, -4, 0, -9);
          _lead(pear, const Rect.fromLTRB(-8, -9, 8, 15));
          if (label.contains('krallen')) {
            for (final (dx, dy) in [(-13.0, 16.0), (13.0, 16.0), (-12.0, 2.0), (12.0, 2.0)]) {
              c.drawLine(Offset(dx.sign * 5, 6), Offset(dx, dy), _s(steel, 1.2));
            }
          }
        }
      case RigPartKind.sinkerDropshot:
        c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(-1.6, -1, 1.6, 6), const Radius.circular(1)), _f(brass));
        final stick = RRect.fromRectAndRadius(const Rect.fromLTRB(-3.6, 5, 3.6, 28), const Radius.circular(3.4));
        _lead(Path()..addRRect(stick), stick.outerRect);
      case RigPartKind.shot:
        for (final (dy, r) in [(-14.0, 3.2), (-6.0, 3.2), (2.0, 3.0), (13.0, 2.2)]) {
          final rect = Rect.fromCircle(center: Offset(0, dy), radius: r);
          _lead(Path()..addOval(rect), rect);
          c.drawLine(Offset(-r * 0.7, dy), Offset(r * 0.7, dy), _s(leadDark, 0.5));
        }
      case RigPartKind.feeder:
        c.drawLine(const Offset(0, 0), const Offset(0, 6), _s(steel, 1.2));
        c.drawCircle(const Offset(0, 0), 1.8, _s(brass, 1.4));
        final r = RRect.fromRectAndRadius(const Rect.fromLTRB(-8.5, 6, 8.5, 33), const Radius.circular(3));
        c.drawRRect(r, _f(feed));
        final rnd = math.Random(3);
        for (var i = 0; i < 26; i++) {
          c.drawCircle(Offset(-7 + rnd.nextDouble() * 14, 8 + rnd.nextDouble() * 23), 0.8, _f(i.isEven ? const Color(0xFFC6A76B) : const Color(0xFF6E5229)));
        }
        for (final y in [11.0, 16.5, 22.0, 27.5]) {
          c.drawLine(Offset(-8.5, y), Offset(8.5, y), _s(steel.withValues(alpha: 0.8), 0.8));
        }
        for (final x in [-4.2, 0.0, 4.2]) {
          c.drawLine(Offset(x, 6), Offset(x, 33), _s(steel.withValues(alpha: 0.8), 0.8));
        }
        c.drawRRect(r, _s(steel, 1.2));
        c.drawRect(const Rect.fromLTRB(-11.5, 8, -8.5, 31), _f(lead));
      case RigPartKind.method:
        final ball = Path()..addOval(Rect.fromCenter(center: Offset.zero, width: 17, height: 30));
        c.drawPath(ball, _f(feed));
        final rnd = math.Random(5);
        for (var i = 0; i < 34; i++) {
          final a = rnd.nextDouble() * math.pi * 2;
          final rr = math.sqrt(rnd.nextDouble());
          c.drawCircle(Offset(math.cos(a) * 7.4 * rr, math.sin(a) * 13.6 * rr), 0.9, _f(i.isEven ? const Color(0xFFC6A76B) : const Color(0xFF6E5229)));
        }
        c.drawPath(ball, _s(const Color(0xFF5E451F), 0.8));
        c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(-10.6, -13, -7.4, 13), const Radius.circular(1.6)), _f(lead));
      case RigPartKind.swivel:
      case RigPartKind.boom:
        final snap = label.contains('karabiner');
        c.drawOval(Rect.fromCenter(center: const Offset(0, -5.6), width: 5.2, height: 6.4), _s(brass, 1.5));
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 4.6, height: 6.6), const Radius.circular(1.6)), _f(brass));
        c.drawLine(const Offset(-1, -2), const Offset(-1, 2), _s(Colors.white.withValues(alpha: 0.5), 0.8));
        if (snap) {
          c.drawOval(Rect.fromCenter(center: const Offset(0, 5), width: 4.4, height: 5), _s(brass, 1.4));
          final clip = Path()
            ..moveTo(-0.6, 7)
            ..cubicTo(-4.4, 10, -3.6, 17, 0, 18.4)
            ..cubicTo(3.6, 17, 4.4, 10, 0.6, 7.6);
          c.drawPath(clip, _s(steel, 1.4));
        } else {
          c.drawOval(Rect.fromCenter(center: const Offset(0, 5.6), width: 5.2, height: 6.4), _s(brass, 1.5));
        }
      case RigPartKind.spoon:
      case RigPartKind.spinner:
        _spinner();
      case RigPartKind.pilker:
        _pilker();
      case RigPartKind.hair:
        hair(label);
      case RigPartKind.softbait:
        break;
      default:
        break;
    }
  }

  void _lead(Path p, Rect bounds) {
    c.drawPath(p, Paint()..shader = const LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [leadLight, lead, leadDark]).createShader(bounds));
    c.drawPath(p, _s(leadDark, 0.7));
  }

  void _float({required bool fat, required bool fixed}) {
    final wd = fat ? 9.5 : (fixed ? 4.6 : 6.6);
    // Antenne (über Wasser)
    final antenna = RRect.fromRectAndRadius(Rect.fromLTRB(-1.5, fixed ? -27 : -25, 1.5, -4), const Radius.circular(1.5));
    c.drawRRect(antenna, _f(const Color(0xFFFF5A36)));
    c.drawRect(Rect.fromLTRB(-1.5, fixed ? -19 : -17, 1.5, fixed ? -17 : -15), _f(Colors.black87));
    c.drawRect(Rect.fromLTRB(-1.5, fixed ? -15 : -13, 1.5, fixed ? -10 : -9), _f(const Color(0xFFFFE14D)));
    // Kiel und Öse
    c.drawLine(const Offset(0, 22), const Offset(0, 36), _s(steel, 1.5));
    if (!fixed) c.drawCircle(const Offset(0, 37.4), 1.7, _s(steel, 1.2));
    // Körper
    final body = Path()
      ..moveTo(0, -6)
      ..cubicTo(wd, -2, wd * 1.05, 12, 0, 24)
      ..cubicTo(-wd * 1.05, 12, -wd, -2, 0, -6);
    c.drawPath(
        body,
        Paint()
          ..shader = const LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [Color(0xFFFFFBF0), Color(0xFFF3E7C8), Color(0xFFD9C79C)])
              .createShader(Rect.fromLTRB(-wd, -6, wd, 24)));
    c.save();
    c.clipPath(body);
    c.drawRect(Rect.fromLTRB(-wd - 1, -6, wd + 1, 1.5), _f(fat ? const Color(0xFFE4572E) : accent));
    c.restore();
    c.drawPath(body, _s(_ink, 0.9));
    if (fixed) {
      // Silikonschläuche halten die Schnur an Antenne und Kiel
      c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(-2.4, -9.4, 2.4, -5.4), const Radius.circular(1)), _f(const Color(0xCC2B3740)));
      c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(-2.2, 29, 2.2, 34.6), const Radius.circular(1)), _f(const Color(0xCC2B3740)));
    }
  }

  /// Waggler: Ursprung = Öse am unteren Ende, die Pose steht nach oben.
  void _waggler() {
    final tube = RRect.fromRectAndRadius(const Rect.fromLTRB(-2.9, -46, 2.9, -4), const Radius.circular(2));
    c.drawRRect(tube, Paint()..shader = const LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [Color(0xFFFFFBF0), Color(0xFFD9C79C)]).createShader(tube.outerRect));
    for (final y in [-38.0, -30.0, -22.0, -14.0]) {
      c.drawLine(Offset(-2.9, y), Offset(2.9, y), _s(const Color(0xFF8A7A52).withValues(alpha: 0.6), 0.7));
    }
    c.drawRRect(tube, _s(_ink, 0.9));
    final tip = RRect.fromRectAndRadius(const Rect.fromLTRB(-2.9, -60, 2.9, -46), const Radius.circular(2));
    c.drawRRect(tip, _f(const Color(0xFFFF5A36)));
    c.drawRect(const Rect.fromLTRB(-2.9, -52, 2.9, -50), _f(Colors.black87));
    c.drawRRect(tip, _s(_ink, 0.9));
    c.drawLine(const Offset(0, -4), const Offset(0, -1.6), _s(steel, 1.4));
    c.drawCircle(Offset.zero, 1.9, _s(steel, 1.3));
    // Fixierschrote direkt vor und hinter der Öse
    for (final o in [const Offset(-7.4, -4.8), const Offset(0, 7)]) {
      final r = Rect.fromCircle(center: o, radius: 3.1);
      _lead(Path()..addOval(r), r);
    }
  }

  /// Safety-Clip mit Tail-Rubber und eingehängtem Birnenblei. Die Schnur
  /// läuft durch den Clip, das Blei hängt seitlich (lokal −x) daran.
  void _safetyClip() {
    final rubber = Path()
      ..moveTo(-1.2, -19)
      ..lineTo(1.2, -19)
      ..lineTo(2.8, -8)
      ..lineTo(-2.8, -8)
      ..close();
    c.drawPath(rubber, _f(const Color(0xFF3E4F3A)));
    final clip = RRect.fromRectAndRadius(const Rect.fromLTRB(-2.8, -9, 2.8, 8), const Radius.circular(1.6));
    c.drawRRect(clip, _f(const Color(0xFF55704F)));
    c.drawRRect(clip, _s(const Color(0xFF2C3A29), 0.7));
    c.drawLine(const Offset(-2.6, 3), const Offset(-6.6, 1), _s(const Color(0xFF2C3A29), 1.6));
    c.drawCircle(const Offset(-8, 0.2), 1.9, _s(steel, 1.2));
    final pear = Path()
      ..moveTo(-8.4, -1.6)
      ..cubicTo(-5.6, -8, -3.4, -17, -4.4, -24)
      ..cubicTo(-5.6, -33, -16.6, -33, -17.4, -24)
      ..cubicTo(-18, -17, -11.6, -8, -8.4, -1.6);
    _lead(pear, const Rect.fromLTRB(-17.6, -31, -3.6, -1));
  }

  /// Spinner, waagerecht. Ursprung = vordere Öse, Drilling hinten.
  void _spinner() {
    c.scale(1.3);
    c.drawLine(const Offset(1.6, 0), const Offset(31, 0), _s(steel, 1.1));
    c.drawCircle(Offset.zero, 1.8, _s(steel, 1.2));
    // Körper
    c.drawCircle(const Offset(9, 0), 1.7, _f(brass));
    final body = Path()
      ..moveTo(14, -2.4)
      ..lineTo(25, -3.6)
      ..lineTo(26.4, 0)
      ..lineTo(25, 3.6)
      ..lineTo(14, 2.4)
      ..close();
    c.drawPath(body, _f(const Color(0xFFD9392B)));
    c.drawPath(body, _s(const Color(0xFF8A1E15), 0.6));
    c.drawCircle(const Offset(28, 0), 1.6, _f(brass));
    // Blatt
    c.save();
    c.translate(15, -6.6);
    c.rotate(-0.42);
    final blade = Rect.fromCenter(center: Offset.zero, width: 19, height: 9);
    c.drawOval(blade, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Colors.white, steelLight, Color(0xFF8E9AA3)]).createShader(blade));
    c.drawOval(blade, _s(steel, 0.7));
    c.drawCircle(const Offset(3, 0.6), 1.5, _f(const Color(0xFFD9392B)));
    c.restore();
    c.drawLine(const Offset(6.4, 0), const Offset(7.4, -3.4), _s(steel, 1));
    // Drilling
    for (final (dy, tilt) in [(-6.5, -1.0), (6.5, 1.0), (0.0, 0.0)]) {
      final hk = Path()
        ..moveTo(30.6, 0)
        ..lineTo(38, tilt * 1.2)
        ..cubicTo(42.4, tilt * 1.4, 42, dy == 0 ? 4.6 : dy, 38, dy == 0 ? 4.4 : dy * 0.86);
      c.drawPath(hk, _s(steel, 1.3));
    }
    c.drawLine(const Offset(30, 0), const Offset(35, 0), _s(const Color(0xFFD9392B), 3));
  }

  void _pilker() {
    c.drawCircle(const Offset(0, 1.6), 1.8, _s(steel, 1.2));
    final body = Path()
      ..moveTo(0, 3.4)
      ..cubicTo(5.4, 8, 6, 26, 2.6, 36)
      ..lineTo(-1.6, 36)
      ..cubicTo(-5.4, 26, -4.6, 8, 0, 3.4);
    c.drawPath(body, Paint()..shader = const LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [Color(0xFF3F7FB5), Color(0xFFE9EEF1), Color(0xFFAEB9C0)], stops: [0, 0.45, 1]).createShader(const Rect.fromLTRB(-5, 3, 6, 36)));
    c.drawPath(body, _s(steel, 0.7));
    c.drawCircle(const Offset(0.6, 9), 1.5, _f(Colors.white));
    c.drawCircle(const Offset(0.6, 9), 0.8, _f(Colors.black));
    c.drawCircle(const Offset(0.5, 37.6), 1.6, _s(steel, 1.1));
    for (final dx in [-5.0, 0.0, 5.0]) {
      final hk = Path()
        ..moveTo(0.5, 39)
        ..lineTo(0.5 + dx * 0.25, 45)
        ..cubicTo(0.5 + dx * 0.3, 49.6, 0.5 + dx * 1.3, 49.6, 0.5 + dx * 1.2, 45);
      c.drawPath(hk, _s(steel, 1.3));
    }
  }
}
