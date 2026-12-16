# Kescher Teich-API (Cloudflare Worker)

Liefert der App Forellenhöfe und Angelteiche im Umkreis.

## Was gespeichert wird (Google Maps Platform Terms)

| Daten | Quelle | Gespeichert? |
|---|---|---|
| Name, Adresse, Website, Telefon, Öffnungszeiten | OpenStreetMap | Ja, 7 Tage je Kachel (ODbL, Quellenangabe nötig) |
| `place_id` | Google | Ja, dauerhaft (ausdrücklich erlaubt) |
| Zuordnung OSM-Teich → `place_id` | eigene Berechnung | Ja, dauerhaft |
| Koordinaten | Google | Ja, aber höchstens 30 Tage (wir: 29 Tage) |
| Name, Sterne, Bewertungsanzahl, Adresse | Google | **Nie.** Nur live an Pro-Nutzer |

Google-Inhalte dürfen nur auf einer **Google-Karte** angezeigt werden. Die App nutzt dafür das
kostenlose Maps SDK für iOS/Android.

## Wer bekommt was

- **Alle Nutzer** (`ratings=0`): Alle Teiche aus OSM und dem `place_id`-Cache, filterbar nach
  Umkreis. Ein Tipp öffnet nach Bestätigung Google Maps mit allen Bewertungen. Für eine neue Kachel
  holt der Worker einmal per *Text Search Pro* die IDs und Koordinaten (5.000 Abrufe/Monat frei).
- **Pro** (`ratings=1`): Eine *Text Search Enterprise* je Suche liefert Sterne für bis zu 20 Teiche
  auf einmal (1.000 Abrufe/Monat frei). Damit funktionieren Sternefilter und Sortierung.

Hinweis: Den Pro-Status prüft der Worker noch nicht (dafür bräuchte es eine Prüfung der
App-Store-Belege). Bis dahin begrenzen Gerätelimit und Monatsbudgets die Kosten.

## Kostenbremse

| Variable | Standard | Wirkung |
|---|---|---|
| `MONTHLY_GOOGLE_BUDGET` | 950 | Sterne-Abrufe (Enterprise) pro Kalendermonat, 1.000 sind frei |
| `MONTHLY_GOOGLE_BUDGET_BY_MONTH` | leer | Abweichendes Sterne-Budget für einzelne Monate, z. B. `2027-01=3000,2027-02=3000` |
| `DISCOVERY_BUDGET` | 4500 | Entdecken-Abrufe (Pro-SKU) pro Kalendermonat, 5.000 sind frei |
| `DEVICE_DAILY_LIMIT` | 15 | Google-Abrufe pro Gerät und Tag |
| `MAX_RADIUS_KM` | 50 | Größter Suchradius |

Ist ein Budget erreicht, liefert der Worker weiter alle gecachten Teiche, nur ohne Sterne
(`"ratings": "budget"` bzw. `"device_limit"`).

**Zweites Sicherheitsnetz:** In der Google Cloud Console unter *APIs & Dienste → Places API (New) →
Kontingente* ein Tageslimit für „SearchText requests per day“ setzen (z. B. 180). Dann kann selbst
ein Fehler im Worker keine Kosten verursachen.

## Einrichtung

1. **Google Cloud**
   - Projekt anlegen, Abrechnung aktivieren (nötig, auch wenn wir im Freikontingent bleiben).
   - *Places API (New)* aktivieren und einen API-Key erstellen. Den Key auf **Places API (New)**
     beschränken. Dieser Key bleibt geheim im Worker.
   - *Maps SDK for iOS* und *Maps SDK for Android* aktivieren und je einen eigenen Key erstellen,
     beschränkt auf die Bundle-ID `de.fangfuchs` bzw. Paketname + SHA-1. Diese Keys stehen in der App
     (siehe `docs/RELEASE.md`).
2. **Cloudflare**
   ```bash
   cd server/ponds-worker
   npx wrangler login
   npx wrangler kv namespace create PONDS_KV   # id in wrangler.toml eintragen
   npx wrangler secret put GOOGLE_PLACES_KEY    # Places-Key aus Schritt 1
   npx wrangler secret put APP_TOKEN            # beliebiger langer Zufallswert, z. B. openssl rand -hex 24
   npx wrangler deploy
   ```
3. **App**: Worker-URL und `APP_TOKEN` beim Build übergeben:
   ```bash
   flutter build ipa --dart-define=PONDS_API_URL=https://kescher-ponds.<konto>.workers.dev \
                     --dart-define=PONDS_API_TOKEN=<APP_TOKEN>
   ```

## API

`GET /v1/ponds?lat=51.2&lng=7.1&radius_km=25&ratings=1`
Header `X-Kescher-Token: <APP_TOKEN>`, `X-Kescher-Device: <anonyme Installations-ID>`

```json
{
  "ratings": "live",
  "budgetLeft": 812,
  "attribution": { "osm": "© OpenStreetMap-Mitwirkende (ODbL)", "google": "Bewertungen: Google" },
  "places": [
    { "name": "Forellenhof Müller", "lat": 51.2, "lng": 7.1, "distanceKm": 0.4,
      "address": "Teichweg 3, 42000 Wuppertal", "rating": 4.6, "ratingCount": 212,
      "placeId": "ChIJ…", "mapsUri": "https://maps.google.com/?cid=…", "source": "osm+google",
      "website": null, "phone": null, "openingHours": null }
  ]
}
```

## Tests

```bash
npm test   # node --test, ohne Abhängigkeiten
```
