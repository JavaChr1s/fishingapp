import 'dart:convert';

import '../../models/app_data.dart';
import '../../models/catch_entry.dart';
import '../../models/fishing_session.dart';
import '../../models/license_document.dart';
import '../../models/photo_ref.dart';
import '../../models/spot.dart';

/// Abgleich zwischen Geräten, ohne eigenen Server.
///
/// Jedes Gerät beschreibt seine Daten als [SyncSnapshot]: alle Einträge mit
/// Schlüssel (`catch:<id>`, `spot:<id>` …) und dem Zeitpunkt der letzten
/// Änderung, dazu gelöschte Einträge als Grabsteine. Zwei Snapshots werden je
/// Eintrag zusammengeführt, die neueste Änderung gewinnt. Dieselbe Logik
/// nutzen iCloud, Google Drive und die WLAN-Übertragung.
///
/// Die Modelle selbst kennen keinen Änderungszeitpunkt. Das [SyncLedger] merkt
/// sich deshalb je Eintrag einen Fingerabdruck des zuletzt abgeglichenen
/// Stands: Weicht der aktuelle Eintrag davon ab, wurde er seitdem geändert.
class SyncEngine {
  const SyncEngine();

  static const sharedSettingsKey = 'settings:shared';

  /// Grabsteine werden nach dieser Zeit vergessen.
  static const tombstoneTtl = Duration(days: 365);

  /// Schlüssel und JSON aller abzugleichenden Einträge.
  static Map<String, Map<String, dynamic>> entitiesOf(AppData data) => {
        for (final c in data.catches) 'catch:${c.id}': c.toJson(),
        for (final s in data.spots) 'spot:${s.id}': s.toJson(),
        for (final d in data.documents) 'document:${d.id}': d.toJson(),
        for (final s in data.sessions) 'session:${s.id}': s.toJson(),
        sharedSettingsKey: _sharedSettings(data.settings),
      };

  /// Nur Einstellungen, die auf allen Geräten gleich sein sollen.
  static Map<String, dynamic> _sharedSettings(AppSettings s) => {
        if (s.homeStateCode != null) 'homeStateCode': s.homeStateCode,
        if (s.anglerName != null) 'anglerName': s.anglerName,
        'favoriteSpecies': s.favoriteSpecies,
      };

  /// Fingerabdruck eines Eintrags (stabil gegenüber der Reihenfolge der Felder).
  static String fingerprint(Map<String, dynamic> json) => _fnv(jsonEncode(_canonical(json)));

  static Object? _canonical(Object? v) {
    if (v is Map) {
      final keys = v.keys.map((k) => k.toString()).toList()..sort();
      return {for (final k in keys) k: _canonical(v[k])};
    }
    if (v is List) return [for (final e in v) _canonical(e)];
    return v;
  }

  static String _fnv(String s) {
    // FNV-1a 64 Bit, in zwei 32-Bit-Hälften, damit es auch im Web exakt rechnet.
    var h1 = 0x811c9dc5, h2 = 0x050c5d1f;
    for (final c in utf8.encode(s)) {
      h1 = ((h1 ^ c) * 0x01000193) & 0xFFFFFFFF;
      h2 = ((h2 ^ c) * 0x01000193 + (h1 >> 7)) & 0xFFFFFFFF;
    }
    return '${h1.toRadixString(16).padLeft(8, '0')}${h2.toRadixString(16).padLeft(8, '0')}';
  }

  /// Beschreibt den lokalen Stand. Geänderte Einträge bekommen [now] als
  /// Änderungszeitpunkt, verschwundene einen Grabstein.
  SyncSnapshot describe(AppData data, SyncLedger ledger, DateTime now) {
    final ms = now.millisecondsSinceEpoch;
    final entities = <String, SyncEntity>{};
    for (final e in entitiesOf(data).entries) {
      final fp = fingerprint(e.value);
      final known = ledger.entries[e.key];
      var updatedAt = known != null && known.fingerprint == fp ? known.updatedAt : ms;
      // Ein neues Gerät soll beim ersten Abgleich nicht Name und Bundesland der anderen überschreiben.
      if (known == null && e.key == sharedSettingsKey) updatedAt = 0;
      entities[e.key] = SyncEntity(updatedAt, e.value);
    }
    final tombstones = <String, int>{...ledger.tombstones};
    for (final key in ledger.entries.keys) {
      if (!entities.containsKey(key)) tombstones[key] = ms;
    }
    // Ein wieder angelegter Eintrag mit demselben Schlüssel hebt den Grabstein auf.
    for (final key in entities.keys) {
      final t = tombstones[key];
      if (t != null && entities[key]!.updatedAt >= t) tombstones.remove(key);
    }
    return SyncSnapshot(entities: entities, tombstones: tombstones);
  }

  /// Führt zwei Stände zusammen: je Eintrag gewinnt die neueste Änderung, auch über eine Löschung.
  SyncSnapshot merge(SyncSnapshot a, SyncSnapshot b, {DateTime? now}) {
    final keys = {...a.entities.keys, ...b.entities.keys, ...a.tombstones.keys, ...b.tombstones.keys};
    final entities = <String, SyncEntity>{};
    final tombstones = <String, int>{};
    final cutoff = now?.subtract(tombstoneTtl).millisecondsSinceEpoch;
    for (final k in keys) {
      final ea = a.entities[k], eb = b.entities[k];
      SyncEntity? e;
      if (ea != null && eb != null) {
        // Gleichstand: der inhaltlich „größere“ Fingerabdruck gewinnt, damit beide Geräte gleich entscheiden.
        if (ea.updatedAt != eb.updatedAt) {
          e = ea.updatedAt > eb.updatedAt ? ea : eb;
        } else {
          e = fingerprint(ea.data).compareTo(fingerprint(eb.data)) >= 0 ? ea : eb;
        }
      } else {
        e = ea ?? eb;
      }
      // Einstellungen: Felder, die dem Gewinner fehlen, vom anderen Stand übernehmen.
      if (k == sharedSettingsKey && ea != null && eb != null && e != null) {
        final other = identical(e, ea) ? eb : ea;
        e = SyncEntity(e.updatedAt, {...other.data, ...e.data});
      }
      final ta = a.tombstones[k], tb = b.tombstones[k];
      final t = ta == null ? tb : (tb == null ? ta : (ta > tb ? ta : tb));
      if (t != null && (e == null || t > e.updatedAt)) {
        if (cutoff == null || t >= cutoff) tombstones[k] = t;
      } else if (e != null) {
        entities[k] = e;
      }
    }
    return SyncSnapshot(entities: entities, tombstones: tombstones);
  }

  /// Überträgt einen Stand auf die App-Daten. Gerätebezogene Einstellungen bleiben erhalten.
  AppData apply(AppData local, SyncSnapshot s) {
    List<T> of<T>(String kind, T Function(Map<String, dynamic>) parse) => [
          for (final e in s.entities.entries)
            if (e.key.startsWith('$kind:')) parse(Map<String, dynamic>.from(e.value.data)),
        ];
    final catches = of('catch', CatchEntry.fromJson)..sort((a, b) => b.time.compareTo(a.time));
    final spots = of('spot', Spot.fromJson)..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final sessions = of('session', FishingSession.fromJson)..sort((a, b) => b.start.compareTo(a.start));
    final shared = s.entities[sharedSettingsKey]?.data;
    var settings = local.settings;
    if (shared != null) {
      settings = AppSettings(
        homeStateCode: shared['homeStateCode'] as String? ?? settings.homeStateCode,
        onboardingDone: settings.onboardingDone,
        disclaimerAccepted: settings.disclaimerAccepted,
        useLocation: settings.useLocation,
        favoriteSpecies: [
          for (final f in (shared['favoriteSpecies'] as List? ?? settings.favoriteSpecies)) f as String,
        ],
        seasonReminders: settings.seasonReminders,
        anglerName: shared['anglerName'] as String? ?? settings.anglerName,
        cloudSync: settings.cloudSync,
        syncHintShown: settings.syncHintShown,
      );
    }
    return local.copyWith(
      catches: catches,
      spots: spots,
      documents: of('document', LicenseDocument.fromJson),
      sessions: sessions,
      settings: settings,
    );
  }

  /// Merkt sich den abgeglichenen Stand für den nächsten [describe].
  SyncLedger ledgerFor(SyncSnapshot s) => SyncLedger(
        entries: {
          for (final e in s.entities.entries) e.key: LedgerEntry(fingerprint(e.value.data), e.value.updatedAt),
        },
        tombstones: {...s.tombstones},
      );

  /// Alle Fotos (relative Verweise `photos/…`), die ein Stand braucht.
  static Set<String> photoNames(SyncSnapshot s) {
    final names = <String>{};
    void add(Object? ref) {
      if (ref is! String) return;
      final n = normalizePhotoRef(ref);
      if (!isStoredPhoto(n)) return;
      final name = n.substring(photoFolder.length + 1);
      if (isSafePhotoName(name)) names.add(name);
    }

    for (final e in s.entities.entries) {
      if (e.key.startsWith('catch:')) {
        for (final p in (e.value.data['photos'] as List? ?? const [])) {
          add(p);
        }
      } else if (e.key.startsWith('document:')) {
        add(e.value.data['photoPath']);
      }
    }
    return names;
  }

  /// Ein vollständiger Abgleich: lokal beschreiben, mit dem entfernten Stand zusammenführen.
  SyncResult reconcile({
    required AppData local,
    required SyncLedger ledger,
    required SyncSnapshot? remote,
    required DateTime now,
  }) {
    final mine = describe(local, ledger, now);
    final merged = remote == null ? mine : merge(mine, remote, now: now);
    final data = apply(local, merged);
    return SyncResult(
      data: data,
      snapshot: merged,
      ledger: ledgerFor(merged),
      localChanged: jsonEncode(entitiesOf(data)) != jsonEncode(entitiesOf(local)),
      remoteChanged: remote == null || remote.digest != merged.digest,
    );
  }
}

class SyncEntity {
  const SyncEntity(this.updatedAt, this.data);

  /// Millisekunden seit 1970 (UTC).
  final int updatedAt;
  final Map<String, dynamic> data;
}

class SyncSnapshot {
  const SyncSnapshot({this.entities = const {}, this.tombstones = const {}});

  static const schemaVersion = 1;

  final Map<String, SyncEntity> entities;
  final Map<String, int> tombstones;

  /// Kurzer Fingerabdruck des ganzen Stands, um unnötiges Hochladen zu vermeiden.
  String get digest => SyncEngine.fingerprint({
        'e': {for (final e in entities.entries) e.key: '${e.value.updatedAt}:${SyncEngine.fingerprint(e.value.data)}'},
        't': tombstones,
      });

  Map<String, dynamic> toJson() => {
        'schemaVersion': schemaVersion,
        'entities': {
          for (final e in entities.entries) e.key: {'u': e.value.updatedAt, 'd': e.value.data},
        },
        'tombstones': tombstones,
      };

  String encode() => jsonEncode(toJson());

  factory SyncSnapshot.fromJson(Map<String, dynamic> j) {
    final v = (j['schemaVersion'] as num?)?.toInt() ?? 1;
    if (v > schemaVersion) {
      throw const FormatException('Dieser Stand stammt aus einer neueren App-Version. Bitte Fangfuchs aktualisieren.');
    }
    return SyncSnapshot(
      entities: {
        for (final e in (j['entities'] as Map? ?? const {}).entries)
          e.key as String: SyncEntity(
            ((e.value as Map)['u'] as num).toInt(),
            Map<String, dynamic>.from((e.value as Map)['d'] as Map),
          ),
      },
      tombstones: {
        for (final e in (j['tombstones'] as Map? ?? const {}).entries) e.key as String: (e.value as num).toInt(),
      },
    );
  }

  static SyncSnapshot decode(String s) => SyncSnapshot.fromJson(Map<String, dynamic>.from(jsonDecode(s) as Map));
}

class LedgerEntry {
  const LedgerEntry(this.fingerprint, this.updatedAt);
  final String fingerprint;
  final int updatedAt;
}

/// Stand des letzten Abgleichs auf diesem Gerät.
class SyncLedger {
  const SyncLedger({this.entries = const {}, this.tombstones = const {}, this.lastSync});

  final Map<String, LedgerEntry> entries;
  final Map<String, int> tombstones;
  final DateTime? lastSync;

  SyncLedger withLastSync(DateTime t) => SyncLedger(entries: entries, tombstones: tombstones, lastSync: t);

  Map<String, dynamic> toJson() => {
        'entries': {for (final e in entries.entries) e.key: [e.value.fingerprint, e.value.updatedAt]},
        'tombstones': tombstones,
        if (lastSync != null) 'lastSync': lastSync!.toIso8601String(),
      };

  factory SyncLedger.fromJson(Map<String, dynamic> j) => SyncLedger(
        entries: {
          for (final e in (j['entries'] as Map? ?? const {}).entries)
            e.key as String: LedgerEntry((e.value as List)[0] as String, ((e.value as List)[1] as num).toInt()),
        },
        tombstones: {
          for (final e in (j['tombstones'] as Map? ?? const {}).entries) e.key as String: (e.value as num).toInt(),
        },
        lastSync: j['lastSync'] == null ? null : DateTime.parse(j['lastSync'] as String),
      );
}

class SyncResult {
  const SyncResult({
    required this.data,
    required this.snapshot,
    required this.ledger,
    required this.localChanged,
    required this.remoteChanged,
  });

  /// Zusammengeführte App-Daten für dieses Gerät.
  final AppData data;

  /// Zusammengeführter Stand für die Cloud bzw. das andere Gerät.
  final SyncSnapshot snapshot;
  final SyncLedger ledger;
  final bool localChanged;
  final bool remoteChanged;
}
