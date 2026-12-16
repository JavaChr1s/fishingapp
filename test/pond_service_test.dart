import 'package:flutter_test/flutter_test.dart';
import 'package:fangfuchs/models/pond.dart';
import 'package:fangfuchs/services/pond_service.dart';

void main() {
  group('PondService.parse', () {
    test('merkt sich, wenn die OpenStreetMap-Liste nicht geladen werden konnte', () {
      final res = PondService.parse('{"places":[],"ratings":"off","osm":"error"}', 51.5, 7.0, 25);
      expect(res.ponds, isEmpty);
      expect(res.osmFailed, isTrue);
    });

    test('leere Liste ohne Fehler bleibt ein echtes „nichts gefunden“', () {
      final res = PondService.parse('{"places":[],"ratings":"off","osm":"ok"}', 51.5, 7.0, 25);
      expect(res.osmFailed, isFalse);
      expect(res.ratings, RatingStatus.parse('off'));
    });

    test('ältere Antworten ohne osm-Feld gelten nicht als Fehler', () {
      final res = PondService.parse('{"places":[]}', 51.5, 7.0, 25);
      expect(res.osmFailed, isFalse);
    });
  });
}
