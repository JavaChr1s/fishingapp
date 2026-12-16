import 'storage.dart';

/// Platzhalter für Plattformen ohne Dateisystem (Web-Vorschau).
class FileStore extends MemoryStore {}

Future<void> initFileStorage() async {}

String? photoFilePathSync(String ref) => ref;

Future<String> photoFilePath(String ref) async => ref;

/// Im Web bleiben Fotos nur für die Sitzung als Blob-URL erhalten.
Future<String> persistPhoto(String sourcePath) async => sourcePath;

Future<String> writeExportFile(String name, List<int> bytes) async =>
    throw UnsupportedError('Export als Datei ist in der Web-Vorschau nicht verfügbar.');

typedef BackupResult = ({String path, int photos, int missing});

Future<BackupResult> createBackupFile(String name, String json, Iterable<String> photoRefs) async =>
    throw UnsupportedError('Sicherung mit Fotos ist in der Web-Vorschau nicht verfügbar.');

Future<String> readBackupJson(String zipPath) async =>
    throw UnsupportedError('Sicherung mit Fotos ist in der Web-Vorschau nicht verfügbar.');

Future<int> restoreBackupPhotos(String zipPath, {String? documentsPathOverride}) async =>
    throw UnsupportedError('Sicherung mit Fotos ist in der Web-Vorschau nicht verfügbar.');

Future<String?> existingPhotoPath(String name) async => null;

Future<String> photoTargetPath(String name) async =>
    throw UnsupportedError('Fotos lassen sich in der Web-Vorschau nicht abgleichen.');
