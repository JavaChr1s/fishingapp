# Mit Codemagic bauen und zu App Store Connect hochladen

Im Repo ist alles vorbereitet: `codemagic.yaml` baut die iOS-App, signiert sie und lädt sie zu
TestFlight hoch. Was fehlt, sind Konten und Schlüssel. Die kann nur der Inhaber des Apple-Kontos
anlegen. Reihenfolge einhalten, jeder Schritt braucht den vorigen.

Bundle-ID der App: **`de.fangfuchs`**

Stand 16.12.2026: Der Ablauf ist nach der Codemagic-Dokumentation geschrieben, aber noch nie gelaufen.
Beim ersten Build ist mit Nacharbeit zu rechnen. Das Build-Protokoll zeigt dann, woran es liegt.

## 1. Apple (einmalig)

1. **Apple Developer Program:** Das Konto besteht bereits (darüber laufen schon andere Apps), hier ist
   nichts zu tun.
2. **Bundle-ID registrieren:** <https://developer.apple.com/account/resources/identifiers/list>,
   Plus, „App IDs“, „App“. Description `Fangfuchs`, Bundle ID „Explicit“ `de.fangfuchs`.
   Bei den Capabilities nichts ankreuzen (In-App-Käufe sind immer aktiv).
   Meldet Apple, dass die ID vergeben ist: Bescheid geben, dann wird sie im Repo geändert.
3. **App anlegen:** <https://appstoreconnect.apple.com/apps>, Plus, „Neue App“. Plattform iOS,
   Name `Fangfuchs` (muss im App Store frei sein; lehnt Apple ihn ab, Bescheid geben), Sprache Deutsch,
   Bundle-ID `de.fangfuchs` auswählen, SKU frei wählbar (z. B. `fangfuchs-ios`).
4. **API-Key für Codemagic** (entfällt, solange der vorhandene Key `Somnivo ASC` genutzt wird):
   App Store Connect, „Benutzer und Zugriff“, Reiter „Integrationen“,
   „App Store Connect API“, Plus. Name `Codemagic`, Zugriff **App Manager**.
   Die `.p8`-Datei herunterladen (geht nur einmal) und **Issuer ID** und **Key ID** notieren.
   Die Datei nicht ins Repo legen und nicht in einen Chat kopieren.

## 2. Codemagic (einmalig)

1. Auf <https://codemagic.io/signup> mit GitHub anmelden und der Codemagic-GitHub-App Zugriff auf
   `JavaChr1s/fishingapp` geben. Im bestehenden Konto sind 250 Build-Minuten im Monat gratis
   (Stand 16.12.2026: 312 von 250 verbraucht, weitere Builds in diesem Monat kosten also Geld,
   laut Preisliste 0,095 USD je Minute auf dem Mac mini M2). Ein Build dauert grob 10 bis 15 Minuten.
2. „Add application“, Repository `fishingapp` wählen, als Projekttyp „Flutter App“ wählen. Codemagic erkennt die `codemagic.yaml` im Repo von selbst.
3. **API-Key:** Im Konto liegt bereits der App-Store-Connect-Key **`Somnivo ASC`** (Team integrations,
   Developer Portal). `codemagic.yaml` verweist auf genau diesen Namen. Ein neuer Key (Schritt 1.4)
   ist nur nötig, wenn dieser entfernt wird oder die App in einem anderen Apple-Team liegt.
4. **Signatur:** Einstellungen, „codemagic.yaml settings“, „Code signing identities“.
   - Zertifikat: Das Production-Zertifikat `somnivo_dist` liegt schon in Codemagic (gültig bis
     10.12.2027). Ein neues Zertifikat ist nicht nötig.
   - „iOS provisioning profiles“, „Fetch profiles“: das Profil vom Typ **App Store** für `de.fangfuchs`
     auswählen und laden, Referenzname z. B. `fangfuchs-appstore`.
     Erscheint keines: unter <https://developer.apple.com/account/resources/profiles/list> ein Profil
     „App Store Connect“ für `de.fangfuchs` mit dem Zertifikat `somnivo_dist` anlegen, dann erneut
     „Fetch profiles“.
5. **Variablen:** In der App in Codemagic, Reiter „Environment variables“. Gruppe **`fangfuchs`** anlegen:
   - `PONDS_API_TOKEN` = das App-Token des Teich-Workers, „Secret“ angehakt.
   - Später optional `GOOGLE_MAPS_IOS_KEY` = Maps-SDK-Key für iOS (beschränkt auf `de.fangfuchs`), „Secret“.
     Ohne diesen Key baut die App ohne Google-Karte, die Liste der Forellenhöfe funktioniert trotzdem.

## 3. Bauen

- In Codemagic „Start new build“, Branch `main`, Workflow **iOS · TestFlight**.
- Builds starten nur von Hand. Automatische Auslöser (Push, Pull Request, Tag) sind in `codemagic.yaml`
  bewusst nicht eingetragen, weil jeder Build Minuten kostet.
- Der Versionsname kommt aus `version:` in `pubspec.yaml`, die Buildnummer zählt Codemagic hoch.
- Nach 10 bis 30 Minuten Verarbeitung bei Apple erscheint der Build in App Store Connect unter
  „TestFlight“. Interne Tester (bis 100, über „Benutzer und Zugriff“ eingeladen) können sofort testen.
- Für externe Tester muss der Build zur Beta-Prüfung eingereicht werden. Das ist abgeschaltet
  (`submit_to_testflight: false`), weil es ohne ausgefüllte Testinformationen in App Store Connect
  fehlschlägt. Erst die Testinformationen eintragen, dann in `codemagic.yaml` auf `true` stellen.

## 4. Vor der Einreichung zum App-Review

Der Upload zu TestFlight klappt schon jetzt. Für die Veröffentlichung im App Store fehlen noch:

- In-App-Käufe in App Store Connect anlegen: `fangfuchs_pro_monthly`, `fangfuchs_pro_yearly`
  (7 Tage Probezeit), `fangfuchs_pro_lifetime`. Dafür müssen unter „Geschäftliches“ der Vertrag für
  kostenpflichtige Apps, Bank- und Steuerdaten hinterlegt sein.
- Datenschutz-URL für App Store Connect: `https://jung-christopher.empty-grass-ee03.workers.dev/fangfuchs/datenschutz/`,
  Support-URL: `https://jung-christopher.empty-grass-ee03.workers.dev/fangfuchs/support/` (beides steht auch in `AppInfo`).
- Angaben zum Datenschutz („App Privacy“), Altersfreigabe, Beschreibung, Screenshots
  (iPhone 6,9 Zoll, und iPad 13 Zoll, solange die App auch für iPad gebaut wird).
- Restliche Punkte aus `docs/RELEASE.md` (Regeldaten prüfen, Markenrecherche zum Namen).

## Wenn der Build fehlschlägt

- „No matching profiles found“: Bundle-ID im Profil und in `codemagic.yaml` vergleichen, Profil muss
  vom Typ App Store sein und das hinterlegte Zertifikat enthalten.
- „Group fangfuchs not found“: Schritt 2.5 fehlt.
- „Authentication credentials are missing or invalid“: API-Key-Name in `codemagic.yaml` passt nicht zum Key in Codemagic (`Somnivo ASC`) oder der
  Key hat nicht die Rolle App Manager.
