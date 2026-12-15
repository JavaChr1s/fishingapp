/// Forellenhof oder Angelteich aus der Teich-API (`server/ponds-worker`).
///
/// Name und Adresse stammen aus OpenStreetMap, Sterne live von Google.
/// Google-Inhalte dürfen laut Google-Bedingungen nicht gespeichert werden,
/// deshalb werden Teiche nie in den App-Daten abgelegt.
class Pond {
  const Pond({
    required this.name,
    this.hasName = true,
    required this.lat,
    required this.lng,
    required this.distanceKm,
    this.address,
    this.rating,
    this.ratingCount = 0,
    this.placeId,
    this.mapsUri,
    this.website,
    this.phone,
    this.openingHours,
    this.source = 'osm',
  });

  final String name;

  /// `false`, wenn nur Google den Teich kennt. Den Google-Namen bekommen nur
  /// Pro-Nutzer live, alle anderen sehen ihn in Google Maps.
  final bool hasName;
  final double lat;
  final double lng;
  final double distanceKm;
  final String? address;
  final double? rating;
  final int ratingCount;
  final String? placeId;
  final String? mapsUri;
  final String? website;
  final String? phone;
  final String? openingHours;

  /// `osm`, `google` oder `osm+google`.
  final String source;

  bool get hasRating => rating != null && ratingCount > 0;
  bool get fromOsm => source.contains('osm');
  bool get fromGoogle => source.contains('google');

  String get id => placeId ?? '$name@${lat.toStringAsFixed(4)},${lng.toStringAsFixed(4)}';

  factory Pond.fromJson(Map<String, dynamic> j) {
    final name = (j['name'] as String?)?.trim() ?? '';
    return Pond(
        name: name.isNotEmpty ? name : 'Angelteich',
        hasName: name.isNotEmpty,
        lat: (j['lat'] as num).toDouble(),
        lng: (j['lng'] as num).toDouble(),
        distanceKm: (j['distanceKm'] as num?)?.toDouble() ?? 0,
        address: j['address'] as String?,
        rating: (j['rating'] as num?)?.toDouble(),
        ratingCount: (j['ratingCount'] as num?)?.toInt() ?? 0,
        placeId: j['placeId'] as String?,
        mapsUri: j['mapsUri'] as String?,
        website: j['website'] as String?,
        phone: j['phone'] as String?,
        openingHours: j['openingHours'] as String?,
        source: j['source'] as String? ?? 'osm',
      );
  }
}

/// Warum (keine) Google-Sterne geliefert wurden.
enum RatingStatus {
  live,
  budget,
  deviceLimit,
  error,
  skipped;

  static RatingStatus parse(String? s) => switch (s) {
        'live' => RatingStatus.live,
        'budget' => RatingStatus.budget,
        'device_limit' => RatingStatus.deviceLimit,
        'error' => RatingStatus.error,
        _ => RatingStatus.skipped,
      };

  String? get message => switch (this) {
        RatingStatus.live => null,
        RatingStatus.budget => 'Google-Bewertungen sind für diesen Monat aufgebraucht. Tippe auf einen Teich, um die Sterne in Google Maps zu sehen.',
        RatingStatus.deviceLimit => 'Du hast heute schon viele Suchen gemacht. Bewertungen gibt es morgen wieder, die Teiche siehst du trotzdem.',
        RatingStatus.error => 'Google-Bewertungen konnten gerade nicht geladen werden.',
        RatingStatus.skipped => null,
      };
}

class PondSearchResult {
  const PondSearchResult({
    required this.ponds,
    required this.ratings,
    required this.centerLat,
    required this.centerLng,
    required this.radiusKm,
    this.osmFailed = false,
  });
  final List<Pond> ponds;
  /// Der Worker hat die OpenStreetMap-Liste nicht bekommen. Eine leere Liste
  /// heißt dann nicht „hier gibt es keine Teiche“.
  final bool osmFailed;
  final RatingStatus ratings;
  final double centerLat;
  final double centerLng;
  final double radiusKm;
}
