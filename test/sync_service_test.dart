import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fangfuchs/models/app_data.dart';
import 'package:fangfuchs/models/catch_entry.dart';
import 'package:fangfuchs/services/storage.dart';
import 'package:fangfuchs/services/sync/lan_transfer.dart';
import 'package:fangfuchs/services/sync/sync_backend.dart';
import 'package:fangfuchs/services/sync/sync_service.dart';

/// Cloud im Speicher, mit Konflikterkennung wie bei iCloud.
class FakeCloud extends SyncBackend {
  String? snapshot;
  int version = 0;
  final photos = <String, List<int>>{};
  int saves = 0;

  @override
  String get label => 'Test-Cloud';
  @override
  Future<SyncAvailability> availability() async => SyncAvailability.available;
  @override
  Future<String?> fetchSnapshot() async => snapshot;
  @override
  Future<bool> saveSnapshot(String payload) async {
    saves++;
    snapshot = payload;
    version++;
    return true;
  }

  @override
  Future<Set<String>> existingPhotos(Set<String> names) async => names.where(photos.containsKey).toSet();
  @override
  Future<void> uploadPhoto(String name, String path) async => photos[name] = await File(path).readAsBytes();
  @override
  Future<bool> downloadPhoto(String name, String path) async {
    final b = photos[name];
    if (b == null) return false;
    await File(path).writeAsBytes(b);
    return true;
  }

  @override
  Future<void> deleteAll() async {
    snapshot = null;
    photos.clear();
  }
}

/// Eine Konflikt-Cloud: Der erste Speicherversuch scheitert, weil „ein anderes Gerät“ schneller war.
class RacyCloud extends FakeCloud {
  RacyCloud(this.other);
  final String other;
  bool raced = false;
  @override
  Future<bool> saveSnapshot(String payload) async {
    if (!raced) {
      raced = true;
      snapshot = other;
      return false;
    }
    return super.saveSnapshot(payload);
  }
}

class DirPhotos extends PhotoFiles {
  DirPhotos(this.dir);
  final Directory dir;
  @override
  Future<String?> existing(String name) async {
    final f = File('${dir.path}/$name');
    return f.existsSync() ? f.path : null;
  }

  @override
  Future<String> target(String name) async => '${dir.path}/$name';
}

class Phone {
  Phone(this.data, this.photos);
  AppData data;
  final DirPhotos photos;
  final store = MemoryStore();
  late final local = LocalSyncState(
    store: store,
    read: () => data,
    write: (before, after) async {
      if (!identical(before, data)) return false;
      data = after;
      return true;
    },
  );
}

CatchEntry fish(String id, {List<String> photos = const []}) =>
    CatchEntry(id: id, speciesId: 'zander', time: DateTime(2026, 9, 1, 20), photos: photos);

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('fangfuchs_sync'));
  tearDown(() => tmp.deleteSync(recursive: true));

  Phone phone(String name, AppData data) {
    final d = Directory('${tmp.path}/$name')..createSync();
    return Phone(data, DirPhotos(d));
  }

  var clock = DateTime(2026, 12, 16, 10);
  DateTime tick() => clock = clock.add(const Duration(minutes: 1));

  test('Cloud: zwei Geräte gleichen Fänge und Fotos ab', () async {
    final a = phone('a', AppData(catches: [fish('1', photos: ['photos/f1.jpg'])]));
    File('${a.photos.dir.path}/f1.jpg').writeAsBytesSync([1, 2, 3]);
    final b = phone('b', AppData(catches: [fish('2')]));
    final cloud = FakeCloud();
    SyncService svc(Phone p) => SyncService(backend: cloud, local: p.local, clock: tick, photos: p.photos);

    final ra = await svc(a).run();
    expect(ra.uploaded, 1);
    final rb = await svc(b).run();
    expect(rb.downloaded, 1);
    expect(File('${b.photos.dir.path}/f1.jpg').readAsBytesSync(), [1, 2, 3]);
    await svc(a).run();
    expect(a.data.catches.map((c) => c.id).toSet(), {'1', '2'});
    expect(b.data.catches.map((c) => c.id).toSet(), {'1', '2'});

    // Ohne Änderung wird nichts erneut hochgeladen.
    final saves = cloud.saves;
    await svc(a).run();
    expect(cloud.saves, saves);
  });

  test('Cloud: Konflikt wird durch neues Laden gelöst', () async {
    final other = phone('o', AppData(catches: [fish('x')]));
    final seed = FakeCloud();
    await SyncService(backend: seed, local: other.local, clock: tick, photos: other.photos).run();
    final a = phone('a', AppData(catches: [fish('1')]));
    final cloud = RacyCloud(seed.snapshot!);
    await SyncService(backend: cloud, local: a.local, clock: tick, photos: a.photos).run();
    expect(a.data.catches.map((c) => c.id).toSet(), {'1', 'x'});
    expect(cloud.snapshot, contains('catch:1'));
    expect(cloud.snapshot, contains('catch:x'));
  });

  test('WLAN: Übertragung zwischen zwei Geräten mit Fotos', () async {
    final a = phone('a', AppData(catches: [fish('1', photos: ['photos/a.jpg'])]));
    File('${a.photos.dir.path}/a.jpg').writeAsBytesSync([9, 9]);
    final b = phone('b', AppData(catches: [fish('2', photos: ['photos/b.jpg'])]));
    File('${b.photos.dir.path}/b.jpg').writeAsBytesSync([7]);

    final host = LanHost(a.local, photos: a.photos, clock: tick);
    final invite = await host.start(hostOverride: '127.0.0.1');
    try {
      final r = await LanClient(b.local, photos: b.photos, clock: tick).run(invite);
      expect(r.photosIn, 1);
      expect(r.photosOut, 1);
      final hostResult = await host.done.timeout(const Duration(seconds: 5));
      expect(hostResult.photosIn, 1);
    } finally {
      await host.stop();
    }
    expect(a.data.catches.map((c) => c.id).toSet(), {'1', '2'});
    expect(b.data.catches.map((c) => c.id).toSet(), {'1', '2'});
    expect(File('${a.photos.dir.path}/b.jpg').readAsBytesSync(), [7]);
    expect(File('${b.photos.dir.path}/a.jpg').readAsBytesSync(), [9, 9]);
  });

  test('WLAN: falscher Schlüssel wird abgewiesen', () async {
    final a = phone('a', AppData(catches: [fish('1')]));
    final b = phone('b', const AppData());
    final host = LanHost(a.local, photos: a.photos, clock: tick);
    final invite = await host.start(hostOverride: '127.0.0.1');
    try {
      final wrong = LanInvite(invite.host, invite.port, 'x' * 24);
      await expectLater(LanClient(b.local, photos: b.photos, clock: tick).run(wrong), throwsA(isA<LanException>()));
      expect(b.data.catches, isEmpty);
    } finally {
      await host.stop();
    }
  });

  test('WLAN-Code: nur Fangfuchs-Codes mit privater Adresse', () {
    const ok = LanInvite('192.168.178.20', 41234, 'abcdefghijklmnopqrstuv');
    expect(LanInvite.tryParse(ok.encode())?.port, 41234);
    expect(LanInvite.tryParse('fangfuchs://sync?h=8.8.8.8&p=80&k=abcdefghijklmnopqrstuv'), isNull);
    expect(LanInvite.tryParse('https://example.com'), isNull);
    expect(isPrivateIPv4('172.20.1.1'), isTrue);
    expect(isPrivateIPv4('172.32.1.1'), isFalse);
  });
}
