import 'weather.dart';

/// Ein Angeltag bzw. Ansitz: von „Angeln starten“ bis „Beenden“.
///
/// Fänge gehören über ihre Uhrzeit zu einem Angeltag (zwischen [start] und
/// [end]), nicht über eine eigene Verknüpfung. So bleiben auch nachträglich
/// eingetragene oder bearbeitete Fänge richtig zugeordnet.
class FishingSession {
  const FishingSession({
    required this.id,
    required this.start,
    this.end,
    this.spotId,
    this.latitude,
    this.longitude,
    this.weather,
    this.notes,
  });

  final String id;
  final DateTime start;

  /// `null`, solange der Angeltag läuft.
  final DateTime? end;
  final String? spotId;
  final double? latitude;
  final double? longitude;

  /// Wetter beim Start, Grundlage für das Erfolgsprofil.
  final WeatherSnapshot? weather;
  final String? notes;

  bool get isRunning => end == null;

  /// Dauer bis [end] bzw. bis [now], solange der Angeltag läuft.
  Duration duration(DateTime now) {
    final d = (end ?? now).difference(start);
    return d.isNegative ? Duration.zero : d;
  }

  bool contains(DateTime t, DateTime now) => !t.isBefore(start) && !t.isAfter(end ?? now);

  FishingSession copyWith({
    DateTime? start,
    DateTime? end,
    bool clearEnd = false,
    String? spotId,
    bool clearSpot = false,
    WeatherSnapshot? weather,
    String? notes,
  }) =>
      FishingSession(
        id: id,
        start: start ?? this.start,
        end: clearEnd ? null : (end ?? this.end),
        spotId: clearSpot ? null : (spotId ?? this.spotId),
        latitude: latitude,
        longitude: longitude,
        weather: weather ?? this.weather,
        notes: notes ?? this.notes,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'start': start.toIso8601String(),
        if (end != null) 'end': end!.toIso8601String(),
        if (spotId != null) 'spotId': spotId,
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
        if (weather != null) 'weather': weather!.toJson(),
        if (notes != null) 'notes': notes,
      };

  factory FishingSession.fromJson(Map<String, dynamic> j) => FishingSession(
        id: j['id'] as String,
        start: DateTime.parse(j['start'] as String),
        end: j['end'] == null ? null : DateTime.parse(j['end'] as String),
        spotId: j['spotId'] as String?,
        latitude: (j['latitude'] as num?)?.toDouble(),
        longitude: (j['longitude'] as num?)?.toDouble(),
        weather: j['weather'] == null ? null : WeatherSnapshot.fromJson(Map<String, dynamic>.from(j['weather'] as Map)),
        notes: j['notes'] as String?,
      );
}
