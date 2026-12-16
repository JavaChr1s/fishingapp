import 'package:flutter_test/flutter_test.dart';
import 'package:fangfuchs/models/app_data.dart';
import 'package:fangfuchs/models/catch_entry.dart';
import 'package:fangfuchs/models/spot.dart';
import 'package:fangfuchs/services/sync/sync_engine.dart';

CatchEntry fish(String id, {double? len, List<String> photos = const []}) =>
    CatchEntry(id: id, speciesId: 'hecht', time: DateTime(2026, 5, 1, 6), lengthCm: len, photos: photos);

/// Ein Gerät mit eigenem Speicher und eigenem Abgleich-Stand.
class Device {
  Device(this.data);
  AppData data;
  SyncLedger ledger = const SyncLedger();

  /// Abgleich mit der „Cloud“ (ein gemeinsamer Snapshot).
  SyncSnapshot? sync(SyncSnapshot? cloud, DateTime now) {
    final r = const SyncEngine().reconcile(local: data, ledger: ledger, remote: cloud, now: now);
    data = r.data;
    ledger = r.ledger;
    return r.snapshot;
  }
}

void main() {
  const engine = SyncEngine();
  final t0 = DateTime(2026, 12, 1, 10);
  DateTime t(int minutes) => t0.add(Duration(minutes: minutes));

  test('Erster Abgleich vereint die Daten zweier Geräte', () {
    final a = Device(AppData(catches: [fish('1')], spots: const [Spot(id: 's', name: 'See')]));
    final b = Device(AppData(catches: [fish('2')]));
    var cloud = a.sync(null, t(0));
    cloud = b.sync(cloud, t(1));
    cloud = a.sync(cloud, t(2));
    expect(a.data.catches.map((c) => c.id).toSet(), {'1', '2'});
    expect(b.data.catches.map((c) => c.id).toSet(), {'1', '2'});
    expect(b.data.spots.single.name, 'See');
  });

  test('Änderung auf einem Gerät kommt auf dem anderen an, neueste gewinnt', () {
    final a = Device(AppData(catches: [fish('1', len: 50)]));
    final b = Device(const AppData());
    var cloud = a.sync(null, t(0));
    cloud = b.sync(cloud, t(1));
    b.data = b.data.copyWith(catches: [fish('1', len: 61)]);
    cloud = b.sync(cloud, t(5));
    // A hat inzwischen nichts geändert: Die Änderung von B gewinnt.
    cloud = a.sync(cloud, t(6));
    expect(a.data.catches.single.lengthCm, 61);
    // Beide ändern, die spätere Änderung gewinnt auf beiden Geräten.
    a.data = a.data.copyWith(catches: [fish('1', len: 70)]);
    b.data = b.data.copyWith(catches: [fish('1', len: 72)]);
    cloud = a.sync(cloud, t(10));
    cloud = b.sync(cloud, t(11));
    cloud = a.sync(cloud, t(12));
    expect(a.data.catches.single.lengthCm, 72);
    expect(b.data.catches.single.lengthCm, 72);
  });

  test('Löschen wird übertragen und kommt nicht zurück', () {
    final a = Device(AppData(catches: [fish('1'), fish('2')]));
    final b = Device(const AppData());
    var cloud = a.sync(null, t(0));
    cloud = b.sync(cloud, t(1));
    b.data = b.data.copyWith(catches: b.data.catches.where((c) => c.id != '1').toList());
    cloud = b.sync(cloud, t(2));
    cloud = a.sync(cloud, t(3));
    expect(a.data.catches.map((c) => c.id), ['2']);
    cloud = b.sync(cloud, t(4));
    expect(b.data.catches.map((c) => c.id), ['2']);
    expect(cloud!.tombstones.keys, contains('catch:1'));
  });

  test('Bearbeiten nach dem Löschen auf dem anderen Gerät holt den Eintrag zurück', () {
    final a = Device(AppData(catches: [fish('1', len: 40)]));
    final b = Device(const AppData());
    var cloud = a.sync(null, t(0));
    cloud = b.sync(cloud, t(1));
    a.data = const AppData();
    cloud = a.sync(cloud, t(2));
    b.data = b.data.copyWith(catches: [fish('1', len: 45)]);
    cloud = b.sync(cloud, t(3));
    expect(b.data.catches.single.lengthCm, 45);
    a.sync(cloud, t(4));
    expect(a.data.catches.single.lengthCm, 45);
  });

  test('Unveränderte Daten erzeugen keinen neuen Upload', () {
    final a = Device(AppData(catches: [fish('1')]));
    final cloud = a.sync(null, t(0));
    final r = engine.reconcile(local: a.data, ledger: a.ledger, remote: cloud, now: t(30));
    expect(r.remoteChanged, isFalse);
    expect(r.localChanged, isFalse);
  });

  test('Gerätebezogene Einstellungen bleiben, Name und Bundesland werden geteilt', () {
    final a = Device(const AppData(settings: AppSettings(homeStateCode: 'BY', anglerName: 'Chris', onboardingDone: true)));
    final b = Device(const AppData(settings: AppSettings(useLocation: false)));
    final cloud = a.sync(null, t(0));
    b.sync(cloud, t(1));
    expect(b.data.settings.anglerName, 'Chris');
    expect(b.data.settings.homeStateCode, 'BY');
    expect(b.data.settings.useLocation, isFalse);
    expect(b.data.settings.onboardingDone, isFalse);
  });

  test('Snapshot übersteht JSON, Fotos werden gefunden', () {
    final a = Device(AppData(catches: [fish('1', photos: ['photos/a.jpg', 'blob:x', 'photos/../evil'])]));
    final cloud = a.sync(null, t(0))!;
    final back = SyncSnapshot.decode(cloud.encode());
    expect(back.digest, cloud.digest);
    expect(SyncEngine.photoNames(back), {'a.jpg', 'evil'}); // nur der Dateiname zählt, nie ein Pfad
    final ledger = SyncLedger.fromJson(a.ledger.withLastSync(t(0)).toJson());
    expect(ledger.entries.length, a.ledger.entries.length);
    expect(ledger.lastSync, t(0));
  });

  test('Stand aus neuerer App-Version wird abgelehnt', () {
    expect(() => SyncSnapshot.fromJson({'schemaVersion': 99}), throwsFormatException);
  });

  test('Fingerabdruck hängt nicht von der Reihenfolge der Felder ab', () {
    expect(SyncEngine.fingerprint({'a': 1, 'b': [1, 2]}), SyncEngine.fingerprint({'b': [1, 2], 'a': 1}));
    expect(SyncEngine.fingerprint({'a': 1}), isNot(SyncEngine.fingerprint({'a': 2})));
  });
}
