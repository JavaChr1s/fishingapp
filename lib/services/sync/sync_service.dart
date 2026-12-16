import 'dart:convert';

import '../../models/app_data.dart';
import '../storage.dart';
import '../storage_file_stub.dart' if (dart.library.io) '../storage_file_io.dart' as files;
import 'sync_backend.dart';
import 'sync_engine.dart';

/// Zugriff auf die Fotos im App-Ordner, in Tests ersetzbar.
class PhotoFiles {
  const PhotoFiles();
  Future<String?> existing(String name) => files.existingPhotoPath(name);
  Future<String> target(String name) => files.photoTargetPath(name);
}

/// Lokaler Abgleich-Stand: die App-Daten und das [SyncLedger] dieses Geräts.
class LocalSyncState {
  LocalSyncState({required this.store, required this.read, required this.write});

  static const ledgerKey = 'fangfuchs_sync_ledger';

  final KeyValueStore store;
  final AppData Function() read;

  /// Übernimmt zusammengeführte Daten, aber nur, wenn sich [before] seitdem nicht
  /// geändert hat (der Nutzer könnte während des Abgleichs etwas eingetragen haben).
  final Future<bool> Function(AppData before, AppData after) write;

  Future<SyncLedger> loadLedger() async {
    final s = await store.read(ledgerKey);
    if (s == null) return const SyncLedger();
    try {
      return SyncLedger.fromJson(Map<String, dynamic>.from(jsonDecode(s) as Map));
    } catch (_) {
      return const SyncLedger();
    }
  }

  Future<void> saveLedger(SyncLedger l) => store.write(ledgerKey, jsonEncode(l.toJson()));

  /// Vergisst den letzten Abgleich. Danach erzeugt ein Abgleich keine Löschungen,
  /// sondern vereint nur (z. B. nach dem Wiederherstellen einer Sicherung).
  Future<void> resetLedger() => store.write(ledgerKey, jsonEncode(const SyncLedger().toJson()));
}

class SyncOutcome {
  const SyncOutcome({this.downloaded = 0, this.uploaded = 0, this.localChanged = false, this.retryLater = false});
  final int downloaded;
  final int uploaded;
  final bool localChanged;

  /// Während des Abgleichs wurde lokal etwas geändert: gleich noch einmal abgleichen.
  final bool retryLater;
}

/// Ein Abgleich mit der Cloud: laden, zusammenführen, lokal übernehmen, hochladen, Fotos abgleichen.
class SyncService {
  SyncService({required this.backend, required this.local, required this.clock, this.photos = const PhotoFiles()});

  final SyncBackend backend;
  final LocalSyncState local;
  final DateTime Function() clock;
  final PhotoFiles photos;
  static const _engine = SyncEngine();

  Future<SyncOutcome> run() async {
    final availability = await backend.availability();
    if (availability != SyncAvailability.available) throw SyncException(availability.message);

    SyncSnapshot? merged;
    var localChanged = false;
    var retryLater = false;
    for (var attempt = 0; attempt < 4; attempt++) {
      final text = await backend.fetchSnapshot();
      final remote = text == null ? null : SyncSnapshot.decode(text);
      final before = local.read();
      final ledger = await local.loadLedger();
      final now = clock();
      final r = _engine.reconcile(local: before, ledger: ledger, remote: remote, now: now);
      if (r.localChanged) {
        if (await local.write(before, r.data)) {
          localChanged = true;
          await local.saveLedger(r.ledger.withLastSync(now));
        } else {
          retryLater = true;
        }
      } else {
        await local.saveLedger(r.ledger.withLastSync(now));
      }
      if (!r.remoteChanged || await backend.saveSnapshot(r.snapshot.encode())) {
        merged = r.snapshot;
        break;
      }
      // Ein anderes Gerät war schneller: neu laden und noch einmal zusammenführen.
    }
    if (merged == null) throw const SyncException('Der Abgleich ist gerade nicht möglich, bitte später erneut versuchen.');

    var up = 0, down = 0;
    final needed = SyncEngine.photoNames(merged);
    if (needed.isNotEmpty) {
      final inCloud = await backend.existingPhotos(needed);
      for (final name in needed) {
        final path = await photos.existing(name);
        if (path != null && !inCloud.contains(name)) {
          await backend.uploadPhoto(name, path);
          up++;
        } else if (path == null && inCloud.contains(name)) {
          if (await backend.downloadPhoto(name, await photos.target(name))) down++;
        }
      }
    }
    return SyncOutcome(downloaded: down, uploaded: up, localChanged: localChanged, retryLater: retryLater);
  }
}
