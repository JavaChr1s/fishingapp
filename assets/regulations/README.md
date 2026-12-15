# Regeldaten pflegen (Schonzeiten, Mindestmaße, Fangbegrenzungen)

Jedes Bundesland hat **eine Datei**: `assets/regulations/<KÜRZEL>.json`
(`BW BY BE BB HB HH HE MV NI NW RP SL SN ST SH TH`).

Nach einer Änderung:

1. Datei bearbeiten (z. B. Mindestmaß ändern).
2. `lastChecked` auf das Prüfdatum setzen.
3. `flutter test test/regulations_data_test.dart` ausführen. Der Test meldet Tippfehler,
   unbekannte Fischarten, falsche Datumsangaben und fehlende Quellen.

Die App muss dafür **nicht** umprogrammiert werden. Später können dieselben Dateien auch
ohne App-Update von einem Server geladen werden (`RegulationRepository`).

## Aufbau einer Datei

```json
{
  "schemaVersion": 1,
  "state": "NW",
  "name": "Nordrhein-Westfalen",
  "legalBasis": "Landesfischereiverordnung (LFischVO) …",
  "lastChecked": "2026-12-15",
  "verification": "official",
  "sources": [{ "title": "LFischVO NRW", "url": "https://…" }],
  "notes": ["Allgemeine Hinweise, die in der App angezeigt werden"],
  "rules": [
    { "species": "hecht", "closed": ["02-15/04-30"], "minCm": 45, "ref": "§ 2 Nr. 6, § 3" }
  ]
}
```

| Feld | Bedeutung |
|---|---|
| `verification` | `official` = gegen amtlichen Text geprüft, `secondary` = nur Sekundärquelle, **muss noch geprüft werden** |
| `species` | ID aus `lib/data/species_catalog.dart` (z. B. `hecht`, `zander`, `bachforelle`) |
| `closed` | Liste von Schonzeiten `"MM-TT/MM-TT"`, jeweils einschließlich. Über den Jahreswechsel geht auch: `"10-15/03-15"`. `"02-29"` heißt „Ende Februar“ (gilt auch in Nicht-Schaltjahren) |
| `minCm` | Mindestmaß in cm (Kopfspitze bis Ende Schwanzflosse) |
| `maxCm` | Höchstmaß (Entnahmefenster): größere Fische müssen zurückgesetzt werden |
| `protected` | `true` = ganzjährig geschont / Fangverbot |
| `dailyLimit` | Höchstzahl pro Person und Fangtag |
| `water` | `all` (Standard), `inland` (Binnengewässer) oder `coastal` (Küstengewässer) |
| `condition` | Regel gilt nur unter einer Bedingung, z. B. `"nur Rheinhauptstrom"`. Solche Regeln zeigt die App als Hinweis, nicht als harte Warnung |
| `note` | Zusatzinfo zur Regel |
| `ref` | Paragraph / Fundstelle |
| `uncertain` | `true` = Wert ist unsicher oder widersprüchlich, bitte gegen die Verordnung prüfen |

## Prüfstand (Dezember 2026)

| Land | Grundlage | Stand |
|---|---|---|
| NW | LFischVO, Fassung 03.07.2026 (recht.nrw.de) | amtlich geprüft |
| BY | AVBayFiG Anlage, gültig ab 01.06.2025 (gesetze-bayern.de) | amtlich geprüft |
| BB | BbgFischO, zuletzt geändert 24.08.2026 (bravors) | amtlich geprüft |
| SN | SächsFischVO vom 22.04.2022 (fischerei.sachsen.de) | amtlich geprüft |
| HE | HFischV vom 14.04.2023 (GVBl. 2023 S. 318) | amtlich, Entnahmefenster bitte prüfen |
| NI | BiFiO 1989/2005 (LAVES) binnen; Küste nur Sekundärquelle | teilweise |
| BW | LFischVO, nur Auszug § 1 (umwelt-online, Stand 03/2026) | teilweise |
| RP, BE, MV, SH, HH, HB, SL, ST, TH | schonzeiten.de (Sekundärquelle) | **ungeprüft** |

Gewässer- und Vereinsordnungen können strenger sein. Dafür gibt es in der App „Eigene Gewässerregeln“.
