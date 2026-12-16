/// Fotos liegen im App-Ordner unter `photos/`. Gespeichert wird nur der
/// relative Verweis (`photos/1734.jpg`), nie der volle Pfad: Der App-Ordner
/// heißt auf jedem Gerät und nach jeder Neuinstallation anders, ein voller
/// Pfad würde nach Gerätewechsel oder Wiederherstellung ins Leere zeigen.
const photoFolder = 'photos';

/// Web-Vorschau (Blob-URL) und andere Adressen bleiben, wie sie sind.
bool isRemotePhoto(String ref) =>
    ref.startsWith('blob:') || ref.startsWith('http:') || ref.startsWith('https:') || ref.startsWith('data:');

/// Liegt das Foto im App-Ordner (relativer Verweis)?
bool isStoredPhoto(String ref) => ref.startsWith('$photoFolder/');

/// Macht aus alten vollen Pfaden (`…/Documents/photos/1.jpg`) den relativen Verweis.
String normalizePhotoRef(String ref) {
  if (isRemotePhoto(ref)) return ref;
  final unix = ref.replaceAll('\\', '/');
  final name = unix.substring(unix.lastIndexOf('/') + 1);
  if (name.isEmpty) return ref;
  if (isStoredPhoto(unix) || unix.contains('/$photoFolder/')) return '$photoFolder/$name';
  return ref;
}

/// Voller Dateipfad zu einem Verweis. [documentsPath] ist der App-Ordner des aktuellen Geräts.
String resolvePhotoRef(String ref, String documentsPath) {
  final n = normalizePhotoRef(ref);
  return isStoredPhoto(n) ? '$documentsPath/$n' : n;
}

/// Nur einfache Dateinamen aus einer Sicherung annehmen (kein `..`, keine Unterordner).
bool isSafePhotoName(String name) => RegExp(r'^[A-Za-z0-9_-][A-Za-z0-9._-]{0,120}$').hasMatch(name) && !name.contains('..');
