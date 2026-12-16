import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_data.dart';
import 'storage_file_stub.dart' if (dart.library.io) 'storage_file_io.dart' as file_store;

/// Speichert Rohdaten als Text. So lässt sich der Speicher in Tests austauschen.
abstract class KeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

class MemoryStore implements KeyValueStore {
  final Map<String, String> data = {};
  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<void> write(String key, String value) async => data[key] = value;
}

/// Web-Vorschau: SharedPreferences (localStorage).
class PrefsStore implements KeyValueStore {
  @override
  Future<String?> read(String key) async => (await SharedPreferences.getInstance()).getString(key);
  @override
  Future<void> write(String key, String value) async =>
      (await SharedPreferences.getInstance()).setString(key, value);
}

KeyValueStore createDefaultStore() => kIsWeb ? PrefsStore() : file_store.FileStore();

/// Lädt und speichert [AppData]. Alle Daten bleiben auf dem Gerät.
class AppRepository {
  AppRepository(this.store);

  static const _key = 'kescher_data_v1';
  final KeyValueStore store;

  Future<AppData> load() async {
    final raw = await store.read(_key);
    if (raw == null || raw.isEmpty) return const AppData();
    try {
      return AppData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('Konnte gespeicherte Daten nicht lesen: $e');
      // Defekte Datei nicht überschreiben, sondern sichern.
      await store.write('${_key}_corrupt_${DateTime.now().millisecondsSinceEpoch}', raw);
      return const AppData();
    }
  }

  Future<void> save(AppData data) => store.write(_key, jsonEncode(data.toJson()));

  String exportJson(AppData data) => const JsonEncoder.withIndent('  ').convert(data.toJson());

  AppData importJson(String json) => AppData.fromJson(jsonDecode(json) as Map<String, dynamic>);
}
