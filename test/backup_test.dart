import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fangfuchs/models/app_data.dart';
import 'package:fangfuchs/models/catch_entry.dart';
import 'package:fangfuchs/models/license_document.dart';
import 'package:fangfuchs/models/photo_ref.dart';
import 'package:fangfuchs/services/storage.dart';
import 'package:fangfuchs/services/storage_file_io.dart';

void main() {
  group('Foto-Verweise', () {
    test('volle Pfade werden zum relativen Verweis', () {
      expect(
        normalizePhotoRef('/var/mobile/Containers/Data/Application/AAAA-1111/Documents/photos/1734.jpg'),
        'photos/1734.jpg',
      );
      expect(normalizePhotoRef('photos/1734.jpg'), 'photos/1734.jpg');
      expect(normalizePhotoRef(r'C:\Users\x\Documents\photos\1.png'), 'photos/1.png');
    });

    test('Web-Adressen und fremde Pfade bleiben unverändert', () {
      expect(normalizePhotoRef('blob:http://localhost/abc'), 'blob:http://localhost/abc');
      expect(normalizePhotoRef('https://example.org/photos/a.jpg'), 'https://example.org/photos/a.jpg');
      expect(normalizePhotoRef('/tmp/bild.jpg'), '/tmp/bild.jpg');
    });

    test('Verweis wird gegen den App-Ordner des aktuellen Geräts aufgelöst', () {
      // Neues Gerät: anderer App-Ordner, gleicher Verweis.
      expect(resolvePhotoRef('photos/1.jpg', '/neu/Documents'), '/neu/Documents/photos/1.jpg');
      expect(resolvePhotoRef('/alt/Documents/photos/1.jpg', '/neu/Documents'), '/neu/Documents/photos/1.jpg');
      expect(resolvePhotoRef('/tmp/bild.jpg', '/neu/Documents'), '/tmp/bild.jpg');
    });

    test('nur einfache Dateinamen sind erlaubt', () {
      expect(isSafePhotoName('1734.jpg'), isTrue);
      expect(isSafePhotoName('IMG_0001.heic'), isTrue);
      expect(isSafePhotoName('../kescher_data_v1.json'), isFalse);
      expect(isSafePhotoName('a/b.jpg'), isFalse);
      expect(isSafePhotoName('.versteckt'), isFalse);
      expect(isSafePhotoName('a..jpg'), isFalse);
      expect(isSafePhotoName(''), isFalse);
    });

    test('alte Daten mit vollen Pfaden werden beim Laden umgestellt', () {
      final c = CatchEntry.fromJson({
        'id': '1',
        'speciesId': 'hecht',
        'time': '2026-12-01T10:00:00.000',
        'photos': ['/var/mobile/Containers/Data/Application/AAAA/Documents/photos/7.jpg'],
      });
      expect(c.photos, ['photos/7.jpg']);
      expect(c.toJson()['photos'], ['photos/7.jpg']);
      final d = LicenseDocument.fromJson({
        ...const LicenseDocument(id: 'd', type: DocumentType.permit, title: 'Karte').toJson(),
        'photoPath': '/alt/Documents/photos/9.jpg',
      });
      expect(d.photoPath, 'photos/9.jpg');
    });
  });

  group('Sicherung mit Fotos', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('kescher_backup_test'));
    tearDown(() => tmp.deleteSync(recursive: true));

    test('Gerätewechsel: Daten und Fotos kommen auf dem neuen Gerät an', () async {
      final oldDocs = Directory('${tmp.path}/alt/Documents')..createSync(recursive: true);
      final newDocs = Directory('${tmp.path}/neu/Documents')..createSync(recursive: true);
      final source = File('${tmp.path}/kamera.JPG')..writeAsBytesSync(List.generate(5000, (i) => i % 251));

      final ref1 = await persistPhotoIn(source.path, documentsPath: oldDocs.path);
      final ref2 = await persistPhotoIn(source.path, documentsPath: oldDocs.path);
      expect(ref1, startsWith('photos/'));
      expect(ref1, endsWith('.jpg'));
      expect(ref1, isNot(ref2));

      final data = AppData(
        catches: [
          CatchEntry(id: '1', speciesId: 'hecht', time: DateTime(2026, 12, 1, 10), photos: [ref1, 'photos/geloescht.jpg']),
          CatchEntry(id: '2', speciesId: 'zander', time: DateTime(2026, 12, 2, 10), photos: [ref1]),
        ],
        documents: [LicenseDocument(id: 'd', type: DocumentType.fishingLicense, title: 'Schein', photoPath: ref2)],
      );
      final repo = AppRepository(MemoryStore());
      final zip = '${tmp.path}/Kescher_Backup.zip';
      final result = await writeBackupArchive(
        zipPath: zip,
        json: repo.exportJson(data),
        photoRefs: [
          for (final c in data.catches) ...c.photos,
          for (final d in data.documents) ?d.photoPath,
        ],
        documentsPath: oldDocs.path,
      );
      expect(result.photos, 2, reason: 'doppelte Verweise nur einmal sichern');
      expect(result.missing, 1);

      final restored = repo.importJson(await readBackupJson(zip));
      expect(restored.catches, hasLength(2));
      expect(restored.catches.first.photos.first, ref1);
      expect(await restoreBackupPhotos(zip, documentsPathOverride: newDocs.path), 2);
      for (final ref in [ref1, ref2]) {
        final f = File(resolvePhotoRef(ref, newDocs.path));
        expect(f.existsSync(), isTrue);
        expect(f.readAsBytesSync(), source.readAsBytesSync());
      }
    });

    test('Fotos mit unsicheren Namen in einer Sicherung werden übersprungen', () async {
      final docs = Directory('${tmp.path}/Documents')..createSync(recursive: true);
      final zip = '${tmp.path}/boese.zip';
      final encoder = ZipFileEncoder()..create(zip, level: ZipFileEncoder.store);
      encoder.addArchiveFile(ArchiveFile.bytes(backupJsonName, utf8.encode('{}')));
      encoder.addArchiveFile(ArchiveFile.bytes('photos/../kescher_data_v1.json', utf8.encode('x')));
      encoder.addArchiveFile(ArchiveFile.bytes('photos/unter/ordner.jpg', utf8.encode('x')));
      encoder.addArchiveFile(ArchiveFile.bytes('anderswo/1.jpg', utf8.encode('x')));
      encoder.addArchiveFile(ArchiveFile.bytes('photos/gut.jpg', utf8.encode('ok')));
      await encoder.close();

      expect(await restoreBackupPhotos(zip, documentsPathOverride: docs.path), 1);
      expect(File('${docs.path}/photos/gut.jpg').readAsStringSync(), 'ok');
      expect(File('${docs.path}/kescher_data_v1.json').existsSync(), isFalse);
      expect(Directory('${docs.path}/photos').listSync(), hasLength(1));
    });

    test('ZIP ohne Daten ist keine gültige Sicherung', () async {
      final zip = '${tmp.path}/leer.zip';
      final encoder = ZipFileEncoder()..create(zip);
      encoder.addArchiveFile(ArchiveFile.bytes('photos/1.jpg', [1, 2, 3]));
      await encoder.close();
      expect(readBackupJson(zip), throwsFormatException);
    });
  });
}
