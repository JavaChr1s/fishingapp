# Geldverdienen mit Fangfuchs

## Entscheidung: Freemium + Pro, keine Werbung

| Plan | Preis | Hinweis |
|---|---|---|
| Pro jährlich | **17,99 €** | 7 Tage kostenlos testen, als „Beliebt“ hervorgehoben (≈ 1,50 €/Monat, −50 % ggü. monatlich) |
| Pro monatlich | 2,99 € | Anker, damit das Jahresabo günstig wirkt |
| Pro lebenslang | 44,99 € | Einmalkauf für Abo-Muffel (≈ 2,5 Jahresabos) |

Preise und Produkt-IDs stehen nur in `lib/core/app_info.dart` (`ProProducts`).

Gratis sind bis zu 20 Fänge (`AppInfo.freeCatchLimit`) und 10 Gewässer & Spots (`AppInfo.freeSpotLimit`),
Pro hebt beide Limits auf. Wer schon mehr hat (Pro abgelaufen, Sicherung eingespielt), behält alles und
kann es weiter ansehen und bearbeiten, nur Neues anlegen geht dann nicht.

### Warum so

- **Fishbrain** (Marktführer) wird in Bewertungen vor allem für die Paywall kritisiert: Fangorte
  und Köderdaten hinter teurem Abo, dazu Datenschutzsorgen beim Teilen von Spots. Fangfuchs lässt das
  Fangbuch mit allen Funktionen kostenlos ausprobieren (20 Fänge, Entscheidung Chris 16.12.2026) und
  speichert alles lokal.
- **Deutsche Apps** (Fishing Plus, AngelStratege, HookBook u. a.) haben entweder Regeln *oder* ein
  Fangbuch – keine verknüpft beides. Genau das ist unser Alleinstellungsmerkmal: Die Warnung kommt
  im Moment des Eintragens („Zurücksetzen! Hecht hat bis 30.04. Schonzeit“).
- Viele Nutzer wünschen sich eine **Einmalkauf-Option**; sie senkt Abo-Widerstand und bringt sofort Umsatz.
- **Keine Werbung**: Angler nutzen die App am Wasser, oft mit nassen Händen und schlechtem Netz.
  Werbung wirkt dort billig und kostet Bewertungen. Bei der zu erwartenden Reichweite brächte sie
  zudem nur wenige Euro pro 1.000 Nutzer und Monat.

### Was Pro attraktiv macht (Upgrade-Momente)

1. **Urlaub / anderes Bundesland**: Die App erkennt per GPS, dass man woanders ist, und bietet Pro an.
2. **Gewässerordnung**: Vereinsmaße sind oft strenger als das Landesrecht → „Eigene Gewässerregeln“.
3. **Jahresende**: Viele Vereine verlangen eine Fangmeldung → PDF mit einem Tipp.
4. **Ab ca. 10 Fängen**: Die Statistik zeigt „deine beste Uhrzeit / dein bester Köder“ als Vorschau.
5. **Fischereischein läuft ab**: Dokumente mit Erinnerung.

## Grobe Rechnung (Annahmen, keine Garantie)

| Annahme | Wert |
|---|---|
| Aktive Angler in DE mit Fischereischein | ca. 1,5–2 Mio. |
| Installationen im 1. Jahr (ohne bezahlte Werbung) | 30.000 |
| Anteil, der zu Pro wechselt | 4–6 % |
| Durchschnittserlös je Pro-Nutzer und Jahr (Mix, nach 15 % Store-Gebühr) | ca. 16 € |
| **Umsatz Jahr 1** | **ca. 19.000–29.000 €** |

Apple und Google nehmen 15 % im „Small Business Program“ (bis 1 Mio. $ Umsatz) – Antrag stellen!

## Weitere Einnahmequellen (später)

- **Partnerschaften mit Vereinen/Verbänden**: Gewässerordnung als fertiges Regelpaket, Vereins-Lizenz.
- **Angelkarten-Verkauf** über Partner (z. B. Hejfish, Fischerkarte) gegen Provision.
- **Affiliate** für Köder aus der Statistik („dein Top-Köder“) – nur dezent, keine Banner.

## Technik Kaufabwicklung

- `in_app_purchase` (Apple StoreKit / Google Play Billing) ist eingebaut, inkl. Wiederherstellen.
- Abo-Laufzeit: auf iOS das Ablaufdatum aus der Apple-Transaktion, auf Android die gerade gültigen Käufe. **Für den Live-Betrieb empfehlen wir RevenueCat**
  (bis 2.500 $ Monatsumsatz kostenlos): serverseitige Belegprüfung, Kündigungen, Rabatte, A/B-Tests der Paywall.
- In der Web-Vorschau und unter Linux wird Pro nur simuliert (`DemoPremiumBackend`).

## Pro verschenken (Freunde, Influencer)

- **Apple:** Angebotscodes in App Store Connect, für Lifetime unter „In-App-Käufe“, für Abos unter „Abonnements“.
  Voraussetzung: App veröffentlicht, Produkt genehmigt. Einmalcodes gibt es ab 500 Stück, höchstens 6 Monate gültig.
- **Google Play:** Play Console → Mit Google Play monetarisieren → Aktionscodes.
- Die App erkennt eingelöste Codes beim Start, bei der Rückkehr in die App, laufend über den Kauf-Stream
  und über „Käufe wiederherstellen“. Auf der Pro-Seite gibt es außerdem „Code einlösen“.
