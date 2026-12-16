import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/species_catalog.dart';
import '../models/species.dart';

/// Ein Vorschlag der Fischerkennung.
class FishSuggestion {
  const FishSuggestion({required this.species, required this.confidence, this.reason = ''});

  final Species species;

  /// Sicherheit 0..100, wie vom Modell geschätzt.
  final int confidence;
  final String reason;
}

class FishRecognitionResult {
  const FishRecognitionResult({required this.containsFish, required this.suggestions});

  final bool containsFish;
  final List<FishSuggestion> suggestions;

  bool get isEmpty => suggestions.isEmpty;
}

/// Ob und warum die Erkennung auf diesem Gerät verfügbar ist.
enum FishRecognitionStatus {
  available,

  /// Gerät kann Apple Intelligence nicht (z. B. iPhone 14 oder älter).
  deviceNotEligible,

  /// Apple Intelligence ist in den Einstellungen ausgeschaltet.
  appleIntelligenceNotEnabled,

  /// Modell wird noch geladen.
  modelNotReady,

  /// Älteres iOS, Android oder Web.
  unsupported;

  static FishRecognitionStatus parse(String? s) =>
      values.firstWhere((v) => v.name == s, orElse: () => FishRecognitionStatus.unsupported);

  /// Hinweis für den Nutzer, wenn die Erkennung grundsätzlich ginge, aber gerade nicht.
  String? get hint => switch (this) {
        appleIntelligenceNotEnabled => 'Schalte Apple Intelligence in den iOS-Einstellungen ein, '
            'dann erkennt Fangfuchs die Fischart auf deinem Foto.',
        modelNotReady => 'Apple Intelligence wird gerade noch geladen. Versuch es gleich noch einmal.',
        _ => null,
      };

  /// Lohnt es sich, die Funktion in der Oberfläche überhaupt zu zeigen?
  bool get worthShowing => this == available || this == appleIntelligenceNotEnabled || this == modelNotReady;
}

class FishRecognitionException implements Exception {
  const FishRecognitionException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Erkennt die Fischart auf einem Foto. Läuft komplett auf dem Gerät
/// (Apple Foundation Models ab iOS 27), das Foto verlässt das Telefon nicht.
abstract class FishRecognizer {
  Future<FishRecognitionStatus> status();

  /// [imagePath] ist ein absoluter Dateipfad.
  Future<FishRecognitionResult> identify(String imagePath);
}

class AppleFishRecognizer implements FishRecognizer {
  AppleFishRecognizer({MethodChannel? channel, List<Species>? catalog})
      : _channel = channel ?? const MethodChannel('de.fangfuchs/fish_id'),
        _catalog = catalog ?? speciesCatalog;

  final MethodChannel _channel;
  final List<Species> _catalog;

  @override
  Future<FishRecognitionStatus> status() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return FishRecognitionStatus.unsupported;
    try {
      return FishRecognitionStatus.parse(await _channel.invokeMethod<String>('availability'));
    } on MissingPluginException {
      return FishRecognitionStatus.unsupported;
    } on PlatformException {
      return FishRecognitionStatus.unsupported;
    }
  }

  @override
  Future<FishRecognitionResult> identify(String imagePath) async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>('identify', {
        'path': imagePath,
        'species': [
          for (final s in _catalog) {'id': s.id, 'name': s.name, 'latin': s.latin},
        ],
      });
      return parseRecognition(raw ?? const {}, _catalog);
    } on PlatformException catch (e) {
      throw FishRecognitionException(_friendlyError(e));
    } on MissingPluginException {
      throw const FishRecognitionException('Fischerkennung ist auf diesem Gerät nicht verfügbar.');
    }
  }

  static String _friendlyError(PlatformException e) => switch (e.code) {
        'unsupported' => 'Fischerkennung braucht iOS 27 und ein Gerät mit Apple Intelligence.',
        'image' => 'Das Foto konnte nicht gelesen werden.',
        'guardrail' => 'Apple Intelligence hat das Foto nicht ausgewertet. Versuch ein anderes Bild.',
        _ => 'Fischerkennung fehlgeschlagen. Wähle die Art bitte von Hand.',
      };
}

/// Wandelt die Antwort der iOS-Seite in Vorschläge um. Unbekannte Arten
/// werden über Name oder lateinischen Namen zugeordnet oder verworfen,
/// doppelte Arten zusammengefasst.
@visibleForTesting
FishRecognitionResult parseRecognition(Map<String, dynamic> raw, List<Species> catalog) {
  final byId = {for (final s in catalog) s.id: s};
  Species? lookup(String key) {
    final k = key.trim();
    if (k.isEmpty) return null;
    final direct = byId[k] ?? byId[k.toLowerCase()];
    if (direct != null) return direct;
    final n = Species.normalize(k);
    for (final s in catalog) {
      if (Species.normalize(s.name) == n || Species.normalize(s.latin) == n) return s;
      if (s.aliases.any((a) => Species.normalize(a) == n)) return s;
    }
    return null;
  }

  final seen = <String>{};
  final suggestions = <FishSuggestion>[];
  for (final c in (raw['candidates'] as List? ?? const [])) {
    if (c is! Map) continue;
    final s = lookup('${c['id'] ?? ''}') ?? lookup('${c['name'] ?? ''}');
    if (s == null || !seen.add(s.id)) continue;
    final conf = (c['confidence'] as num?)?.round().clamp(0, 100) ?? 0;
    suggestions.add(FishSuggestion(species: s, confidence: conf, reason: '${c['reason'] ?? ''}'.trim()));
  }
  suggestions.sort((a, b) => b.confidence.compareTo(a.confidence));
  final containsFish = raw['containsFish'] as bool? ?? suggestions.isNotEmpty;
  return FishRecognitionResult(containsFish: containsFish, suggestions: containsFish ? suggestions.take(3).toList() : const []);
}
