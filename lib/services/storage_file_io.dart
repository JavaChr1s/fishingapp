import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'storage.dart';

/// Speichert jeden Schlüssel als Datei im App-Dokumentenordner (iOS: in iCloud-Backup enthalten).
class FileStore implements KeyValueStore {
  Future<File> _file(String key) async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$key.json');
  }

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

/// Kopiert ein Foto dauerhaft in den App-Ordner und gibt den neuen Pfad zurück.
Future<String> persistPhoto(String sourcePath) async {
  final dir = await getApplicationDocumentsDirectory();
  final photos = Directory('${dir.path}/photos');
  if (!await photos.exists()) await photos.create(recursive: true);
  final ext = sourcePath.contains('.') ? sourcePath.substring(sourcePath.lastIndexOf('.')) : '.jpg';
  final target = '${photos.path}/${DateTime.now().microsecondsSinceEpoch}$ext';
  await File(sourcePath).copy(target);
  return target;
}

Future<String> writeExportFile(String name, List<int> bytes) async {
  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/$name');
  await f.writeAsBytes(bytes, flush: true);
  return f.path;
}
