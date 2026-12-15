import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/pond.dart';

/// Client für die Teich-API (Cloudflare Worker unter `server/ponds-worker`).
///
/// URL und Token kommen beim Build per `--dart-define`:
/// `PONDS_API_URL` und `PONDS_API_TOKEN` (siehe docs/RELEASE.md).
class PondService {
  PondService({http.Client? client, String? baseUrl, String? token, this.deviceId})
      : _client = client ?? http.Client(),
        baseUrl = baseUrl ?? const String.fromEnvironment('PONDS_API_URL'),
        token = token ?? const String.fromEnvironment('PONDS_API_TOKEN');

  final http.Client _client;
  final String baseUrl;
  final String token;
  /// Anonyme Installations-ID für das Tageslimit im Worker. Wird sonst
  /// einmalig zufällig erzeugt und lokal gespeichert.
  final String? deviceId;

  static const _deviceKey = 'kescher_ponds_device';

  Future<String> _device() async {
    if (deviceId != null) return deviceId!;
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString(_deviceKey);
    if (id == null) {
      id = const Uuid().v4();
      await prefs.setString(_deviceKey, id);
    }
    return id;
  }

  bool get isConfigured => baseUrl.isNotEmpty;

  Future<PondSearchResult> search(double lat, double lng, {double radiusKm = 25, bool ratings = true}) async {
    if (!isConfigured) throw const PondException('Die Teichsuche ist in dieser Version noch nicht eingerichtet.');
    final uri = Uri.parse(baseUrl).replace(path: '/v1/ponds', queryParameters: {
      'lat': lat.toStringAsFixed(4),
      'lng': lng.toStringAsFixed(4),
      'radius_km': radiusKm.round().toString(),
      'ratings': ratings ? '1' : '0',
    });
    final http.Response res;
    try {
      final device = await _device();
      res = await _client.get(uri, headers: {'X-Kescher-Token': token, 'X-Kescher-Device': device}).timeout(const Duration(seconds: 25));
    } catch (_) {
      throw const PondException('Keine Verbindung. Bitte prüfe dein Internet.');
    }
    if (res.statusCode != 200) throw PondException('Teichsuche nicht erreichbar (${res.statusCode}).');
    return parse(utf8.decode(res.bodyBytes), lat, lng, radiusKm);
  }

  static PondSearchResult parse(String body, double lat, double lng, double radiusKm) {
    final j = jsonDecode(body) as Map<String, dynamic>;
    final ponds = [
      for (final p in (j['places'] as List? ?? const [])) Pond.fromJson((p as Map).cast<String, dynamic>()),
    ]..sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    return PondSearchResult(
      ponds: ponds,
      ratings: RatingStatus.parse(j['ratings'] as String?),
      centerLat: lat,
      centerLng: lng,
      radiusKm: radiusKm,
      osmFailed: j['osm'] == 'error',
    );
  }
}

class PondException implements Exception {
  const PondException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Filter und Sortierung der Trefferliste (rein, damit testbar).
enum PondSort { distance, rating }

List<Pond> filterPonds(List<Pond> ponds, {double minStars = 0, double maxKm = 1e9, PondSort sort = PondSort.distance}) {
  final out = ponds.where((p) => p.distanceKm <= maxKm && (minStars <= 0 || (p.rating ?? 0) >= minStars)).toList();
  switch (sort) {
    case PondSort.distance:
      out.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    case PondSort.rating:
      out.sort((a, b) {
        final r = (b.rating ?? 0).compareTo(a.rating ?? 0);
        return r != 0 ? r : b.ratingCount.compareTo(a.ratingCount);
      });
  }
  return out;
}

/// Luftlinie in km.
double haversineKm(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a = math.pow(math.sin(dLat / 2), 2) + math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * r * math.asin(math.sqrt(a));
}
