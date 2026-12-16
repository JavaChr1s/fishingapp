import 'package:flutter/services.dart';

import 'sync_backend.dart';

/// Abgleich über die private CloudKit-Datenbank des Nutzers (Container
/// `iCloud.de.fangfuchs`, Zone „Fangfuchs“). Die Gegenseite ist
/// `ICloudSyncChannel` in ios/Runner/AppDelegate.swift.
class ICloudBackend extends SyncBackend {
  ICloudBackend({MethodChannel? channel}) : _channel = channel ?? const MethodChannel('de.fangfuchs/icloud_sync');

  final MethodChannel _channel;

  @override
  String get label => 'iCloud';

  @override
  Future<SyncAvailability> availability() async {
    try {
      final s = await _channel.invokeMethod<String>('status');
      return switch (s) {
        'available' => SyncAvailability.available,
        'noAccount' => SyncAvailability.noAccount,
        'restricted' => SyncAvailability.restricted,
        'temporarilyUnavailable' => SyncAvailability.temporarilyUnavailable,
        _ => SyncAvailability.temporarilyUnavailable,
      };
    } on MissingPluginException {
      return SyncAvailability.unsupported;
    }
  }

  Future<T?> _call<T>(String method, [Map<String, Object?>? args]) async {
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on PlatformException catch (e) {
      throw SyncException(switch (e.code) {
        'quotaExceeded' => 'Dein iCloud-Speicher ist voll.',
        'notAuthenticated' => 'Auf diesem Gerät ist kein iCloud-Konto angemeldet.',
        'network' => 'Keine Verbindung zu iCloud.',
        _ => 'iCloud: ${e.message ?? e.code}',
      });
    }
  }

  @override
  Future<String?> fetchSnapshot() => _call<String>('fetchSnapshot');

  @override
  Future<bool> saveSnapshot(String payload) async {
    final r = await _call<String>('saveSnapshot', {'payload': payload});
    return r != 'conflict';
  }

  @override
  Future<Set<String>> existingPhotos(Set<String> names) async {
    if (names.isEmpty) return {};
    final r = await _call<List<Object?>>('existingPhotos', {'names': names.toList()});
    return {...?r?.whereType<String>()};
  }

  @override
  Future<void> uploadPhoto(String name, String path) => _call<void>('uploadPhoto', {'name': name, 'path': path});

  @override
  Future<bool> downloadPhoto(String name, String path) async =>
      await _call<bool>('downloadPhoto', {'name': name, 'path': path}) ?? false;

  @override
  Future<void> deleteAll() => _call<void>('deleteAll');
}
