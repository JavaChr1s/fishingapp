# Sync & andere Geräte

Grundsatz: Alle Daten liegen auf dem Gerät. Der Abgleich ist freiwillig (Schalter unter
**Mehr → Einstellungen → Sync & andere Geräte**) und nutzt nur Speicher des Nutzers selbst.
Fangfuchs betreibt keinen Server mit Nutzerdaten.

| Weg | Plattform | Speicher | Code |
|---|---|---|---|
| iCloud | iOS | private CloudKit-Datenbank des Nutzers, Container `iCloud.de.fangfuchs` | `lib/services/sync/icloud_backend.dart`, `ios/Runner/AppDelegate.swift` (`ICloudSyncStore`) |
| Google Drive | Android | versteckter App-Ordner (`appDataFolder`) im Drive des Nutzers | `lib/services/sync/drive_backend.dart` |
| WLAN (QR-Code) | alle außer Web | direkt von Gerät zu Gerät, auch iPhone ↔ Android | `lib/services/sync/lan_transfer.dart` |

## Abgleich-Logik (`lib/services/sync/sync_engine.dart`)

- Jeder Eintrag hat einen Schlüssel (`catch:<id>`, `spot:<id>`, `document:<id>`, `session:<id>`,
  `settings:shared`) und einen Änderungszeitpunkt. Je Eintrag gewinnt die neueste Änderung.
- Gelöschte Einträge werden als Grabstein übertragen (1 Jahr aufbewahrt). Wird ein Eintrag auf einem
  Gerät nach der Löschung auf einem anderen noch bearbeitet, gewinnt die Bearbeitung.
- Die Modelle haben kein `updatedAt`. Das **Ledger** (`fangfuchs_sync_ledger`) merkt sich je Eintrag
  einen Fingerabdruck des zuletzt abgeglichenen Stands. Weicht der Eintrag davon ab, gilt er als geändert.
- Geteilte Einstellungen: Name, Heimat-Bundesland, Lieblingsarten. Gerätebezogen bleiben Standort,
  Onboarding, Erinnerungen und der Sync-Schalter selbst.
- Wiederherstellen einer Sicherung setzt das Ledger zurück, damit nichts ungewollt auf allen Geräten
  gelöscht wird. „Alles löschen“ schaltet bei aktivem Sync den Abgleich aus und fragt, ob auch die
  Kopie in iCloud bzw. Google Drive gelöscht werden soll.
- Ablauf in der Cloud: Stand laden → zusammenführen → lokal übernehmen → hochladen. Hat ein anderes
  Gerät dazwischen gespeichert (iCloud: `serverRecordChanged`, Drive: Versionsnummer), wird neu geladen.
- Fotos: einzeln als `photo_<dateiname>`; fehlende werden hoch- bzw. heruntergeladen.
- Abgleich beim Start, beim Zurückkehren in die App und 8 s nach jeder Änderung.

## Einrichtung iCloud (erledigt 16.12.2026)

- App-ID `de.fangfuchs` mit iCloud/CloudKit, Container `iCloud.de.fangfuchs`, Profil neu erzeugt.
- `ios/Runner/Runner.entitlements` (Umgebung `Production`, TestFlight und App Store nutzen Production).
- CloudKit-Schema (private Datenbank, Zone „Fangfuchs“ legt die App selbst an):
  - `SyncSnapshot`: `payload` (Asset, JSON des ganzen Stands), `schemaVersion` (Int64). Ein Record `snapshot`.
  - `SyncPhoto`: `name` (String), `file` (Asset). Record `photo_<dateiname>`.
  - Keine Indizes nötig (Zugriff nur über Record-IDs). Vor dem ersten TestFlight-Build in der
    CloudKit Console nach **Production** übernehmen; das lässt sich nicht rückgängig machen.
- Keine Push-Benachrichtigungen nötig.

## Einrichtung Google Drive (offen)

Im Google-Cloud-Projekt (dasselbe wie für Places):

1. **Google Drive API** aktivieren.
2. **OAuth-Zustimmungsbildschirm**: App-Name Fangfuchs, Support-Adresse, Datenschutz-URL, Scope
   `https://www.googleapis.com/auth/drive.appdata` (laut Google „nicht sensibel“, nur Basis-Prüfung).
3. **OAuth-Client „Android“**: Paketname `de.fangfuchs`, SHA-1 des Signaturschlüssels. Für Play-Store-Builds
   zusätzlich den SHA-1 aus „App-Signatur“ der Play Console.
4. **OAuth-Client „Webanwendung“**: Dessen Client-ID beim Build übergeben:
   `flutter build appbundle --dart-define=GOOGLE_SERVER_CLIENT_ID=<web-client-id>`. Im GitHub-Workflow
   `android-release.yml` als Repo-Variable `GOOGLE_SERVER_CLIENT_ID` (siehe `docs/ANDROID.md`).
   Ohne diese ID zeigt die App den Drive-Abgleich als „nicht verfügbar“.

## WLAN-Übertragung

Gerät A zeigt einen QR-Code (`fangfuchs://sync?h=<ip>&p=<port>&k=<schlüssel>`), Gerät B scannt ihn.
A nimmt nur Anfragen mit dem Einmal-Schlüssel an und beendet den Server nach der Übertragung oder beim
Schließen des Dialogs. B verbindet sich nur mit privaten IPv4-Adressen (10.x, 172.16–31.x, 192.168.x).
iOS fragt beim ersten Mal nach dem Zugriff auf das lokale Netzwerk (`NSLocalNetworkUsageDescription`).
