# Release-Checkliste

## Muss vor dem ersten Release erledigt sein

- [ ] **Regeldaten prüfen** für alle Länder mit `"verification": "secondary"` (BE, BW, HB, HH, MV, RP, SH, SL, ST, TH)
      sowie die Küstenregeln in NI und die mit `"uncertain": true` markierten Regeln.
      Nach dem Abgleich `verification` auf `official` setzen. Anleitung: `assets/regulations/README.md`.
- [x] `AppInfo.supportEmail` und `AppInfo.privacyUrl` in `lib/core/app_info.dart` eingetragen.
- [x] Datenschutzerklärung und Support-Seite liegen im Repo `JavaChr1s/jung-christopher.de` unter
      `/fangfuchs/datenschutz/` und `/fangfuchs/support/`. Bei neuen Diensten dort ergänzen.
      Erreichbar vorerst unter `https://jung-christopher.empty-grass-ee03.workers.dev`, weil die Domain
      jung-christopher.de noch nicht auf den Worker zeigt. Nach einem Umzug der Domain `AppInfo.privacyUrl`
      und die Adressen in App Store Connect anpassen.
- [ ] App-Namen final prüfen (Markenrecherche DPMA/EUIPO für „Fangfuchs“) und ggf. in `AppInfo.name`,
      `ios/Runner/Info.plist` (CFBundleDisplayName) und `AndroidManifest.xml` ändern.
- [ ] Bundle-ID/Application-ID bei Apple und Google registrieren (im Projekt: `de.fangfuchs`).
- [ ] Codemagic und App Store Connect einrichten: `docs/CODEMAGIC.md`.
- [x] App-Icon (16.12.2026): Quelle `tool/app_icon/icon.svg`, Dateien erzeugt `tool/app_icon/generate.py`.
- [ ] Startbildschirm (Splash) gestalten, derzeit weiß.
- [ ] In-App-Produkte in App Store Connect und Google Play anlegen:
      `fangfuchs_pro_monthly`, `fangfuchs_pro_yearly` (7 Tage Probezeit), `fangfuchs_pro_lifetime`.
- [ ] Optional: RevenueCat anbinden (siehe `docs/MONETARISIERUNG.md`).
- [ ] Kartenkacheln: Für größere Nutzerzahlen einen eigenen Tile-Anbieter nutzen
      (z. B. MapTiler, Stadia) – die OSM-Server sind nicht für App-Traffic gedacht.
- [ ] Android: Release-Signatur einrichten (`android/app/build.gradle.kts`).
- [ ] Small Business Program bei Apple und Google beantragen (15 % statt 30 %).

### Forellenhöfe (Google-Karte + Teich-API)

- [x] Worker ist eingerichtet (15.12.2026): `https://kescher-ponds.empty-grass-ee03.workers.dev`,
      KV-Namespace `kescher-ponds-cache`, Secret `APP_TOKEN` gesetzt. Prüfen: `/v1/health` liefert `{"ok":true}`.
      Erneut deployen nach Code-Änderungen: `cd server/ponds-worker && npx wrangler deploy`.
- [ ] In der Google Cloud Console *Places API (New)* aktivieren, einen Key nur dafür anlegen und im
      Cloudflare-Dashboard beim Worker als Secret `GOOGLE_PLACES_KEY` eintragen. Ohne Key liefert der
      Worker die Teiche aus OpenStreetMap ohne Sterne.
- [ ] In der Google Cloud Console *Maps SDK for iOS* und *Maps SDK for Android* aktivieren, je einen Key
      anlegen und auf Bundle-ID bzw. Paketname + SHA-1 beschränken.
- [ ] iOS: `ios/Flutter/Secrets.xcconfig.example` nach `Secrets.xcconfig` kopieren und den Key eintragen.
- [ ] Android: in `~/.gradle/gradle.properties` oder `android/local.properties` `googleMapsKey=…` setzen.
- [ ] Build mit allen Werten:
      ```bash
      flutter build ipa --dart-define=GOOGLE_MAPS=true \
        --dart-define=PONDS_API_URL=https://kescher-ponds.empty-grass-ee03.workers.dev \
        --dart-define=PONDS_API_TOKEN=<APP_TOKEN>
      ```
      Ohne `GOOGLE_MAPS=true` zeigt die App nur die Liste (keine Karte), ohne `PONDS_API_URL`
      einen Hinweis, dass die Teichsuche nicht eingerichtet ist.

## Bei jeder Regeländerung

1. JSON anpassen, `lastChecked` aktualisieren.
2. `flutter test` ausführen.
3. Versionsnummer in `pubspec.yaml` erhöhen und neu veröffentlichen.
