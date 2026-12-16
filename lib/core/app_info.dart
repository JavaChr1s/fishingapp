import 'package:flutter/foundation.dart';

/// Zentrale App-Konstanten. Name, Preise und Produkt-IDs werden nur hier geändert.
class AppInfo {
  static const name = 'Fangfuchs';
  static const tagline = 'Das Fangbuch, das die Regeln kennt';
  static const supportEmail = 'office@jung-christopher.de';
  static const privacyUrl = 'https://jung-christopher.de/fangfuchs/datenschutz/';
  /// Google-Karte nur aktivieren, wenn die Maps-SDK-Keys in iOS/Android
  /// eingetragen sind (siehe docs/RELEASE.md): `--dart-define=GOOGLE_MAPS=true`.
  static const googleMapsEnabled = bool.fromEnvironment('GOOGLE_MAPS');
  static const termsUrlApple = 'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/';
  static const termsUrlGooglePlay = 'https://play.google.com/intl/de_de/about/play-terms/';
  static const packageName = 'de.fangfuchs';

  /// Nutzungsbedingungen des Stores, über den gekauft wird.
  static String termsUrlFor(TargetPlatform platform) =>
      platform == TargetPlatform.android ? termsUrlGooglePlay : termsUrlApple;

  /// Google Play: Seite, auf der der Nutzer sein Abo verwaltet oder kündigt.
  static Uri playSubscriptionUrl(String productId) => Uri.https(
      'play.google.com', '/store/account/subscriptions', {'sku': productId, 'package': packageName});

  /// So viele Fänge darf die Gratis-Version speichern. Pro: unbegrenzt.
  static const freeCatchLimit = 20;

  /// Darf ein weiterer Fang eingetragen werden? Bestehende Fänge bleiben immer
  /// sichtbar und bearbeitbar, auch über dem Limit.
  static bool canAddCatch({required bool isPro, required int count}) => isPro || count < freeCatchLimit;

  /// So viele Gewässer & Spots darf die Gratis-Version speichern. Pro: unbegrenzt.
  static const freeSpotLimit = 10;

  /// Darf ein weiteres Gewässer angelegt werden? Bestehende bleiben immer
  /// sichtbar und bearbeitbar, auch wenn es mehr als das Limit sind
  /// (z. B. nach Ablauf von Pro oder dem Einspielen einer Sicherung).
  static bool canAddSpot({required bool isPro, required int count}) => isPro || count < freeSpotLimit;
}

/// In-App-Käufe. Die IDs müssen identisch in App Store Connect bzw. Google Play angelegt werden.
class ProProducts {
  static const monthly = 'fangfuchs_pro_monthly';
  static const yearly = 'fangfuchs_pro_yearly';
  static const lifetime = 'fangfuchs_pro_lifetime';
  static const all = {monthly, yearly, lifetime};

  /// Anzeigepreise, falls der Store (noch) keine Preise liefert, z. B. in der Vorschau.
  static const fallbackPrices = {
    monthly: '2,99 €',
    yearly: '17,99 €',
    lifetime: '44,99 €',
  };

  static const trialDays = 7;
}

/// Funktionen, die Pro benötigen. Alles andere ist kostenlos.
enum ProFeature {
  catches('Unbegrenztes Fangbuch (gratis: ${AppInfo.freeCatchLimit} Fänge)'),
  allStates('Alle 16 Bundesländer & automatische Erkennung per GPS'),
  waterRules('Eigene Gewässerregeln (Verein, Gastkarte)'),
  insights('Auswertungen: Uhrzeit, Mond, Luftdruck, Köder'),
  successProfile('Erfolgsprofil: wann du an deinem Gewässer am besten fängst'),
  forecast('7-Tage-Beißprognose je Fischart mit Luftdruckkurve'),
  fishId('Fischart per Foto erkennen (Apple Intelligence, auf dem Gerät)'),
  documents('Fischereischein & Angelkarten mit Ablauf-Erinnerung'),
  export('Fangmeldung als PDF & Export für Excel (CSV)'),
  map('Private Fangkarte'),
  spots('Unbegrenzt viele Gewässer & Spots (gratis: ${AppInfo.freeSpotLimit})'),
  ponds('Google-Sterne & Sternefilter für Forellenhöfe');

  const ProFeature(this.label);
  final String label;
}
