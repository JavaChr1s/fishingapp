import 'regulation.dart';

/// Ein privates Gewässer bzw. ein Angelplatz mit optionalen eigenen Regeln
/// (z. B. aus der Gewässerordnung des Vereins oder der Gastkarte).
class Spot {
  const Spot({
    required this.id,
    required this.name,
    this.latitude,
    this.longitude,
    this.water = WaterType.inland,
    this.stateCode,
    this.notes,
    this.permitInfo,
    this.rules = const [],
    this.favorite = false,
  });

  final String id;
  final String name;
  final double? latitude;
  final double? longitude;
  final WaterType water;
  final String? stateCode;
  final String? notes;

  /// Erlaubnisschein / Verein / Kartenausgabe.
  final String? permitInfo;

  /// Eigene Regeln, zusätzlich zu den Landesregeln.
  final List<SpeciesRule> rules;
  final bool favorite;

  bool get hasLocation => latitude != null && longitude != null;

  Spot copyWith({
    String? name,
    double? latitude,
    double? longitude,
    bool clearLocation = false,
    WaterType? water,
    String? stateCode,
    String? notes,
    String? permitInfo,
    List<SpeciesRule>? rules,
    bool? favorite,
  }) =>
      Spot(
        id: id,
        name: name ?? this.name,
        latitude: clearLocation ? null : (latitude ?? this.latitude),
        longitude: clearLocation ? null : (longitude ?? this.longitude),
        water: water ?? this.water,
        stateCode: stateCode ?? this.stateCode,
        notes: notes ?? this.notes,
        permitInfo: permitInfo ?? this.permitInfo,
        rules: rules ?? this.rules,
        favorite: favorite ?? this.favorite,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
        'water': water.key,
        if (stateCode != null) 'stateCode': stateCode,
        if (notes != null) 'notes': notes,
        if (permitInfo != null) 'permitInfo': permitInfo,
        if (rules.isNotEmpty) 'rules': [for (final r in rules) r.toJson()],
        if (favorite) 'favorite': true,
      };

  factory Spot.fromJson(Map<String, dynamic> j) => Spot(
        id: j['id'] as String,
        name: j['name'] as String,
        latitude: (j['latitude'] as num?)?.toDouble(),
        longitude: (j['longitude'] as num?)?.toDouble(),
        water: WaterType.parse(j['water'] as String?),
        stateCode: j['stateCode'] as String?,
        notes: j['notes'] as String?,
        permitInfo: j['permitInfo'] as String?,
        rules: [
          for (final r in (j['rules'] as List? ?? const []))
            SpeciesRule.fromJson(Map<String, dynamic>.from(r as Map)),
        ],
        favorite: j['favorite'] as bool? ?? false,
      );
}
