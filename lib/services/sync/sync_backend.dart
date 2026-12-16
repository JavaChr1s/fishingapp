/// Ablage für den Abgleich: die eigene iCloud (iOS) oder das eigene Google Drive
/// (Android) des Nutzers. Fangfuchs betreibt dafür keinen Server.
abstract class SyncBackend {
  /// Name für die Oberfläche, z. B. „iCloud“.
  String get label;

  /// Ob der Dienst auf diesem Gerät nutzbar ist.
  Future<SyncAvailability> availability();

  /// Muss der Nutzer sich erst anmelden (Google)? Wird nur auf Knopfdruck aufgerufen.
  Future<void> connect() async {}

  /// Abmelden bzw. Verbindung trennen (Google). iCloud: nichts zu tun.
  Future<void> disconnect() async {}

  /// Aktueller Stand in der Cloud als JSON-Text, `null`, wenn noch keiner existiert.
  Future<String?> fetchSnapshot();

  /// Speichert den Stand. Gibt `false` zurück, wenn ein anderes Gerät ihn
  /// seit [fetchSnapshot] geändert hat: dann neu laden, zusammenführen, erneut speichern.
  Future<bool> saveSnapshot(String payload);

  /// Welche der Fotos liegen schon in der Cloud?
  Future<Set<String>> existingPhotos(Set<String> names);

  Future<void> uploadPhoto(String name, String path);

  /// Lädt ein Foto nach [path]. `false`, wenn es in der Cloud fehlt.
  Future<bool> downloadPhoto(String name, String path);

  /// Löscht alle Fangfuchs-Daten in der Cloud (Sync ausschalten mit „Cloud-Kopie löschen“).
  Future<void> deleteAll();
}

enum SyncAvailability {
  available,

  /// Kein iCloud- bzw. Google-Konto angemeldet.
  noAccount,

  /// Google: Anmeldung in der App nötig.
  signInRequired,

  /// Durch Bildschirmzeit/Geräteverwaltung gesperrt.
  restricted,

  /// Vorübergehend nicht erreichbar (offline, iCloud-Speicher voll …).
  temporarilyUnavailable,

  /// Auf dieser Plattform nicht vorhanden (z. B. Web-Vorschau).
  unsupported;

  String get message => switch (this) {
        available => 'Bereit',
        noAccount => 'Auf diesem Gerät ist kein Konto angemeldet.',
        signInRequired => 'Bitte mit deinem Google-Konto anmelden.',
        restricted => 'Der Zugriff ist auf diesem Gerät gesperrt (z. B. Bildschirmzeit).',
        temporarilyUnavailable => 'Gerade nicht erreichbar. Fangfuchs versucht es später erneut.',
        unsupported => 'Auf diesem Gerät nicht verfügbar.',
      };
}

class SyncException implements Exception {
  const SyncException(this.message);
  final String message;
  @override
  String toString() => message;
}
