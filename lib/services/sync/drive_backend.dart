import 'dart:convert';
import 'dart:io';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import 'sync_backend.dart';

/// Abgleich über den versteckten App-Ordner („appDataFolder“) im Google Drive
/// des Nutzers. Andere Apps und der Nutzer selbst sehen ihn nicht in Drive,
/// er zählt aber zum Drive-Speicher des Nutzers.
///
/// Voraussetzungen (siehe docs/SYNC.md): Drive API im Google-Cloud-Projekt
/// aktiv, OAuth-Client für Android (de.fangfuchs + SHA-1) und ein Web-Client,
/// dessen ID als `--dart-define=GOOGLE_SERVER_CLIENT_ID=…` übergeben wird.
class DriveBackend extends SyncBackend {
  DriveBackend({http.Client? client, GoogleSignIn? signIn})
      : _http = client ?? http.Client(),
        _signIn = signIn ?? GoogleSignIn.instance;

  static const serverClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
  static const scopes = ['https://www.googleapis.com/auth/drive.appdata'];
  static const _api = 'https://www.googleapis.com/drive/v3/files';
  static const _upload = 'https://www.googleapis.com/upload/drive/v3/files';
  static const _snapshotName = 'fangfuchs-snapshot.json';

  final http.Client _http;
  final GoogleSignIn _signIn;
  GoogleSignInAccount? _account;
  String? _token;
  Future<void>? _init;

  /// Drive-Version des zuletzt gelesenen Stands, um Konflikte zu erkennen.
  String? _snapshotId;
  String? _snapshotVersion;

  @override
  String get label => 'Google Drive';

  Future<void> _ensureInit() =>
      _init ??= _signIn.initialize(serverClientId: serverClientId.isEmpty ? null : serverClientId);

  @override
  Future<SyncAvailability> availability() async {
    if (serverClientId.isEmpty) return SyncAvailability.unsupported;
    try {
      await _ensureInit();
      _account ??= await _signIn.attemptLightweightAuthentication();
      if (_account == null) return SyncAvailability.signInRequired;
      final auth = await _account!.authorizationClient.authorizationForScopes(scopes);
      if (auth == null) return SyncAvailability.signInRequired;
      _token = auth.accessToken;
      return SyncAvailability.available;
    } on SocketException {
      return SyncAvailability.temporarilyUnavailable;
    } catch (_) {
      return SyncAvailability.signInRequired;
    }
  }

  /// Anmeldung und Freigabe für den App-Ordner. Nur auf Knopfdruck aufrufen.
  @override
  Future<void> connect() async {
    await _ensureInit();
    try {
      _account = await _signIn.authenticate(scopeHint: scopes);
      final auth = await _account!.authorizationClient.authorizeScopes(scopes);
      _token = auth.accessToken;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) throw const SyncException('Anmeldung abgebrochen.');
      throw SyncException('Google-Anmeldung fehlgeschlagen: ${e.description ?? e.code.name}');
    }
  }

  @override
  Future<void> disconnect() async {
    await _ensureInit();
    await _signIn.disconnect();
    _account = null;
    _token = null;
  }

  Future<Map<String, String>> _headers() async {
    if (_token == null) {
      final a = await availability();
      if (a != SyncAvailability.available) throw SyncException(a.message);
    }
    return {'Authorization': 'Bearer $_token'};
  }

  /// Führt eine Anfrage aus und holt bei abgelaufenem Token einmal ein neues.
  Future<http.Response> _send(Future<http.Response> Function(Map<String, String> headers) request) async {
    var res = await request(await _headers());
    if (res.statusCode == 401) {
      _token = null;
      res = await request(await _headers());
    }
    if (res.statusCode == 403 && res.body.contains('storageQuotaExceeded')) {
      throw const SyncException('Dein Google-Drive-Speicher ist voll.');
    }
    if (res.statusCode >= 400 && res.statusCode != 404) {
      throw SyncException('Google Drive antwortet mit Fehler ${res.statusCode}.');
    }
    return res;
  }

  Future<List<Map<String, dynamic>>> _list(String query, {String fields = 'id,name,version'}) async {
    final out = <Map<String, dynamic>>[];
    String? page;
    do {
      final uri = Uri.parse(_api).replace(queryParameters: {
        'spaces': 'appDataFolder',
        'q': query,
        'fields': 'nextPageToken,files($fields)',
        'pageSize': '1000',
        'pageToken': ?page,
      });
      final res = await _send((h) => _http.get(uri, headers: h));
      final j = jsonDecode(res.body) as Map<String, dynamic>;
      out.addAll([for (final f in (j['files'] as List? ?? const [])) Map<String, dynamic>.from(f as Map)]);
      page = j['nextPageToken'] as String?;
    } while (page != null);
    return out;
  }

  static String _q(String s) => s.replaceAll('\\', '\\\\').replaceAll("'", "\\'");

  Future<Map<String, dynamic>?> _find(String name) async =>
      (await _list("name = '${_q(name)}' and trashed = false")).firstOrNull;

  @override
  Future<String?> fetchSnapshot() async {
    final f = await _find(_snapshotName);
    _snapshotId = f?['id'] as String?;
    _snapshotVersion = f?['version'] as String?;
    if (_snapshotId == null) return null;
    final res = await _send((h) => _http.get(Uri.parse('$_api/$_snapshotId?alt=media'), headers: h));
    return res.statusCode == 404 ? null : utf8.decode(res.bodyBytes);
  }

  @override
  Future<bool> saveSnapshot(String payload) async {
    // Drive kennt kein bedingtes Speichern. Kurz vor dem Schreiben prüfen,
    // ob ein anderes Gerät den Stand seit dem Lesen geändert hat.
    final current = await _find(_snapshotName);
    if (current?['id'] != _snapshotId || current?['version'] != _snapshotVersion) return false;
    final bytes = utf8.encode(payload);
    final http.Response res;
    if (_snapshotId == null) {
      res = await _create(_snapshotName, bytes, 'application/json');
    } else {
      res = await _send((h) => _http.patch(
            Uri.parse('$_upload/$_snapshotId?uploadType=media&fields=id,version'),
            headers: {...h, 'Content-Type': 'application/json'},
            body: bytes,
          ));
    }
    final j = jsonDecode(res.body) as Map<String, dynamic>;
    _snapshotId = j['id'] as String?;
    _snapshotVersion = j['version'] as String?;
    return true;
  }

  Future<http.Response> _create(String name, List<int> bytes, String mime) {
    const boundary = 'fangfuchs-boundary-7b2c';
    final meta = jsonEncode({'name': name, 'parents': ['appDataFolder']});
    final body = <int>[
      ...utf8.encode('--$boundary\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n$meta\r\n'),
      ...utf8.encode('--$boundary\r\nContent-Type: $mime\r\n\r\n'),
      ...bytes,
      ...utf8.encode('\r\n--$boundary--'),
    ];
    return _send((h) => _http.post(
          Uri.parse('$_upload?uploadType=multipart&fields=id,version'),
          headers: {...h, 'Content-Type': 'multipart/related; boundary=$boundary'},
          body: body,
        ));
  }

  Future<Map<String, String>> _photoIds() async => {
        for (final f in await _list("name contains 'photo_' and trashed = false", fields: 'id,name'))
          (f['name'] as String).substring('photo_'.length): f['id'] as String,
      };

  @override
  Future<Set<String>> existingPhotos(Set<String> names) async {
    if (names.isEmpty) return {};
    final ids = await _photoIds();
    return names.where(ids.containsKey).toSet();
  }

  @override
  Future<void> uploadPhoto(String name, String path) async {
    final bytes = await File(path).readAsBytes();
    await _create('photo_$name', bytes, 'image/jpeg');
  }

  @override
  Future<bool> downloadPhoto(String name, String path) async {
    final f = await _find('photo_$name');
    if (f == null) return false;
    final res = await _send((h) => _http.get(Uri.parse('$_api/${f['id']}?alt=media'), headers: h));
    if (res.statusCode == 404) return false;
    await File(path).writeAsBytes(res.bodyBytes, flush: true);
    return true;
  }

  @override
  Future<void> deleteAll() async {
    for (final f in await _list('trashed = false', fields: 'id')) {
      await _send((h) => _http.delete(Uri.parse('$_api/${f['id']}'), headers: h));
    }
    _snapshotId = null;
    _snapshotVersion = null;
  }
}
