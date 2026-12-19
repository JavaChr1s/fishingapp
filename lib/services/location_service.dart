import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart' as geo;
import 'package:geolocator/geolocator.dart';

import '../models/federal_state.dart';

class GeoPoint {
  const GeoPoint(this.latitude, this.longitude);
  final double latitude;
  final double longitude;
}

/// Landeshauptstädte als Rückfall-Koordinaten für Wetter und Mondzeiten,
/// wenn kein GPS verfügbar ist.
const Map<FederalState, GeoPoint> stateCapitals = {
  FederalState.bw: GeoPoint(48.7758, 9.1829),
  FederalState.by: GeoPoint(48.1351, 11.5820),
  FederalState.be: GeoPoint(52.5200, 13.4050),
  FederalState.bb: GeoPoint(52.3906, 13.0645),
  FederalState.hb: GeoPoint(53.0793, 8.8017),
  FederalState.hh: GeoPoint(53.5511, 9.9937),
  FederalState.he: GeoPoint(50.0782, 8.2398),
  FederalState.mv: GeoPoint(53.6355, 11.4012),
  FederalState.ni: GeoPoint(52.3759, 9.7320),
  FederalState.nw: GeoPoint(51.2277, 6.7735),
  FederalState.rp: GeoPoint(49.9929, 8.2473),
  FederalState.sl: GeoPoint(49.2402, 6.9969),
  FederalState.sn: GeoPoint(51.0504, 13.7373),
  FederalState.st: GeoPoint(52.1205, 11.6276),
  FederalState.sh: GeoPoint(54.3233, 10.1228),
  FederalState.th: GeoPoint(50.9848, 11.0299),
};

class LocationResult {
  const LocationResult(this.point, this.state);
  final GeoPoint point;
  final FederalState? state;
}

/// GPS-Position und Bundesland (per Rückwärts-Geokodierung des Betriebssystems).
class LocationService {
  /// So alt darf die letzte bekannte Position sein, wenn kein frischer Fix kommt.
  static const maxLastKnownAge = Duration(minutes: 3);

  Future<GeoPoint?> currentPosition() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) return null;
      try {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)),
        );
        return GeoPoint(pos.latitude, pos.longitude);
      } on TimeoutException {
        // Kein frischer Fix (z. B. im Gebäude): letzte bekannte Position nur nehmen,
        // wenn sie wenige Minuten alt ist. Eine alte Position zeigt sonst Teiche woanders.
        final last = await Geolocator.getLastKnownPosition();
        if (last != null && DateTime.now().difference(last.timestamp).abs() < maxLastKnownAge) {
          return GeoPoint(last.latitude, last.longitude);
        }
        debugPrint('Standort: kein aktueller GPS-Fix');
        return null;
      }
    } catch (e) {
      debugPrint('Standort nicht verfügbar: $e');
      return null;
    }
  }

  Future<FederalState?> stateFor(GeoPoint p) async {
    if (kIsWeb) return null;
    try {
      final marks = await geo.Geocoding().placemarkFromCoordinates(p.latitude, p.longitude);
      for (final m in marks) {
        if ((m.isoCountryCode ?? 'DE') != 'DE') continue;
        final s = FederalState.fromAdminArea(m.administrativeArea);
        if (s != null) return s;
      }
    } catch (e) {
      debugPrint('Geokodierung fehlgeschlagen: $e');
    }
    return null;
  }

  Future<LocationResult?> locate() async {
    final p = await currentPosition();
    if (p == null) return null;
    return LocationResult(p, await stateFor(p));
  }
}
