import 'dart:io';

import 'package:fangfuchs/services/storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Regression: Ein falscher Schalter im bedingten Import (`dart.io` statt
  // `dart.library.io`) ließ die App auf iOS/Android nur im Arbeitsspeicher
  // speichern. Nach jedem Neustart waren Intro, Fänge und Gewässer weg.
  test('Auf Geräten mit Dateisystem wird dauerhaft gespeichert', () {
    expect(createDefaultStore(), isNot(isA<MemoryStore>()));
  });

  test('Kein bedingter Import nutzt den ungültigen Schalter dart.io', () {
    final bad = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      if (RegExp(r'if \(dart\.(?!library\.)').hasMatch(f.readAsStringSync())) bad.add(f.path);
    }
    expect(bad, isEmpty);
  });
}
