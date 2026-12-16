import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:path_provider/path_provider.dart';

import '../models/photo_ref.dart';
import 'storage.dart';

String? _documentsPath;

/// App-Dokumentenordner des aktuellen Geräts (iOS: im iCloud-/Geräte-Backup enthalten).
Future<String> documentsPath() async => _documentsPath ??= (await getApplicationDocumentsDirectory()).path;

/// Beim Start aufrufen, damit Fotos ohne Wartezeit angezeigt werden können.
Future<void> initFileStorage() async {
  try {
    await documentsPath();
  } catch (_) {
    // Ohne Dateisystem (z. B. im Test) wird der Pfad bei Bedarf ermittelt.
  }
}

/// Voller Pfad zu einem Foto-Verweis, falls der App-Ordner schon bekannt ist.
String? photoFilePathSync(String ref) {
  if (!isStoredPhoto(normalizePhotoRef(ref))) return ref;
  final docs = _documentsPath;
  return docs == null ? null : resolvePhotoRef(ref, docs);
}

Future<String> photoFilePath(String ref) async => resolvePhotoRef(ref, await documentsPath());

/// Speichert jeden Schlüssel als Datei im App-Dokumentenordner.
class FileStore implements KeyValueStore {
  Future<File> _file(String key) async => File('${await documentsPath()}/$key.json');

  @override
  Future<String?> read(String key) async {
    final f = await _file(key);
    if (!await f.exists()) return null;
    return f.readAsString();
  }

  @override
  Future<void> write(String key, String value) async {
    final f = await _file(key);
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(value, flush: true);
    await tmp.rename(f.path);
  }
}

/// Kopiert ein Foto dauerhaft in den App-Ordner und gibt den relativen
/// Verweis (`photos/<name>`) zurück, siehe [normalizePhotoRef].
Future<String> persistPhoto(String sourcePath) async =>
    persistPhotoIn(sourcePath, documentsPath: await documentsPath());

Future<String> persistPhotoIn(String sourcePath, {required String documentsPath}) async {
  final photos = Directory('$documentsPath/$photoFolder');
  if (!await photos.exists()) await photos.create(recursive: true);
  final dot = sourcePath.lastIndexOf('.');
  final ext = dot > sourcePath.lastIndexOf('/') ? sourcePath.substring(dot).toLowerCase() : '.jpg';
  final name = '${DateTime.now().microsecondsSinceEpoch}${isSafePhotoName('x$ext') ? ext : '.jpg'}';
  await File(sourcePath).copy('${photos.path}/$name');
  return '$photoFolder/$name';
}

Future<String> writeExportFile(String name, List<int> bytes) async {
  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/$name');
  await f.writeAsBytes(bytes, flush: true);
  return f.path;
}

// ------------------------------------------------------------- Sicherung

/// Name der Datendatei in der ZIP-Sicherung. Die Fotos liegen daneben unter `photos/`.
const backupJsonName = 'backup.json';

typedef BackupResult = ({String path, int photos, int missing});

/// Schreibt die Sicherung als ZIP in den temporären Ordner: Daten plus alle Fotos.
Future<BackupResult> createBackupFile(String name, String json, Iterable<String> photoRefs) async {
  final tmp = await getTemporaryDirectory();
  return writeBackupArchive(
    zipPath: '${tmp.path}/$name',
    json: json,
    photoRefs: photoRefs,
    documentsPath: await documentsPath(),
  );
}

/// Die Fotos werden direkt von der Platte in die ZIP-Datei geschrieben und
/// nicht noch einmal komprimiert (JPEG ist schon komprimiert). So bleibt der
/// Speicherbedarf auch bei vielen Fotos klein.
Future<BackupResult> writeBackupArchive({
  required String zipPath,
  required String json,
  required Iterable<String> photoRefs,
  required String documentsPath,
}) async {
  final encoder = ZipFileEncoder()..create(zipPath, level: ZipFileEncoder.store);
  var added = 0, missing = 0;
  try {
    encoder.addArchiveFile(ArchiveFile.bytes(backupJsonName, utf8.encode(json)));
    final seen = <String>{};
    for (final ref in photoRefs) {
      final n = normalizePhotoRef(ref);
      if (!isStoredPhoto(n) || !seen.add(n)) continue;
      final f = File('$documentsPath/$n');
      if (await f.exists()) {
        await encoder.addFile(f, n, ZipFileEncoder.store);
        added++;
      } else {
        missing++;
      }
    }
  } finally {
    await encoder.close();
  }
  return (path: zipPath, photos: added, missing: missing);
}

/// Liest nur die Daten aus einer ZIP-Sicherung. Fotos werden erst nach der
/// Bestätigung mit [restoreBackupPhotos] zurückgespielt.
Future<String> readBackupJson(String zipPath) async {
  final input = InputFileStream(zipPath);
  try {
    final file = ZipDecoder().decodeStream(input).find(backupJsonName);
    final bytes = file?.readBytes();
    if (bytes == null) throw const FormatException('backup.json fehlt in der Sicherung');
    return utf8.decode(bytes);
  } finally {
    await input.close();
  }
}

/// Kopiert die Fotos einer ZIP-Sicherung in den App-Ordner. Gibt die Anzahl zurück.
Future<int> restoreBackupPhotos(String zipPath, {String? documentsPathOverride}) async {
  final docs = documentsPathOverride ?? await documentsPath();
  final dir = Directory('$docs/$photoFolder');
  if (!await dir.exists()) await dir.create(recursive: true);
  final input = InputFileStream(zipPath);
  var count = 0;
  try {
    for (final file in ZipDecoder().decodeStream(input).files) {
      if (!file.isFile || !file.name.startsWith('$photoFolder/')) continue;
      final name = file.name.substring(photoFolder.length + 1);
      if (!isSafePhotoName(name)) continue;
      final out = OutputFileStream('${dir.path}/$name');
      try {
        file.writeContent(out);
      } finally {
        await out.close();
      }
      count++;
    }
  } finally {
    await input.close();
  }
  return count;
}

/// Pfad eines gespeicherten Fotos (`photos/<name>`), falls die Datei existiert.
Future<String?> existingPhotoPath(String name) async {
  if (!isSafePhotoName(name)) return null;
  final f = File('${await documentsPath()}/$photoFolder/$name');
  return await f.exists() ? f.path : null;
}

/// Zielpfad für ein Foto, das von einem anderen Gerät kommt. Legt den Ordner an.
Future<String> photoTargetPath(String name) async {
  if (!isSafePhotoName(name)) throw ArgumentError('Ungültiger Fotoname: $name');
  final dir = Directory('${await documentsPath()}/$photoFolder');
  if (!await dir.exists()) await dir.create(recursive: true);
  return '${dir.path}/$name';
}
