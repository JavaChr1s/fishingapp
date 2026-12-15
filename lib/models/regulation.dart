import 'federal_state.dart';

/// Gewässerart, für die eine Regel gilt.
enum WaterType {
  all('all', 'Alle Gewässer'),
  inland('inland', 'Binnengewässer'),
  coastal('coastal', 'Küstengewässer');

  const WaterType(this.key, this.label);
  final String key;
  final String label;

  static WaterType parse(String? s) =>
      values.firstWhere((w) => w.key == s, orElse: () => WaterType.all);
}

/// Ein Tag im Jahr (ohne Jahreszahl), z. B. 15.02.
class DayOfYear implements Comparable<DayOfYear> {
  const DayOfYear(this.month, this.day);

  final int month;
  final int day;

  /// Parst "MM-TT".
  static DayOfYear parse(String s) {
    final parts = s.split('-');
    if (parts.length != 2) throw FormatException('Ungültiges Datum "$s" (erwartet MM-TT)');
    final m = int.parse(parts[0]);
    final d = int.parse(parts[1]);
    if (m < 1 || m > 12 || d < 1 || d > _daysInMonth[m - 1]) {
      throw FormatException('Ungültiges Datum "$s"');
    }
    return DayOfYear(m, d);
  }

  static const _daysInMonth = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];

  factory DayOfYear.of(DateTime date) => DayOfYear(date.month, date.day);

  int get key => month * 100 + day;

  @override
  int compareTo(DayOfYear other) => key.compareTo(other.key);

  bool operator <=(DayOfYear o) => key <= o.key;
  bool operator >=(DayOfYear o) => key >= o.key;

  @override
  bool operator ==(Object other) => other is DayOfYear && other.key == key;

  @override
  int get hashCode => key;

  /// Konkretes Datum in einem Jahr. 29.02. wird in Nicht-Schaltjahren zum 28.02.
  DateTime inYear(int year) {
    if (month == 2 && day == 29 && !_isLeap(year)) return DateTime(year, 2, 28);
    return DateTime(year, month, day);
  }

  static bool _isLeap(int y) => (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;

  String format() => '${day.toString().padLeft(2, '0')}.${month.toString().padLeft(2, '0')}.';

  @override
  String toString() => format();
}

/// Schonzeit von–bis (jeweils einschließlich). Kann über den Jahreswechsel gehen.
class ClosedSeason {
  const ClosedSeason(this.from, this.to);

  final DayOfYear from;
  final DayOfYear to;

  static ClosedSeason parse(String s) {
    final parts = s.split('/');
    if (parts.length != 2) throw FormatException('Ungültige Schonzeit "$s" (erwartet MM-TT/MM-TT)');
    return ClosedSeason(DayOfYear.parse(parts[0].trim()), DayOfYear.parse(parts[1].trim()));
  }

  bool get wrapsYear => from.key > to.key;

  bool contains(DateTime date) {
    var d = DayOfYear.of(date);
    // "bis 28.02." schließt in Schaltjahren den 29.02. mit ein, "bis 29.02." ebenso den 28.02.
    if (to.month == 2 && to.day == 28 && d.month == 2 && d.day == 29) {
      d = const DayOfYear(2, 28);
    }
    if (wrapsYear) return d >= from || d <= to;
    return d >= from && d <= to;
  }

  /// Nächster Tag nach Ende der Schonzeit, ausgehend von [date] (das in der Schonzeit liegt).
  DateTime endsAfter(DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    var end = _lastDay(day.year);
    if (end.isBefore(day)) end = _lastDay(day.year + 1);
    return end;
  }

  /// Letzter Schontag im Jahr [year]. „Bis 28.02.“ meint das Monatsende und
  /// schließt in Schaltjahren den 29.02. ein (wie in [contains]).
  DateTime _lastDay(int year) {
    if (to.month == 2 && to.day == 28 && DayOfYear._isLeap(year)) return DateTime(year, 2, 29);
    return to.inYear(year);
  }

  /// Nächster Beginn der Schonzeit ab [date].
  DateTime nextStart(DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    var start = from.inYear(day.year);
    if (start.isBefore(day)) start = from.inYear(day.year + 1);
    return start;
  }

  String format() => '${from.format()} – ${to.format()}';

  String toJson() =>
      '${from.month.toString().padLeft(2, '0')}-${from.day.toString().padLeft(2, '0')}/'
      '${to.month.toString().padLeft(2, '0')}-${to.day.toString().padLeft(2, '0')}';
}

/// Eine Regel für eine Art in einem Bundesland oder Gewässer.
class SpeciesRule {
  const SpeciesRule({
    required this.speciesId,
    this.closedSeasons = const [],
    this.minCm,
    this.maxCm,
    this.protectedYearRound = false,
    this.dailyLimit,
    this.water = WaterType.all,
    this.condition,
    this.note,
    this.ref,
    this.uncertain = false,
  });

  final String speciesId;
  final List<ClosedSeason> closedSeasons;
  final double? minCm;
  final double? maxCm;
  final bool protectedYearRound;
  final int? dailyLimit;
  final WaterType water;

  /// Wenn gesetzt, gilt die Regel nur unter dieser Bedingung (z. B. "nur Rheinhauptstrom").
  final String? condition;
  final String? note;
  final String? ref;
  final bool uncertain;

  bool get isConditional => condition != null && condition!.isNotEmpty;

  bool appliesTo(WaterType w) => water == WaterType.all || w == WaterType.all || water == w;

  bool isClosedOn(DateTime date) => closedSeasons.any((s) => s.contains(date));

  factory SpeciesRule.fromJson(Map<String, dynamic> j) {
    final allowed = {
      'species', 'closed', 'minCm', 'maxCm', 'protected', 'dailyLimit', 'water',
      'condition', 'note', 'ref', 'uncertain',
    };
    final unknown = j.keys.where((k) => !allowed.contains(k)).toList();
    if (unknown.isNotEmpty) {
      throw FormatException('Unbekannte Felder in Regel für ${j['species']}: $unknown');
    }
    return SpeciesRule(
      speciesId: j['species'] as String,
      closedSeasons: [
        for (final s in (j['closed'] as List? ?? const [])) ClosedSeason.parse(s as String),
      ],
      minCm: (j['minCm'] as num?)?.toDouble(),
      maxCm: (j['maxCm'] as num?)?.toDouble(),
      protectedYearRound: j['protected'] as bool? ?? false,
      dailyLimit: j['dailyLimit'] as int?,
      water: WaterType.parse(j['water'] as String?),
      condition: j['condition'] as String?,
      note: j['note'] as String?,
      ref: j['ref'] as String?,
      uncertain: j['uncertain'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'species': speciesId,
        if (closedSeasons.isNotEmpty) 'closed': [for (final s in closedSeasons) s.toJson()],
        if (minCm != null) 'minCm': minCm,
        if (maxCm != null) 'maxCm': maxCm,
        if (protectedYearRound) 'protected': true,
        if (dailyLimit != null) 'dailyLimit': dailyLimit,
        if (water != WaterType.all) 'water': water.key,
        if (condition != null) 'condition': condition,
        if (note != null) 'note': note,
        if (ref != null) 'ref': ref,
        if (uncertain) 'uncertain': true,
      };

  /// Kurze Beschreibung, z. B. "Schonzeit 15.02.–30.04. · ab 45 cm".
  String summary() {
    final parts = <String>[];
    if (protectedYearRound) parts.add('ganzjährig geschont');
    if (closedSeasons.isNotEmpty) {
      parts.add('Schonzeit ${closedSeasons.map((s) => s.format()).join(', ')}');
    }
    if (minCm != null && maxCm != null) {
      parts.add('Entnahme ${_cm(minCm!)}–${_cm(maxCm!)} cm');
    } else if (minCm != null) {
      parts.add('ab ${_cm(minCm!)} cm');
    } else if (maxCm != null) {
      parts.add('bis ${_cm(maxCm!)} cm');
    }
    if (dailyLimit != null) parts.add('max. $dailyLimit/Tag');
    if (parts.isEmpty) parts.add('keine Schonzeit, kein Mindestmaß');
    return parts.join(' · ');
  }

  static String _cm(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
}

class RegulationSource {
  const RegulationSource(this.title, this.url);
  final String title;
  final String url;
}

enum Verification { official, secondary }

/// Regeldaten eines Bundeslands, geladen aus `assets/regulations/<CODE>.json`.
class StateRegulation {
  const StateRegulation({
    required this.state,
    required this.legalBasis,
    required this.lastChecked,
    required this.verification,
    required this.sources,
    required this.notes,
    required this.rules,
  });

  final FederalState state;
  final String legalBasis;
  final DateTime lastChecked;
  final Verification verification;
  final List<RegulationSource> sources;
  final List<String> notes;
  final List<SpeciesRule> rules;

  bool get isVerified => verification == Verification.official;

  List<SpeciesRule> rulesFor(String speciesId, {WaterType water = WaterType.all}) =>
      rules.where((r) => r.speciesId == speciesId && r.appliesTo(water)).toList();

  Set<String> get speciesIds => {for (final r in rules) r.speciesId};

  factory StateRegulation.fromJson(Map<String, dynamic> j) {
    final state = FederalState.fromCode(j['state'] as String?);
    if (state == null) throw FormatException('Unbekanntes Bundesland: ${j['state']}');
    final verification = switch (j['verification']) {
      'official' => Verification.official,
      'secondary' => Verification.secondary,
      final v => throw FormatException('verification muss official oder secondary sein, nicht $v'),
    };
    return StateRegulation(
      state: state,
      legalBasis: j['legalBasis'] as String,
      lastChecked: DateTime.parse(j['lastChecked'] as String),
      verification: verification,
      sources: [
        for (final s in (j['sources'] as List))
          RegulationSource((s as Map)['title'] as String, s['url'] as String),
      ],
      notes: [for (final n in (j['notes'] as List? ?? const [])) n as String],
      rules: [
        for (final r in (j['rules'] as List)) SpeciesRule.fromJson(Map<String, dynamic>.from(r as Map)),
      ],
    );
  }
}
