import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Prüfer-Zugang für Google Play.
///
/// Google verlangt, dass App-Prüfer alle Funktionen kostenlos erreichen. Dafür gibt es einen
/// Zugangscode, der Pro auf diesem Gerät freischaltet. Im Repo steht nur sein SHA-256-Wert;
/// der Code selbst steht in der Play Console unter „App-Zugriff“.
///
/// Nur auf Android angeboten: Apple erlaubt keine Freischaltung digitaler Inhalte an In-App-Käufen
/// vorbei, dort testen Prüfer mit Sandbox-Käufen.
class ReviewAccess {
  ReviewAccess._();

  static const _prefsKey = 'review_access_v1';

  /// SHA-256 der gültigen Codes (Großschreibung, ohne Leerzeichen).
  static const _codeHashes = {
    'a78e6f3a57aa2612aa96eb0b48c52cf58eaf49bab5c1969cf66fbeaeb1612da7',
  };

  static bool get offered => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Normalisiert die Eingabe: Groß, ohne Leerzeichen, Gedankenstriche als Bindestrich.
  @visibleForTesting
  static String normalize(String input) =>
      input.toUpperCase().replaceAll(RegExp(r'\s+'), '').replaceAll(RegExp('[–—]'), '-');

  static bool isValid(String input) =>
      _codeHashes.contains(sha256.convert(utf8.encode(normalize(input))).toString());

  static Future<bool> isUnlocked() async {
    if (!offered) return false;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefsKey) ?? false;
  }

  /// Prüft den Code und merkt sich die Freischaltung. Gibt zurück, ob der Code gültig war.
  static Future<bool> redeem(String input) async {
    if (!isValid(input)) return false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsKey, true);
    return true;
  }
}
