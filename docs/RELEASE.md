# Release-Checkliste

## Muss vor dem ersten Release erledigt sein

- [ ] **Regeldaten prüfen** für alle Länder mit `"verification": "secondary"` (BE, BW, HB, HH, MV, RP, SH, SL, ST, TH)
      sowie die Küstenregeln in NI und die mit `"uncertain": true` markierten Regeln.
      Nach dem Abgleich `verification` auf `official` setzen. Anleitung: `assets/regulations/README.md`.
- [ ] `AppInfo.supportEmail` und `AppInfo.privacyUrl` in `lib/core/app_info.dart` eintragen.
- [ ] Datenschutzerklärung veröffentlichen (Standort → Bright Sky/DWD, Kartenkacheln → OpenStreetMap,
      In-App-Käufe → Apple/Google; keine eigenen Server, keine Analyse).
- [ ] App-Namen final prüfen (Markenrecherche DPMA/EUIPO für „Kescher“) und ggf. in `AppInfo.name`,
      `ios/Runner/Info.plist` (CFBundleDisplayName) und `AndroidManifest.xml` ändern.
- [ ] Bundle-ID/Application-ID festlegen (derzeit `de.kescher.kescher`).
- [ ] App-Icon und Splash erstellen (z. B. mit `flutter_launcher_icons`).
- [ ] In-App-Produkte in App Store Connect und Google Play anlegen:
      `kescher_pro_monthly`, `kescher_pro_yearly` (7 Tage Probezeit), `kescher_pro_lifetime`.
- [ ] Optional: RevenueCat anbinden (siehe `docs/MONETARISIERUNG.md`).
- [ ] Kartenkacheln: Für größere Nutzerzahlen einen eigenen Tile-Anbieter nutzen
      (z. B. MapTiler, Stadia) – die OSM-Server sind nicht für App-Traffic gedacht.
- [ ] Android: Release-Signatur einrichten (`android/app/build.gradle.kts`).
- [ ] Small Business Program bei Apple und Google beantragen (15 % statt 30 %).

## Bei jeder Regeländerung

1. JSON anpassen, `lastChecked` aktualisieren.
2. `flutter test` ausführen.
3. Versionsnummer in `pubspec.yaml` erhöhen und neu veröffentlichen.
