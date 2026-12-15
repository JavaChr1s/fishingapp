import 'storage.dart';

/// Platzhalter für Plattformen ohne Dateisystem (Web-Vorschau).
class FileStore extends MemoryStore {}

/// Im Web bleiben Fotos nur für die Sitzung als Blob-URL erhalten.
Future<String> persistPhoto(String sourcePath) async => sourcePath;

Future<String> writeExportFile(String name, List<int> bytes) async =>
    throw UnsupportedError('Export als Datei ist in der Web-Vorschau nicht verfügbar.');
