import 'photo_ref.dart';
import 'regulation.dart';
import 'weather.dart';

/// Ein Eintrag im Fangbuch.
class CatchEntry {
  const CatchEntry({
    required this.id,
    required this.speciesId,
    required this.time,
    this.lengthCm,
    this.weightG,
    this.weightEstimated = false,
    this.released = false,
    this.stateCode,
    this.water = WaterType.inland,
    this.latitude,
    this.longitude,
    this.spotId,
    this.bait,
    this.method,
    this.depthM,
    this.waterTempC,
    this.notes,
    this.photos = const [],
    this.weather,
    this.moonPhase,
    this.ruleStatus,
    this.count = 1,
  });

  final String id;
  final String speciesId;
  final DateTime time;
  final double? lengthCm;
  final double? weightG;
  final bool weightEstimated;
  final bool released;
  final String? stateCode;
  final WaterType water;
  final double? latitude;
  final double? longitude;
  final String? spotId;
  final String? bait;
  final String? method;
  final double? depthM;
  final double? waterTempC;
  final String? notes;
  final List<String> photos;
  final WeatherSnapshot? weather;

  /// Mondphase 0..1 (0 = Neumond, 0.5 = Vollmond).
  final double? moonPhase;

  /// Ergebnis der Regelprüfung beim Speichern (z. B. "allowed", "mustRelease").
  final String? ruleStatus;

  /// Anzahl gleichartiger Fische in diesem Eintrag (z. B. ein Barschschwarm).
  /// Länge und Gewicht beziehen sich auf einen typischen Fisch.
  final int count;

  bool get hasLocation => latitude != null && longitude != null;
  bool get kept => !released;

  CatchEntry copyWith({
    String? speciesId,
    DateTime? time,
    double? lengthCm,
    bool clearLength = false,
    double? weightG,
    bool clearWeight = false,
    bool? weightEstimated,
    bool? released,
    String? stateCode,
    WaterType? water,
    double? latitude,
    double? longitude,
    bool clearLocation = false,
    String? spotId,
    bool clearSpot = false,
    String? bait,
    String? method,
    double? depthM,
    double? waterTempC,
    String? notes,
    List<String>? photos,
    WeatherSnapshot? weather,
    double? moonPhase,
    String? ruleStatus,
    int? count,
  }) =>
      CatchEntry(
        id: id,
        speciesId: speciesId ?? this.speciesId,
        time: time ?? this.time,
        lengthCm: clearLength ? null : (lengthCm ?? this.lengthCm),
        weightG: clearWeight ? null : (weightG ?? this.weightG),
        weightEstimated: weightEstimated ?? this.weightEstimated,
        released: released ?? this.released,
        stateCode: stateCode ?? this.stateCode,
        water: water ?? this.water,
        latitude: clearLocation ? null : (latitude ?? this.latitude),
        longitude: clearLocation ? null : (longitude ?? this.longitude),
        spotId: clearSpot ? null : (spotId ?? this.spotId),
        bait: bait ?? this.bait,
        method: method ?? this.method,
        depthM: depthM ?? this.depthM,
        waterTempC: waterTempC ?? this.waterTempC,
        notes: notes ?? this.notes,
        photos: photos ?? this.photos,
        weather: weather ?? this.weather,
        moonPhase: moonPhase ?? this.moonPhase,
        ruleStatus: ruleStatus ?? this.ruleStatus,
        count: count ?? this.count,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'speciesId': speciesId,
        'time': time.toIso8601String(),
        if (lengthCm != null) 'lengthCm': lengthCm,
        if (weightG != null) 'weightG': weightG,
        if (weightEstimated) 'weightEstimated': true,
        'released': released,
        if (stateCode != null) 'stateCode': stateCode,
        'water': water.key,
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
        if (spotId != null) 'spotId': spotId,
        if (bait != null) 'bait': bait,
        if (method != null) 'method': method,
        if (depthM != null) 'depthM': depthM,
        if (waterTempC != null) 'waterTempC': waterTempC,
        if (notes != null) 'notes': notes,
        if (photos.isNotEmpty) 'photos': photos,
        if (weather != null) 'weather': weather!.toJson(),
        if (moonPhase != null) 'moonPhase': moonPhase,
        if (ruleStatus != null) 'ruleStatus': ruleStatus,
        if (count != 1) 'count': count,
      };

  factory CatchEntry.fromJson(Map<String, dynamic> j) => CatchEntry(
        id: j['id'] as String,
        speciesId: j['speciesId'] as String,
        time: DateTime.parse(j['time'] as String),
        lengthCm: (j['lengthCm'] as num?)?.toDouble(),
        weightG: (j['weightG'] as num?)?.toDouble(),
        weightEstimated: j['weightEstimated'] as bool? ?? false,
        released: j['released'] as bool? ?? false,
        stateCode: j['stateCode'] as String?,
        water: WaterType.parse(j['water'] as String?),
        latitude: (j['latitude'] as num?)?.toDouble(),
        longitude: (j['longitude'] as num?)?.toDouble(),
        spotId: j['spotId'] as String?,
        bait: j['bait'] as String?,
        method: j['method'] as String?,
        depthM: (j['depthM'] as num?)?.toDouble(),
        waterTempC: (j['waterTempC'] as num?)?.toDouble(),
        notes: j['notes'] as String?,
        photos: [for (final p in (j['photos'] as List? ?? const [])) normalizePhotoRef(p as String)],
        weather: j['weather'] == null
            ? null
            : WeatherSnapshot.fromJson(Map<String, dynamic>.from(j['weather'] as Map)),
        moonPhase: (j['moonPhase'] as num?)?.toDouble(),
        ruleStatus: j['ruleStatus'] as String?,
        count: ((j['count'] as num?)?.toInt() ?? 1).clamp(1, 999),
      );
}

/// Angelmethoden zur Auswahl.
const List<String> fishingMethods = [
  'Spinnfischen',
  'Grundangeln',
  'Posenangeln',
  'Feedern',
  'Karpfenangeln',
  'Fliegenfischen',
  'Dropshot',
  'Vertikalangeln',
  'Schleppangeln',
  'Eisangeln',
  'Brandungsangeln',
  'Pilken',
  'Stippen',
];
