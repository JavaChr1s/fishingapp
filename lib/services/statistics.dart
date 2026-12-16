import '../data/species_catalog.dart';
import '../models/catch_entry.dart';
import 'astro.dart';

class CountEntry<T> {
  const CountEntry(this.key, this.count);
  final T key;
  final int count;
}

class PersonalBest {
  const PersonalBest(this.speciesId, this.longest, this.heaviest, this.count);
  final String speciesId;
  final CatchEntry? longest;
  final CatchEntry? heaviest;
  final int count;
}

class CatchStatistics {
  CatchStatistics(List<CatchEntry> catches, {int? year})
      : catches = year == null ? catches : catches.where((c) => c.time.year == year).toList();

  final List<CatchEntry> catches;

  /// Anzahl Fische (ein Eintrag kann mehrere gleichartige Fische enthalten).
  int get total => catches.fold(0, (sum, c) => sum + c.count);
  int get released => catches.where((c) => c.released).fold(0, (sum, c) => sum + c.count);
  int get kept => total - released;
  int get speciesCount => catches.map((c) => c.speciesId).toSet().length;
  double get releaseRate => total == 0 ? 0 : released / total;

  double get totalWeightKg =>
      catches.fold<double>(0, (sum, c) => sum + (c.weightG ?? 0) * c.count) / 1000;

  int get fishingDays => catches.map((c) => DateTime(c.time.year, c.time.month, c.time.day)).toSet().length;

  List<CountEntry<String>> bySpecies() => _count(catches.map((c) => (c.speciesId, c.count)));

  List<CountEntry<String>> byBait() =>
      _count(catches.where((c) => (c.bait ?? '').trim().isNotEmpty).map((c) => (c.bait!.trim(), c.count)));

  List<CountEntry<String>> byMethod() =>
      _count(catches.where((c) => (c.method ?? '').isNotEmpty).map((c) => (c.method!, c.count)));

  List<CountEntry<String>> bySpot(Map<String, String> spotNames) => _count(
      catches.where((c) => c.spotId != null && spotNames.containsKey(c.spotId)).map((c) => (spotNames[c.spotId]!, c.count)));

  /// Fänge je Monat (Index 0 = Januar).
  List<int> byMonth() {
    final m = List<int>.filled(12, 0);
    for (final c in catches) {
      m[c.time.month - 1] += c.count;
    }
    return m;
  }

  /// Fänge je Stunde (0..23).
  List<int> byHour() {
    final h = List<int>.filled(24, 0);
    for (final c in catches) {
      h[c.time.hour] += c.count;
    }
    return h;
  }

  /// Fänge je Mondphase in 8 Abschnitten (0 = Neumond, 4 = Vollmond).
  List<int> byMoonPhase() {
    final m = List<int>.filled(8, 0);
    for (final c in catches) {
      final p = c.moonPhase ?? const Astro().moonPhase(c.time);
      m[((p * 8).round()) % 8] += c.count;
    }
    return m;
  }

  /// Fänge nach Luftdrucktrend.
  List<CountEntry<String>> byPressureTrend() =>
      _count(catches.where((c) => c.weather?.pressureTrend3h != null).map((c) => (c.weather!.pressureTrendLabel, c.count)));

  List<PersonalBest> personalBests() {
    final bySpecies = <String, List<CatchEntry>>{};
    for (final c in catches) {
      bySpecies.putIfAbsent(c.speciesId, () => []).add(c);
    }
    final result = <PersonalBest>[];
    bySpecies.forEach((id, list) {
      CatchEntry? longest;
      CatchEntry? heaviest;
      for (final c in list) {
        if (c.lengthCm != null && (longest == null || c.lengthCm! > longest.lengthCm!)) longest = c;
        if (c.weightG != null && (heaviest == null || c.weightG! > heaviest.weightG!)) heaviest = c;
      }
      result.add(PersonalBest(id, longest, heaviest, list.fold(0, (sum, c) => sum + c.count)));
    });
    result.sort((a, b) => b.count.compareTo(a.count));
    return result;
  }

  CatchEntry? biggestCatch() {
    CatchEntry? best;
    for (final c in catches) {
      if (c.weightG == null) continue;
      if (best == null || c.weightG! > best.weightG!) best = c;
    }
    return best;
  }

  /// Beste Stunde laut eigenem Fangbuch, z. B. "06–07 Uhr".
  int? bestHour() {
    final h = byHour();
    var best = -1;
    var max = 0;
    for (var i = 0; i < 24; i++) {
      if (h[i] > max) {
        max = h[i];
        best = i;
      }
    }
    return best < 0 ? null : best;
  }

  static List<CountEntry<String>> _count(Iterable<(String, int)> keys) {
    final map = <String, int>{};
    for (final (k, n) in keys) {
      map[k] = (map[k] ?? 0) + n;
    }
    final list = [for (final e in map.entries) CountEntry(e.key, e.value)];
    list.sort((a, b) => b.count.compareTo(a.count));
    return list;
  }
}

// --------------------------------------------------------------------------- Erfolge

class Achievement {
  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.emoji,
    required this.progress,
    required this.target,
  });

  final String id;
  final String title;
  final String description;
  final String emoji;
  final int progress;
  final int target;

  bool get unlocked => progress >= target;
  double get ratio => target == 0 ? 1 : (progress / target).clamp(0, 1).toDouble();
}

/// Erfolge machen das Fangbuch zum Spiel und motivieren zum regelmäßigen Eintragen.
List<Achievement> computeAchievements(List<CatchEntry> catches) {
  final species = catches.map((c) => c.speciesId).toSet();
  int countSpecies(String id) => catches.where((c) => c.speciesId == id).length;
  bool hasLength(String id, double cm) => catches.any((c) => c.speciesId == id && (c.lengthCm ?? 0) >= cm);
  final night = catches.where((c) => c.time.hour >= 22 || c.time.hour < 4).length;
  final early = catches.where((c) => c.time.hour >= 4 && c.time.hour < 6).length;
  final releasedCount = catches.where((c) => c.released).length;
  final rain = catches.where((c) => ['rain', 'sleet', 'snow', 'thunderstorm'].contains(c.weather?.icon)).length;
  final winter = catches.where((c) => c.time.month == 12 || c.time.month <= 2).length;
  const bigFive = ['hecht', 'zander', 'barsch', 'wels', 'karpfen'];
  final bigFiveDone = bigFive.where(species.contains).length;
  final marine = catches.where((c) => findSpecies(c.speciesId)?.group.name == 'marine').map((c) => c.speciesId).toSet();
  final photos = catches.where((c) => c.photos.isNotEmpty).length;

  return [
    Achievement(id: 'first', title: 'Petri Heil!', description: 'Ersten Fang eingetragen', emoji: '🎣', progress: catches.length, target: 1),
    Achievement(id: 'ten', title: 'Stammgast', description: '10 Fänge im Fangbuch', emoji: '📒', progress: catches.length, target: 10),
    Achievement(id: 'fifty', title: 'Routinier', description: '50 Fänge im Fangbuch', emoji: '🏅', progress: catches.length, target: 50),
    Achievement(id: 'hundred', title: 'Fangmaschine', description: '100 Fänge im Fangbuch', emoji: '🏆', progress: catches.length, target: 100),
    Achievement(id: 'species5', title: 'Vielfalt', description: '5 verschiedene Arten', emoji: '🐟', progress: species.length, target: 5),
    Achievement(id: 'species15', title: 'Artenkenner', description: '15 verschiedene Arten', emoji: '🧭', progress: species.length, target: 15),
    Achievement(id: 'bigfive', title: 'Big Five', description: 'Hecht, Zander, Barsch, Wels und Karpfen', emoji: '🖐️', progress: bigFiveDone, target: 5),
    Achievement(id: 'meterpike', title: 'Meterhecht', description: 'Hecht ab 100 cm', emoji: '🐊', progress: hasLength('hecht', 100) ? 1 : 0, target: 1),
    Achievement(id: 'zander80', title: 'Glasauge', description: 'Zander ab 80 cm', emoji: '👁️', progress: hasLength('zander', 80) ? 1 : 0, target: 1),
    Achievement(id: 'perch40', title: 'Klodeckel', description: 'Barsch ab 40 cm', emoji: '🎯', progress: hasLength('barsch', 40) ? 1 : 0, target: 1),
    Achievement(id: 'carp', title: 'Karpfenflüsterer', description: '10 Karpfen gefangen', emoji: '🥔', progress: countSpecies('karpfen'), target: 10),
    Achievement(id: 'night', title: 'Nachteule', description: '5 Fänge zwischen 22 und 4 Uhr', emoji: '🦉', progress: night, target: 5),
    Achievement(id: 'early', title: 'Frühaufsteher', description: '5 Fänge vor 6 Uhr morgens', emoji: '🌅', progress: early, target: 5),
    Achievement(id: 'release', title: 'Catch & Release', description: '10 Fische schonend zurückgesetzt', emoji: '💚', progress: releasedCount, target: 10),
    Achievement(id: 'rain', title: 'Wetterfest', description: '3 Fänge bei Regen oder Schnee', emoji: '🌧️', progress: rain, target: 3),
    Achievement(id: 'winter', title: 'Eisheiliger', description: '5 Fänge im Winter', emoji: '❄️', progress: winter, target: 5),
    Achievement(id: 'sea', title: 'Salzwasser', description: '3 Meeresfischarten', emoji: '🌊', progress: marine.length, target: 3),
    Achievement(id: 'photo', title: 'Fotograf', description: '10 Fänge mit Foto', emoji: '📸', progress: photos, target: 10),
  ];
}
