import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/app_data.dart';
import '../services/sync/drive_backend.dart';
import '../services/sync/icloud_backend.dart';
import '../services/sync/sync_backend.dart';
import '../services/sync/sync_service.dart';
import 'providers.dart';

/// iCloud auf iOS, Google Drive auf Android, sonst kein Cloud-Sync.
final syncBackendProvider = Provider<SyncBackend?>((ref) {
  if (kIsWeb) return null;
  return switch (defaultTargetPlatform) {
    TargetPlatform.iOS => ICloudBackend(),
    TargetPlatform.android => DriveBackend(),
    _ => null,
  };
});

/// Fotos im App-Ordner, in Tests ersetzbar.
final photoFilesProvider = Provider<PhotoFiles>((ref) => const PhotoFiles());

/// Zugriff des Abgleichs auf die App-Daten und den Abgleich-Stand dieses Geräts.
final localSyncStateProvider = Provider<LocalSyncState>((ref) {
  final repo = ref.watch(appRepositoryProvider);
  return LocalSyncState(
    store: repo.store,
    read: () => ref.read(appDataProvider).value ?? const AppData(),
    write: (before, after) async {
      final notifier = ref.read(appDataProvider.notifier);
      if (!identical(ref.read(appDataProvider).value, before)) return false;
      ref.read(syncControllerProvider.notifier)._applying = true;
      try {
        await notifier.replaceAll(after);
      } finally {
        ref.read(syncControllerProvider.notifier)._applying = false;
      }
      return true;
    },
  );
});

class SyncState {
  const SyncState({this.running = false, this.lastSync, this.error, this.availability});
  final bool running;
  final DateTime? lastSync;
  final String? error;
  final SyncAvailability? availability;

  SyncState copyWith({bool? running, DateTime? lastSync, String? error, bool clearError = false, SyncAvailability? availability}) =>
      SyncState(
        running: running ?? this.running,
        lastSync: lastSync ?? this.lastSync,
        error: clearError ? null : (error ?? this.error),
        availability: availability ?? this.availability,
      );
}

final syncControllerProvider = NotifierProvider<SyncController, SyncState>(SyncController.new);

/// Startet den Abgleich beim Start, beim Zurückkehren in die App und kurz nach Änderungen.
class SyncController extends Notifier<SyncState> {
  Timer? _debounce;
  bool _applying = false;
  bool _again = false;

  /// Wartezeit nach einer Änderung, damit mehrere Änderungen in einem Abgleich landen.
  static const debounce = Duration(seconds: 8);

  @override
  SyncState build() {
    ref.onDispose(() => _debounce?.cancel());
    ref.listen(appDataProvider, (prev, next) {
      if (_applying || prev?.value == null || next.value == null) return;
      if (!identical(prev!.value, next.value) && _enabled) schedule();
    });
    Future.microtask(() async {
      final repo = ref.read(localSyncStateProvider);
      final ledger = await repo.loadLedger();
      state = state.copyWith(lastSync: ledger.lastSync);
    });
    return const SyncState();
  }

  bool get _enabled => ref.read(settingsProvider).cloudSync && ref.read(syncBackendProvider) != null;

  void schedule([Duration delay = debounce]) {
    _debounce?.cancel();
    _debounce = Timer(delay, () => unawaited(syncNow()));
  }

  /// Abgleich jetzt. Fehler landen im Zustand, nicht als Ausnahme.
  Future<void> syncNow() async {
    final backend = ref.read(syncBackendProvider);
    if (backend == null || !ref.read(settingsProvider).cloudSync) return;
    if (state.running) {
      _again = true;
      return;
    }
    state = state.copyWith(running: true, clearError: true);
    try {
      final service = SyncService(
        backend: backend,
        local: ref.read(localSyncStateProvider),
        clock: ref.read(clockProvider),
        photos: ref.read(photoFilesProvider),
      );
      final outcome = await service.run();
      if (outcome.retryLater) _again = true;
      state = state.copyWith(running: false, lastSync: ref.read(clockProvider)(), availability: SyncAvailability.available);
    } on SyncException catch (e) {
      state = state.copyWith(running: false, error: e.message);
    } catch (e) {
      state = state.copyWith(running: false, error: 'Abgleich fehlgeschlagen: $e');
    }
    if (_again) {
      _again = false;
      schedule(const Duration(seconds: 2));
    }
  }

  /// Einschalten: ggf. anmelden, dann sofort abgleichen.
  Future<String?> enable() async {
    final backend = ref.read(syncBackendProvider);
    if (backend == null) return SyncAvailability.unsupported.message;
    try {
      var a = await backend.availability();
      if (a == SyncAvailability.signInRequired) {
        await backend.connect();
        a = await backend.availability();
      }
      state = state.copyWith(availability: a);
      if (a != SyncAvailability.available) return a.message;
    } on SyncException catch (e) {
      return e.message;
    }
    await ref.read(appDataProvider.notifier).updateSettings((s) => s.copyWith(cloudSync: true, syncHintShown: true));
    await syncNow();
    return state.error;
  }

  /// Ausschalten. Die Daten auf dem Gerät bleiben, die Cloud-Kopie auf Wunsch nicht.
  Future<String?> disable({required bool deleteCloudCopy}) async {
    _debounce?.cancel();
    final backend = ref.read(syncBackendProvider);
    await ref.read(appDataProvider.notifier).updateSettings((s) => s.copyWith(cloudSync: false));
    await ref.read(localSyncStateProvider).resetLedger();
    state = const SyncState();
    if (backend == null) return null;
    try {
      if (deleteCloudCopy) await backend.deleteAll();
      await backend.disconnect();
    } on SyncException catch (e) {
      return e.message;
    } catch (e) {
      return '$e';
    }
    return null;
  }

  /// Nach dem Wiederherstellen einer Sicherung oder „Alles löschen“: Der nächste
  /// Abgleich soll vereinen und nichts in der Cloud löschen.
  Future<void> forgetLastSync() => ref.read(localSyncStateProvider).resetLedger();
}
