import 'dart:math' as math;

/// Sonne, Mond und Solunar-Zeiten, offline berechnet.
///
/// Grundlage sind die vereinfachten Bahnformeln nach Paul Schlyter
/// ("How to compute planetary positions"). Genauigkeit: wenige Bogenminuten,
/// d. h. Auf- und Untergangszeiten auf etwa ±2 Minuten.
class Astro {
  const Astro();

  static const _rad = math.pi / 180;
  static const _deg = 180 / math.pi;

  static double _norm360(double x) => (x % 360 + 360) % 360;
  static double _norm180(double x) {
    final v = _norm360(x);
    return v > 180 ? v - 360 : v;
  }

  static double _sin(double d) => math.sin(d * _rad);
  static double _cos(double d) => math.cos(d * _rad);

  /// Tage seit 2000-01-00 0:00 UT (Schlyter-Tageszahl).
  static double _dayNumber(DateTime t) {
    final utc = t.toUtc();
    return utc.millisecondsSinceEpoch / 86400000.0 + 2440587.5 - 2451543.5;
  }

  static _SunPos _sun(double d) {
    final w = 282.9404 + 4.70935e-5 * d;
    const e0 = 0.016709;
    final e = e0 - 1.151e-9 * d;
    final m = _norm360(356.0470 + 0.9856002585 * d);
    final ea = m + e * _deg * _sin(m) * (1 + e * _cos(m));
    final xv = _cos(ea) - e;
    final yv = math.sqrt(1 - e * e) * _sin(ea);
    final v = math.atan2(yv, xv) * _deg;
    final lon = _norm360(v + w);
    return _SunPos(lon, m, w);
  }

  static _MoonPos _moon(double d, _SunPos sun) {
    final n = _norm360(125.1228 - 0.0529538083 * d);
    const i = 5.1454;
    final w = _norm360(318.0634 + 0.1643573223 * d);
    const a = 60.2666;
    const e = 0.054900;
    final m = _norm360(115.3654 + 13.0649929509 * d);

    var ea = m + e * _deg * _sin(m) * (1 + e * _cos(m));
    for (var k = 0; k < 5; k++) {
      ea = ea - (ea - e * _deg * _sin(ea) - m) / (1 - e * _cos(ea));
    }
    final xv = a * (_cos(ea) - e);
    final yv = a * math.sqrt(1 - e * e) * _sin(ea);
    final v = math.atan2(yv, xv) * _deg;
    var r = math.sqrt(xv * xv + yv * yv);

    final xh = r * (_cos(n) * _cos(v + w) - _sin(n) * _sin(v + w) * _cos(i));
    final yh = r * (_sin(n) * _cos(v + w) + _cos(n) * _sin(v + w) * _cos(i));
    final zh = r * (_sin(v + w) * _sin(i));
    var lon = math.atan2(yh, xh) * _deg;
    var lat = math.atan2(zh, math.sqrt(xh * xh + yh * yh)) * _deg;

    // Störungsterme
    final ms = sun.meanAnomaly;
    final ls = ms + sun.perihelion;
    final lm = m + w + n;
    final dd = lm - ls;
    final f = lm - n;
    lon += -1.274 * _sin(m - 2 * dd) +
        0.658 * _sin(2 * dd) -
        0.186 * _sin(ms) -
        0.059 * _sin(2 * m - 2 * dd) -
        0.057 * _sin(m - 2 * dd + ms) +
        0.053 * _sin(m + 2 * dd) +
        0.046 * _sin(2 * dd - ms) +
        0.041 * _sin(m - ms) -
        0.035 * _sin(dd) -
        0.031 * _sin(m + ms) -
        0.015 * _sin(2 * f - 2 * dd) +
        0.011 * _sin(m - 4 * dd);
    lat += -0.173 * _sin(f - 2 * dd) -
        0.055 * _sin(m - f - 2 * dd) -
        0.046 * _sin(m + f - 2 * dd) +
        0.033 * _sin(f + 2 * dd) +
        0.017 * _sin(2 * m + f);
    r += -0.58 * _cos(m - 2 * dd) - 0.46 * _cos(2 * dd);
    return _MoonPos(_norm360(lon), lat, r);
  }

  static ({double ra, double dec}) _equatorial(double lonDeg, double latDeg, double d) {
    final ecl = 23.4393 - 3.563e-7 * d;
    final xg = _cos(lonDeg) * _cos(latDeg);
    final yg = _sin(lonDeg) * _cos(latDeg);
    final zg = _sin(latDeg);
    final xe = xg;
    final ye = yg * _cos(ecl) - zg * _sin(ecl);
    final ze = yg * _sin(ecl) + zg * _cos(ecl);
    final ra = _norm360(math.atan2(ye, xe) * _deg);
    final dec = math.atan2(ze, math.sqrt(xe * xe + ye * ye)) * _deg;
    return (ra: ra, dec: dec);
  }

  static double _lst(double d, _SunPos sun, DateTime t, double lonDeg) {
    final utc = t.toUtc();
    final ut = utc.hour + utc.minute / 60 + utc.second / 3600;
    final gmst0 = _norm360(sun.meanAnomaly + sun.perihelion + 180);
    // GMST0 wird mit der Tageszahl des Zeitpunkts selbst berechnet, daher UT × 15° (Schlyter).
    return _norm360(gmst0 + ut * 15 + lonDeg);
  }

  static double _altitude(double latDeg, double dec, double ha) =>
      math.asin(_sin(latDeg) * _sin(dec) + _cos(latDeg) * _cos(dec) * _cos(ha)) * _deg;

  /// Sonnenhöhe in Grad.
  double sunAltitude(DateTime t, double lat, double lon) {
    final d = _dayNumber(t);
    final sun = _sun(d);
    final eq = _equatorial(sun.lon, 0, d);
    final ha = _lst(d, sun, t, lon) - eq.ra;
    return _altitude(lat, eq.dec, ha);
  }

  /// Mondhöhe (topozentrisch, ohne Refraktion) in Grad und Stundenwinkel.
  ({double altitude, double hourAngle}) moonAltitude(DateTime t, double lat, double lon) {
    final d = _dayNumber(t);
    final sun = _sun(d);
    final moon = _moon(d, sun);
    final eq = _equatorial(moon.lon, moon.lat, d);
    final ha = _norm180(_lst(d, sun, t, lon) - eq.ra);
    final altGeo = _altitude(lat, eq.dec, ha);
    final parallax = math.asin(1 / moon.r) * _deg;
    return (altitude: altGeo - parallax * _cos(altGeo), hourAngle: ha);
  }

  /// Mondphase im Zyklus 0..1 (0 = Neumond, 0.25 = zunehmender Halbmond, 0.5 = Vollmond).
  double moonPhase(DateTime t) {
    final d = _dayNumber(t);
    final sun = _sun(d);
    final moon = _moon(d, sun);
    return _norm360(moon.lon - sun.lon) / 360;
  }

  /// Beleuchteter Anteil der Mondscheibe 0..1.
  double moonIllumination(DateTime t) => (1 - math.cos(2 * math.pi * moonPhase(t))) / 2;

  static String phaseName(double phase) {
    if (phase < 0.03 || phase >= 0.97) return 'Neumond';
    if (phase < 0.22) return 'Zunehmende Sichel';
    if (phase < 0.28) return 'Erstes Viertel';
    if (phase < 0.47) return 'Zunehmender Mond';
    if (phase < 0.53) return 'Vollmond';
    if (phase < 0.72) return 'Abnehmender Mond';
    if (phase < 0.78) return 'Letztes Viertel';
    return 'Abnehmende Sichel';
  }

  /// Kurzform für kleine Kacheln.
  static String shortPhaseName(double phase) => switch (phaseName(phase)) {
        'Zunehmende Sichel' || 'Zunehmender Mond' => 'Zunehmend',
        'Abnehmende Sichel' || 'Abnehmender Mond' => 'Abnehmend',
        'Erstes Viertel' => '1. Viertel',
        'Letztes Viertel' => 'Letztes Viertel',
        final n => n,
      };

  /// Berechnet Sonnen- und Mondzeiten für den lokalen Kalendertag von [day].
  DayAstro day(DateTime day, double lat, double lon) {
    final start = DateTime(day.year, day.month, day.day);
    const step = Duration(minutes: 4);
    final samples = (const Duration(days: 1).inMinutes ~/ step.inMinutes) + 1;

    DateTime? sunrise, sunset, moonrise, moonset, transit, underfoot;
    double? prevSun, prevMoon, prevHa, prevHaLower;
    DateTime? prevT;
    for (var k = 0; k < samples; k++) {
      final t = start.add(step * k);
      final sAlt = sunAltitude(t, lat, lon);
      final m = moonAltitude(t, lat, lon);
      final mAlt = m.altitude;
      final ha = m.hourAngle;
      final haLower = _norm180(ha - 180);
      if (prevT != null) {
        // Sonne: Mittelpunkt bei −0,833° (Refraktion + Sonnenradius)
        const h0 = -0.833;
        if (prevSun! < h0 && sAlt >= h0) sunrise ??= _interp(prevT, t, prevSun, sAlt, h0);
        if (prevSun >= h0 && sAlt < h0) sunset ??= _interp(prevT, t, prevSun, sAlt, h0);
        // Mond: topozentrisch, Refraktion + Radius ≈ −0,833°
        if (prevMoon! < h0 && mAlt >= h0) moonrise ??= _interp(prevT, t, prevMoon, mAlt, h0);
        if (prevMoon >= h0 && mAlt < h0) moonset ??= _interp(prevT, t, prevMoon, mAlt, h0);
        if (prevHa! < 0 && ha >= 0 && (ha - prevHa) < 90) transit ??= _interp(prevT, t, prevHa, ha, 0);
        if (prevHaLower! < 0 && haLower >= 0 && (haLower - prevHaLower) < 90) {
          underfoot ??= _interp(prevT, t, prevHaLower, haLower, 0);
        }
      }
      prevSun = sAlt;
      prevMoon = mAlt;
      prevHa = ha;
      prevHaLower = haLower;
      prevT = t;
    }

    final phase = moonPhase(start.add(const Duration(hours: 12)));
    final periods = <SolunarPeriod>[
      if (transit != null) SolunarPeriod.around(transit, SolunarKind.major, 'Mond im Süden'),
      if (underfoot != null) SolunarPeriod.around(underfoot, SolunarKind.major, 'Mond im Norden'),
      if (moonrise != null) SolunarPeriod.around(moonrise, SolunarKind.minor, 'Mondaufgang'),
      if (moonset != null) SolunarPeriod.around(moonset, SolunarKind.minor, 'Monduntergang'),
    ]..sort((a, b) => a.center.compareTo(b.center));

    return DayAstro(
      date: start,
      sunrise: sunrise,
      sunset: sunset,
      moonrise: moonrise,
      moonset: moonset,
      moonTransit: transit,
      moonUnderfoot: underfoot,
      moonPhase: phase,
      moonIllumination: (1 - math.cos(2 * math.pi * phase)) / 2,
      solunar: periods,
    );
  }

  static DateTime _interp(DateTime t0, DateTime t1, double v0, double v1, double target) {
    final frac = (v1 - v0).abs() < 1e-9 ? 0.0 : ((target - v0) / (v1 - v0)).clamp(0.0, 1.0);
    final ms = t1.difference(t0).inMilliseconds * frac;
    return t0.add(Duration(milliseconds: ms.round()));
  }
}

class _SunPos {
  const _SunPos(this.lon, this.meanAnomaly, this.perihelion);
  final double lon;
  final double meanAnomaly;
  final double perihelion;
}

class _MoonPos {
  const _MoonPos(this.lon, this.lat, this.r);
  final double lon;
  final double lat;
  final double r;
}

enum SolunarKind { major, minor }

class SolunarPeriod {
  const SolunarPeriod(this.start, this.end, this.center, this.kind, this.label);

  factory SolunarPeriod.around(DateTime center, SolunarKind kind, String label) {
    final half = kind == SolunarKind.major ? const Duration(hours: 1) : const Duration(minutes: 30);
    return SolunarPeriod(center.subtract(half), center.add(half), center, kind, label);
  }

  final DateTime start;
  final DateTime end;
  final DateTime center;
  final SolunarKind kind;
  final String label;

  bool contains(DateTime t) => !t.isBefore(start) && !t.isAfter(end);
}

class DayAstro {
  const DayAstro({
    required this.date,
    required this.sunrise,
    required this.sunset,
    required this.moonrise,
    required this.moonset,
    required this.moonTransit,
    required this.moonUnderfoot,
    required this.moonPhase,
    required this.moonIllumination,
    required this.solunar,
  });

  final DateTime date;
  final DateTime? sunrise;
  final DateTime? sunset;
  final DateTime? moonrise;
  final DateTime? moonset;
  final DateTime? moonTransit;
  final DateTime? moonUnderfoot;
  final double moonPhase;
  final double moonIllumination;
  final List<SolunarPeriod> solunar;

  String get moonPhaseName => Astro.phaseName(moonPhase);
}
