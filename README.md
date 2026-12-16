# Fangfuchs – das Fangbuch, das die Regeln kennt

Flutter-App für Angler in Deutschland (iOS zuerst, Android mit derselben Codebasis).
Die App heißt „Fangfuchs“ (bis 16.12.2026 Arbeitstitel „Kescher“, der im App Store vergeben ist). Der Name steht zentral in `lib/core/app_info.dart`.

## Was die App kann

| Bereich | Kostenlos | Pro |
|---|---|---|
| Fangbuch (Fotos, Köder, Methode) | bis 20 Fänge | unbegrenzt |
| Gewässer & Spots speichern | bis 10 | unbegrenzt |
| Automatisch: Wetter, Luftdruck + 3-h-Trend, Wind, Mondphase beim Fang | ✓ | ✓ |
| **Regel-Ampel beim Eintragen**: Schonzeit, Mindest-/Höchstmaß, Tageslimit, ganzjährig geschützt | Heimat-Bundesland | alle 16 Länder + GPS-Erkennung |
| Schnellprüfung „Darf ich den mitnehmen?“, Schonzeit-Kalender, Quellenangaben | Heimat-Bundesland | alle 16 Länder |
| Beißprognose (Solunar, Dämmerung, Mond, Luftdruck – jeder Faktor erklärt) | heute | 7 Tage + Luftdruckkurve |
| Schonzeit-Erinnerungen für Lieblingsarten | ✓ | ✓ |
| Rekorde, Monatsstatistik, Erfolge, Fischlexikon (80 Arten) | ✓ | ✓ |
| Angeltage: Zeit am Wasser, Fische pro Stunde, Schneidertage | ✓ | ✓ |
| Schnellerfassung: „Wie letzter Fang“, Fang kopieren, mehrere Fische je Eintrag | ✓ | ✓ |
| Datensicherung als ZIP, mit Fotos (für Gerätewechsel) | ✓ | ✓ |
| Sync über eigene iCloud / eigenes Google Drive, Übertragung per WLAN (QR-Code) | ✓ | ✓ |
| Eigene Gewässerregeln (Vereinsmaß, Entnahmelimit) | – | ✓ |
| Fangmuster: Uhrzeit, Mond, Luftdruck, Köder, Gewässer | – | ✓ |
| Erfolgsprofil je Gewässer: Fangrate nach Tageszeit, Luftdruck, Mond, Jahreszeit | – | ✓ |
| Dokumente (Fischereischein, Angelkarten) mit Ablauf-Erinnerung | – | ✓ |
| Fangmeldung als PDF, Export CSV (Excel) | – | ✓ |
| Private Fangkarte | – | ✓ |

Keine Werbung, kein Konto, kein Tracking. Alle Fänge und Spots bleiben auf dem Gerät. Auf Wunsch gleicht die App
sie über die eigene iCloud (iOS) bzw. das eigene Google Drive (Android) oder direkt per WLAN ab, siehe
[docs/SYNC.md](docs/SYNC.md). Einen eigenen Server mit Nutzerdaten gibt es nicht.

## Regeln aktualisieren

Eine JSON-Datei pro Bundesland in `assets/regulations/`. Anleitung, Feldbeschreibung und
Prüfstand: [assets/regulations/README.md](assets/regulations/README.md).
Nach jeder Änderung `flutter test test/regulations_data_test.dart` ausführen.

## Entwickeln

```bash
flutter pub get
flutter analyze
flutter test                 # 195 Tests: Regeldaten, Regelprüfung, Astronomie, Wetter, Export, UI
flutter run                  # iOS-Simulator oder Gerät
flutter build web            # Vorschau im Browser (Pro wird dort simuliert)
```

Struktur:

```
lib/
  core/        App-Name, Preise, Theme, Formatierung
  data/        Artenkatalog (Name, Latein, Gewichtsformel, Köder)
  models/      Fang, Gewässer, Dokument, Regeln, Wetter
  services/    Regelprüfung, Sonne/Mond, Beißprognose, Wetter (Bright Sky/DWD),
               Speicher, Export, Erinnerungen, In-App-Kauf
  state/       Riverpod-Provider
  screens/     Oberflächen
  widgets/     Fisch-Illustrationen, Ampel, Diagramm-Bausteine
assets/regulations/  Regeldaten je Bundesland
docs/        Geschäftsmodell und Release-Checkliste
```

## Vor dem Release

Siehe [docs/RELEASE.md](docs/RELEASE.md) – u. a. Regeldaten der ungeprüften Länder abgleichen,
Support-Adresse und Datenschutzerklärung eintragen, In-App-Produkte anlegen.
Das Geschäftsmodell steht in [docs/MONETARISIERUNG.md](docs/MONETARISIERUNG.md).

Datenquellen: Wetter © Deutscher Wetterdienst via [Bright Sky](https://brightsky.dev),
Karte © OpenStreetMap-Mitwirkende.
