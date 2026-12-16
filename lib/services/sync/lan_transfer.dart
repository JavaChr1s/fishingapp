import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../../models/photo_ref.dart';
import 'sync_engine.dart';
import 'sync_service.dart';

/// Abgleich zweier Geräte im selben WLAN, ohne Cloud.
///
/// Gerät A „bietet an“: Es startet einen kleinen Server und zeigt einen
/// QR-Code mit Adresse und Einmal-Schlüssel. Gerät B scannt ihn, schickt
/// seinen Stand, A führt zusammen und antwortet mit dem gemeinsamen Stand.
/// Danach tauschen beide fehlende Fotos aus. Ohne den Schlüssel aus dem
/// QR-Code nimmt A nichts an; der Server läuft nur, solange der Code angezeigt wird.
class LanInvite {
  const LanInvite(this.host, this.port, this.token);
  final String host;
  final int port;
  final String token;

  static const scheme = 'fangfuchs';

  String encode() => Uri(scheme: scheme, host: 'sync', queryParameters: {'h': host, 'p': '$port', 'k': token}).toString();

  static LanInvite? tryParse(String text) {
    final uri = Uri.tryParse(text.trim());
    if (uri == null || uri.scheme != scheme || uri.host != 'sync') return null;
    final h = uri.queryParameters['h'], p = int.tryParse(uri.queryParameters['p'] ?? ''), k = uri.queryParameters['k'];
    if (h == null || p == null || k == null || k.length < 16) return null;
    // Nur Adressen im eigenen Netz, damit ein fremder QR-Code die Daten nicht ins Internet schickt.
    if (!isPrivateIPv4(h)) return null;
    return LanInvite(h, p, k);
  }
}

bool isPrivateIPv4(String ip) {
  final parts = ip.split('.').map(int.tryParse).toList();
  if (parts.length != 4 || parts.any((p) => p == null || p < 0 || p > 255)) return false;
  final a = parts[0]!, b = parts[1]!;
  return a == 10 || (a == 172 && b >= 16 && b <= 31) || (a == 192 && b == 168);
}

class LanResult {
  const LanResult({required this.photosIn, required this.photosOut, required this.entries});
  final int photosIn;
  final int photosOut;

  /// Einträge im gemeinsamen Stand.
  final int entries;
}

/// Gerät, das den QR-Code zeigt.
class LanHost {
  LanHost(this.local, {this.photos = const PhotoFiles(), DateTime Function()? clock}) : clock = clock ?? DateTime.now;

  final LocalSyncState local;
  final PhotoFiles photos;
  final DateTime Function() clock;
  static const _engine = SyncEngine();

  HttpServer? _server;
  late final String _token = _randomToken();
  final _done = Completer<LanResult>();
  Set<String> _expectedPhotos = {};
  int _photosIn = 0, _photosOut = 0, _entries = 0;

  /// Abgeschlossen, sobald das andere Gerät fertig ist.
  Future<LanResult> get done => _done.future;

  static String _randomToken() {
    final r = Random.secure();
    return base64Url.encode(List<int>.generate(18, (_) => r.nextInt(256))).replaceAll('=', '');
  }

  /// Startet den Server und liefert die Einladung für den QR-Code.
  Future<LanInvite> start({String? hostOverride}) async {
    final ip = hostOverride ?? await localIPv4();
    if (ip == null) throw const LanException('Kein WLAN gefunden. Beide Geräte müssen im selben WLAN sein.');
    final server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    _server = server;
    server.listen(_handle, onError: (_) {});
    return LanInvite(ip, server.port, _token);
  }

  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
  }

  Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    try {
      if (req.headers.value('x-fangfuchs-token') != _token) {
        res.statusCode = HttpStatus.forbidden;
        return;
      }
      final path = req.uri.pathSegments;
      if (req.method == 'POST' && path.length == 1 && path[0] == 'sync') {
        final body = jsonDecode(await utf8.decodeStream(req)) as Map<String, dynamic>;
        final remote = SyncSnapshot.fromJson(Map<String, dynamic>.from(body['snapshot'] as Map));
        final before = local.read();
        final ledger = await local.loadLedger();
        final now = clock();
        final r = _engine.reconcile(local: before, ledger: ledger, remote: remote, now: now);
        if (r.localChanged && !await local.write(before, r.data)) {
          res.statusCode = HttpStatus.conflict;
          return;
        }
        await local.saveLedger(r.ledger.withLastSync(now));
        final needed = SyncEngine.photoNames(r.snapshot);
        final have = <String>{};
        for (final n in needed) {
          if (await photos.existing(n) != null) have.add(n);
        }
        _expectedPhotos = needed.difference(have);
        _entries = r.snapshot.entities.length;
        res.headers.contentType = ContentType.json;
        res.write(jsonEncode({'snapshot': r.snapshot.toJson(), 'hostPhotos': have.toList()}));
      } else if (path.length == 2 && path[0] == 'photo' && isSafePhotoName(path[1])) {
        final name = path[1];
        if (req.method == 'GET') {
          final p = await photos.existing(name);
          if (p == null) {
            res.statusCode = HttpStatus.notFound;
            return;
          }
          res.headers.contentType = ContentType('image', 'jpeg');
          await res.addStream(File(p).openRead());
          _photosOut++;
        } else if (req.method == 'PUT' && _expectedPhotos.contains(name)) {
          final target = File(await photos.target(name));
          final sink = target.openWrite();
          await sink.addStream(req);
          await sink.close();
          _expectedPhotos.remove(name);
          _photosIn++;
        } else {
          res.statusCode = HttpStatus.badRequest;
        }
      } else if (req.method == 'POST' && path.length == 1 && path[0] == 'done') {
        if (!_done.isCompleted) _done.complete(LanResult(photosIn: _photosIn, photosOut: _photosOut, entries: _entries));
        unawaited(Future<void>.delayed(const Duration(milliseconds: 300), stop));
      } else {
        res.statusCode = HttpStatus.notFound;
      }
    } catch (e) {
      res.statusCode = HttpStatus.internalServerError;
      res.write('$e');
    } finally {
      await res.close();
    }
  }
}

/// Gerät, das den QR-Code scannt.
class LanClient {
  LanClient(this.local, {this.photos = const PhotoFiles(), http.Client? client, DateTime Function()? clock})
      : _http = client ?? http.Client(),
        clock = clock ?? DateTime.now;

  final LocalSyncState local;
  final PhotoFiles photos;
  final http.Client _http;
  final DateTime Function() clock;
  static const _engine = SyncEngine();

  Future<LanResult> run(LanInvite invite) async {
    Uri u(String path) => Uri(scheme: 'http', host: invite.host, port: invite.port, path: path);
    final headers = {'x-fangfuchs-token': invite.token};
    const timeout = Duration(seconds: 20);

    final before = local.read();
    final ledger = await local.loadLedger();
    final mine = _engine.describe(before, ledger, clock());
    final http.Response res;
    try {
      res = await _http
          .post(u('/sync'), headers: {...headers, 'content-type': 'application/json'}, body: jsonEncode({'snapshot': mine.toJson()}))
          .timeout(timeout);
    } on Exception {
      throw const LanException('Das andere Gerät ist nicht erreichbar. Sind beide im selben WLAN?');
    }
    if (res.statusCode == HttpStatus.forbidden) throw const LanException('Der QR-Code ist abgelaufen. Bitte neu anzeigen lassen.');
    if (res.statusCode == HttpStatus.conflict) throw const LanException('Auf dem anderen Gerät wurde gerade etwas geändert. Bitte noch einmal scannen.');
    if (res.statusCode != 200) throw LanException('Übertragung fehlgeschlagen (${res.statusCode}).');
    final body = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final merged = SyncSnapshot.fromJson(Map<String, dynamic>.from(body['snapshot'] as Map));
    final hostPhotos = {...(body['hostPhotos'] as List? ?? const []).whereType<String>()};

    // Der gemeinsame Stand enthält schon alles von hier, also direkt übernehmen.
    final now = clock();
    final r = _engine.reconcile(local: before, ledger: ledger, remote: merged, now: now);
    if (r.localChanged && !await local.write(before, r.data)) {
      throw const LanException('Auf diesem Gerät wurde gerade etwas geändert. Bitte noch einmal scannen.');
    }
    await local.saveLedger(r.ledger.withLastSync(now));

    var photosIn = 0, photosOut = 0;
    for (final name in SyncEngine.photoNames(merged)) {
      final path = await photos.existing(name);
      if (path == null && hostPhotos.contains(name)) {
        final p = await _http.get(u('/photo/$name'), headers: headers).timeout(timeout);
        if (p.statusCode == 200) {
          await File(await photos.target(name)).writeAsBytes(p.bodyBytes, flush: true);
          photosIn++;
        }
      } else if (path != null && !hostPhotos.contains(name)) {
        final p = await _http.put(u('/photo/$name'), headers: headers, body: await File(path).readAsBytes()).timeout(timeout);
        if (p.statusCode == 200) photosOut++;
      }
    }
    await _http.post(u('/done'), headers: headers).timeout(timeout);
    return LanResult(photosIn: photosIn, photosOut: photosOut, entries: merged.entities.length);
  }
}

class LanException implements Exception {
  const LanException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// IPv4-Adresse im WLAN (privater Adressbereich), WLAN-Schnittstellen bevorzugt.
Future<String?> localIPv4() async {
  final list = await NetworkInterface.list(type: InternetAddressType.IPv4);
  String? fallback;
  for (final i in list) {
    final wifi = i.name.startsWith('en0') || i.name.startsWith('wlan');
    for (final a in i.addresses) {
      if (!isPrivateIPv4(a.address)) continue;
      if (wifi) return a.address;
      fallback ??= a.address;
    }
  }
  return fallback;
}
