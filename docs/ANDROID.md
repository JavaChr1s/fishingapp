# Android / Google Play

Android baut auf Linux, ein Mac ist nicht nötig. Der Build läuft über GitHub Actions
(`.github/workflows/android-release.yml`) und **startet nur von Hand**: Actions → „Android · Google Play“
→ „Run workflow“. Es gibt bewusst keine Push-, Tag- oder PR-Trigger, weil jeder Lauf Minuten kostet
(etwa 8–12 Minuten Linux).

Unterschiede zu iOS: Die Fischerkennung (Apple Intelligence) ist ausgeblendet, statt iCloud gleicht die App
über das eigene Google Drive ab, und Abos laufen über Google Play Billing.

## 1. Upload-Schlüssel (einmalig)

Auf dem eigenen Rechner im Repo:

```bash
bash tool/android/create_upload_key.sh          # legt ~/projects/fangfuchs/android/upload-keystore.jks an
```

Das Skript zeigt SHA-1/SHA-256 und trägt auf Wunsch per `gh` die vier Secrets ein
(`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`).
Ordner sichern. Lokale Builds: `key.properties` aus dem Ordner nach `android/key.properties` kopieren
(steht in `.gitignore`). Ohne `key.properties` wird mit dem Debug-Schlüssel signiert, das lehnt Play ab.

Google Play signiert die App selbst neu (**Play App Signing**, bei neuen Apps Pflicht). Es gibt deshalb
zwei Fingerabdrücke: den des Upload-Schlüssels (Skript) und den des App-Signaturschlüssels
(Play Console → Test und Release → App-Integrität → App-Signatur). Für Maps und Google-Anmeldung
**beide** SHA-1 eintragen.

## 2. Weitere Secrets und Variablen im Repo

| Name | Art | Wofür |
|---|---|---|
| `PONDS_API_TOKEN` | Secret | Teich-API (derselbe Wert wie in Codemagic) |
| `GOOGLE_SERVER_CLIENT_ID` | Variable | Web-Client-ID für den Drive-Abgleich (`docs/SYNC.md`) |
| `PLAY_SERVICE_ACCOUNT_JSON` | Secret, optional | automatischer Upload in den Test-Track |

**Keine Google-Karte:** Für Projekte mit Rechnungsadresse im EWR gelten seit 08.07.2025 die EWR-Bedingungen
der Google Maps Platform. Danach dürfen Places-Inhalte (Namen, Sterne) mit keiner Karte angezeigt werden, auch
nicht mit einer Google-Karte; ein eigenes Cloud-Projekt ändert daran nichts
(https://developers.google.com/maps/comms/eea/faq). Die Teichsuche ist deshalb eine Liste, die Route öffnet die
Karten-App. Kein Maps-SDK-Key nötig.

**Service-Konto für den Upload:** Google Cloud → IAM → Dienstkonten → neues Konto, JSON-Schlüssel erzeugen.
Play Console → Nutzer und Berechtigungen → Nutzer einladen (E-Mail des Dienstkontos) → nur für Fangfuchs:
„Releases in Test-Tracks veröffentlichen“ und „Apps ansehen“. JSON-Inhalt als Secret eintragen.

## 3. App in der Play Console anlegen

1. Alle Apps → App erstellen: Name „Fangfuchs“, Standardsprache Deutsch, App, kostenlos.
2. **Ersten Build von Hand hochladen**: Die Play-API nimmt erst Uploads an, wenn es schon einen gibt.
   Workflow mit `track: none` starten, `app-release.aab` aus den Artefakten laden und unter
   Test und Release → Interner Test → Neuer Release hochladen.
3. Ab dann kann der Workflow mit `track: internal` (interner Test) oder `alpha` (geschlossener Test) oder `internal+alpha` (beide; lädt einmal in den internen Test und hängt dieselbe Version per `tool/android/play_add_to_track.py` an den geschlossenen Test)
   direkt hochladen. Status `draft` = in der Console noch auf „Release starten“ drücken.

## 4. Pro-Käufe in Google Play

Play Console → Monetarisieren → Produkte. Die IDs müssen exakt stimmen (`lib/core/app_info.dart`).
Produkte lassen sich erst anlegen, wenn ein Build mit der Billing-Berechtigung hochgeladen ist
(kommt über `in_app_purchase` automatisch ins Manifest) und ein Zahlungsprofil besteht.

| Produkt-ID | Art | Basis-Abo / Preis |
|---|---|---|
| `fangfuchs_pro_monthly` | Abo | Basis-Abo `monthly`, monatlich, automatisch verlängernd, 2,99 € |
| `fangfuchs_pro_yearly` | Abo | Basis-Abo `yearly`, jährlich, 17,99 €, Angebot `trial-7d`: 7 Tage kostenlos, Berechtigung „Neukunden“ |
| `fangfuchs_pro_lifetime` | Einmaliges Produkt | 44,99 € |

Google kennt keine „Abo-Gruppen“ wie Apple. Die App wechselt deshalb selbst: Wer vom Monats- zum Jahresabo
wechselt, bekommt die Restzeit angerechnet (`withTimeProration`), Jahr → Monat greift zum Ende des
bezahlten Jahres (`deferred`). Die App kann ein Abo nicht kündigen; wer zusätzlich den Einmalkauf
erwirbt, muss das Abo selbst kündigen („Abo verwalten“ auf der Pro-Seite öffnet Google Play).

**Pro-Status auf Android:** Bei jedem Start fragt die App Google Play nach den gültigen Käufen.
Was dort fehlt (abgelaufen, erstattet), beendet Pro. Ohne Netz gilt ein bestätigtes Abo noch 14 Tage
(`StorePremiumBackend.androidOfflineGrace`).

**Testen:** Play Console → Einstellungen → Lizenztests → eigene Google-Konten eintragen. Diese kaufen im
Test-Track ohne Belastung, Abos verlängern sich dort alle 5 Minuten.

## 5. Geschlossener Test (privates Konto)

Für private Entwicklerkonten, die nach dem 13.11.2023 angelegt wurden, gilt: Vor dem Produktionszugriff
muss ein **geschlossener Test mit mindestens 12 Testern über 14 Tage am Stück** laufen. Die Regel gilt
pro App. Tester als Google-Group oder E-Mail-Liste eintragen, die Tester müssen über den Opt-in-Link
beitreten und die App installieren. Danach unter „Dashboard“ den Produktionszugriff beantragen.

## 6. Store-Eintrag und Datensicherheit

Texte, Screenshots und das ausgefüllte Datensicherheits-Formular: Projektdateien
`fangfuchs/google-play/` (Entwurf).

## 7. Prüfer-Zugang

Google verlangt, dass Prüfer (und die Tester im geschlossenen Test) alle Funktionen erreichen. Unter
Mehr → Einstellungen → „Zugangscode einlösen“ (nur Android, nur solange Pro nicht aktiv ist) schaltet ein
Code Pro auf dem Gerät dauerhaft frei. Im Code steht nur der SHA-256-Wert (`lib/services/review_access.dart`);
der Klartext steht in der Play Console unter App-Inhalte → App-Zugriff. Neuer Code: Hash mit
`printf '%s' 'CODE' | sha256sum` erzeugen und in `_codeHashes` ergänzen bzw. ersetzen.
