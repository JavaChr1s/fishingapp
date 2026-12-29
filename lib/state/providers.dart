import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../core/app_info.dart';
import '../data/bite_profiles.dart';
import '../data/species_catalog.dart';
import '../models/app_data.dart';
import '../models/catch_entry.dart';
import '../models/federal_state.dart';
import '../models/fishing_session.dart';
import '../models/license_document.dart';
import '../models/regulation.dart';
import '../models/spot.dart';
import '../models/weather.dart';
import '../services/bite_forecast.dart';
import '../services/fish_recognition.dart';
import '../services/location_service.dart';
import '../services/notification_service.dart';
import '../services/pond_service.dart';
import '../services/premium_service.dart';
import '../services/regulation_repository.dart';
import '../services/review_access.dart';
import '../services/storage.dart';
import '../services/weather_service.dart';

const _uuid = Uuid();
String newId() => _uuid.v4();

/// Uhr, in Tests überschreibbar.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

// ------------------------------------------------------------------ Speicher & Daten

final appRepositoryProvider = Provider<AppRepository>((ref) => AppRepository(createDefaultStore()));

final appDataProvider = AsyncNotifierProvider<AppDataNotifier, AppData>(AppDataNotifier.new);

class AppDataNotifier extends AsyncNotifier<AppData> {
  @override
  Future<AppData> build() => ref.read(appRepositoryProvider).load();

  AppData get _data => state.value ?? const AppData();

  Future<void> _commit(AppData next) async {
    state = AsyncData(next);
    await ref.read(appRepositoryProvider).save(next);
  }

  Future<void> upsertCatch(CatchEntry c) async {
    final list = [..._data.catches];
    final i = list.indexWhere((e) => e.id == c.id);
    if (i >= 0) {
      list[i] = c;
    } else {
      list.add(c);
    }
    list.sort((a, b) => b.time.compareTo(a.time));
    await _commit(_data.copyWith(catches: list));
  }

  Future<void> deleteCatch(String id) =>
      _commit(_data.copyWith(catches: _data.catches.where((c) => c.id != id).toList()));

  Future<void> upsertSpot(Spot s) async {
    final list = [..._data.spots];
    final i = list.indexWhere((e) => e.id == s.id);
    if (i >= 0) {
      list[i] = s;
    } else {
      list.add(s);
    }
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    await _commit(_data.copyWith(spots: list));
  }

  Future<void> deleteSpot(String id) => _commit(_data.copyWith(
        spots: _data.spots.where((s) => s.id != id).toList(),
        catches: [for (final c in _data.catches) c.spotId == id ? c.copyWith(clearSpot: true) : c],
        sessions: [for (final s in _data.sessions) s.spotId == id ? s.copyWith(clearSpot: true) : s],
      ));

  Future<void> upsertDocument(LicenseDocument d) async {
    final list = [..._data.documents];
    final i = list.indexWhere((e) => e.id == d.id);
    if (i >= 0) {
      list[i] = d;
    } else {
      list.add(d);
    }
    await _commit(_data.copyWith(documents: list));
  }

  Future<void> deleteDocument(String id) =>
      _commit(_data.copyWith(documents: _data.documents.where((d) => d.id != id).toList()));

  Future<void> upsertSession(FishingSession s) async {
    final list = [..._data.sessions];
    final i = list.indexWhere((e) => e.id == s.id);
    if (i >= 0) {
      list[i] = s;
    } else {
      list.add(s);
    }
    list.sort((a, b) => b.start.compareTo(a.start));
    await _commit(_data.copyWith(sessions: list));
  }

  Future<void> deleteSession(String id) =>
      _commit(_data.copyWith(sessions: _data.sessions.where((s) => s.id != id).toList()));

  Future<void> updateSettings(AppSettings Function(AppSettings) change) =>
      _commit(_data.copyWith(settings: change(_data.settings)));

  Future<void> replaceAll(AppData data) => _commit(data);
}

final settingsProvider = Provider<AppSettings>((ref) => ref.watch(appDataProvider).value?.settings ?? const AppSettings());

final catchesProvider = Provider<List<CatchEntry>>((ref) => ref.watch(appDataProvider).value?.catches ?? const []);

final spotsProvider = Provider<List<Spot>>((ref) => ref.watch(appDataProvider).value?.spots ?? const []);

final spotMapProvider = Provider<Map<String, Spot>>((ref) => {for (final s in ref.watch(spotsProvider)) s.id: s});

final sessionsProvider =
    Provider<List<FishingSession>>((ref) => ref.watch(appDataProvider).value?.sessions ?? const []);

/// Der laufende Angeltag, falls einer gestartet ist.
final runningSessionProvider =
    Provider<FishingSession?>((ref) => ref.watch(sessionsProvider).where((s) => s.isRunning).firstOrNull);

final documentsProvider =
    Provider<List<LicenseDocument>>((ref) => ref.watch(appDataProvider).value?.documents ?? const []);

final homeStateProvider = Provider<FederalState?>((ref) => FederalState.fromCode(ref.watch(settingsProvider).homeStateCode));

// ------------------------------------------------------------------ Regeln

final regulationRepositoryProvider = Provider<RegulationRepository>((ref) => RegulationRepository());

final regulationProvider = FutureProvider.family<StateRegulation, FederalState>(
  (ref, state) => ref.watch(regulationRepositoryProvider).load(state),
);

/// Alle 16 Landesregelungen, z. B. für den Bundesländer-Vergleich einer Art.
final allRegulationsProvider = FutureProvider<List<StateRegulation>>((ref) async {
  final repo = ref.watch(regulationRepositoryProvider);
  return Future.wait([for (final s in FederalState.values) repo.load(s)]);
});

// ------------------------------------------------------------------ Pro

final premiumBackendProvider = Provider<PremiumBackend>((ref) {
  final backend = createDefaultPremiumBackend();
  ref.onDispose(backend.dispose);
  return backend;
});

final premiumProvider = NotifierProvider<PremiumNotifier, PremiumState>(PremiumNotifier.new);

class PremiumNotifier extends Notifier<PremiumState> {
  StreamSubscription<PremiumState>? _sub;

  /// Prüfer-Zugang (nur Android, siehe [ReviewAccess]): schaltet Pro ohne Kauf frei.
  bool _reviewAccess = false;

  PremiumState _apply(PremiumState s) => _reviewAccess && !s.isPro ? s.copyWith(isPro: true) : s;

  @override
  PremiumState build() {
    final backend = ref.watch(premiumBackendProvider);
    _sub?.cancel();
    _sub = backend.updates.listen((s) => state = _apply(s));
    ref.onDispose(() => _sub?.cancel());
    unawaited(backend.init());
    unawaited(ReviewAccess.isUnlocked().then((on) {
      if (!on || !ref.mounted) return;
      _reviewAccess = true;
      state = _apply(state);
    }));
    return backend.state;
  }

  /// Löst einen Prüfer-Code ein. Gibt zurück, ob er gültig war.
  Future<bool> redeemReviewCode(String code) async {
    if (!ReviewAccess.offered || !await ReviewAccess.redeem(code)) return false;
    _reviewAccess = true;
    state = _apply(state);
    return true;
  }

  Future<void> buy(String productId) => ref.read(premiumBackendProvider).buy(productId);
  Future<void> restore() => ref.read(premiumBackendProvider).restore();
  Future<void> refresh() => ref.read(premiumBackendProvider).refresh();
  Future<void> redeemCode() => ref.read(premiumBackendProvider).redeemCode();
}

final isProProvider = Provider<bool>((ref) => ref.watch(premiumProvider).isPro);

bool hasFeature(WidgetRef ref, ProFeature f) => ref.watch(isProProvider);

// ------------------------------------------------------------------ Standort

final locationServiceProvider = Provider<LocationService>((ref) => LocationService());

final locationProvider = AsyncNotifierProvider<LocationNotifier, LocationResult?>(LocationNotifier.new);

/// Aktuelle GPS-Position. Wird beim Start gemessen, danach regelmäßig im Vordergrund
/// (siehe AppShell), beim Zurückkehren in die App und vor Teichsuche, Fang und Angeltag erneuert.
/// Während einer neuen Messung bleibt die alte Position stehen, damit Wetter und Regeln nicht
/// kurz auf die Landeshauptstadt springen.
class LocationNotifier extends AsyncNotifier<LocationResult?> {
  /// So alt darf eine Position für Wetter und Regeln höchstens werden.
  static const maxAge = Duration(minutes: 5);

  DateTime? _measuredAt;
  Future<LocationResult?>? _running;

  @override
  Future<LocationResult?> build() async {
    final enabled = ref.watch(settingsProvider.select((s) => s.useLocation));
    if (!enabled) {
      _measuredAt = null;
      return null;
    }
    return _measure();
  }

  /// Zeitpunkt der letzten erfolgreichen Messung.
  DateTime? get measuredAt => _measuredAt;

  /// Misst nur einmal gleichzeitig, auch wenn mehrere Stellen zugleich fragen.
  Future<LocationResult?> _measure() {
    return _running ??= () async {
      try {
        final r = await ref.read(locationServiceProvider).locate();
        if (r != null) _measuredAt = DateTime.now();
        return r;
      } finally {
        _running = null;
      }
    }();
  }

  /// Neue Messung (Tipp auf den Standort, Ziehen zum Aktualisieren).
  /// Gibt die neue Position zurück, oder null, wenn keine gemessen werden konnte.
  /// Dann bleibt die bisherige Position im Zustand erhalten.
  Future<LocationResult?> refresh() async {
    final locating = ref.read(locatingProvider.notifier);
    locating.set(true);
    try {
      final r = await _measure();
      if (r != null) state = AsyncData(r);
      return r;
    } finally {
      locating.set(false);
    }
  }

  /// Position, die höchstens [maxAge] alt ist; misst sonst neu. Null, wenn der Standort
  /// in den Einstellungen aus ist oder kein GPS verfügbar ist.
  Future<LocationResult?> fresh({Duration maxAge = maxAge}) async {
    if (!ref.read(settingsProvider).useLocation) return null;
    final at = _measuredAt;
    final current = state.value;
    if (current != null && at != null && DateTime.now().difference(at) < maxAge) return current;
    return refresh();
  }
}

/// Läuft gerade eine GPS-Messung (für die Ladeanzeige)?
final locatingProvider = NotifierProvider<LocatingNotifier, bool>(LocatingNotifier.new);

class LocatingNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

/// Position für Wetter und Mondzeiten: GPS oder Hauptstadt des Heimat-Bundeslands.
final effectivePointProvider = Provider<GeoPoint>((ref) {
  final loc = ref.watch(locationProvider).value;
  if (loc != null) return loc.point;
  final home = ref.watch(homeStateProvider) ?? FederalState.nw;
  return stateCapitals[home]!;
});

/// Bundesland, dessen Regeln aktuell gelten. Free: Heimat-Bundesland, Pro: GPS-Erkennung.
final activeStateProvider = Provider<FederalState?>((ref) {
  final home = ref.watch(homeStateProvider);
  if (ref.watch(isProProvider)) {
    final detected = ref.watch(locationProvider).value?.state;
    if (detected != null) return detected;
  }
  return home;
});

/// Bundesland, das per GPS erkannt wurde, aber vom Heimat-Bundesland abweicht.
final otherDetectedStateProvider = Provider<FederalState?>((ref) {
  final detected = ref.watch(locationProvider).value?.state;
  final home = ref.watch(homeStateProvider);
  return detected != null && detected != home ? detected : null;
});

// ------------------------------------------------------------------ Wetter & Prognose

final weatherServiceProvider = Provider<WeatherService>((ref) => WeatherService());

final weatherForecastProvider = FutureProvider<WeatherForecast?>((ref) async {
  final p = ref.watch(effectivePointProvider);
  try {
    return await ref.watch(weatherServiceProvider).hourly(p.latitude, p.longitude);
  } catch (_) {
    return null; // offline: Prognose ohne Wetter
  }
});

final currentWeatherProvider = Provider<WeatherSnapshot?>((ref) {
  final f = ref.watch(weatherForecastProvider).value;
  return f?.at(ref.watch(clockProvider)());
});

final biteForecastProvider = Provider.family<BiteForecast, DateTime>((ref, day) {
  final p = ref.watch(effectivePointProvider);
  final weather = ref.watch(weatherForecastProvider).value;
  return const BiteForecaster().forecast(day, p.latitude, p.longitude, weather: weather);
});

/// Beißprognose für eine Art (Pro). Bezieht eigene Fangzeiten dieser Art ein.
/// Ohne Profil für die Art fällt sie auf die allgemeine Prognose zurück.
final speciesBiteForecastProvider = Provider.family<BiteForecast, (DateTime, String)>((ref, key) {
  final (day, speciesId) = key;
  final profile = biteProfileFor(speciesId);
  if (profile == null) return ref.watch(biteForecastProvider(day));
  final p = ref.watch(effectivePointProvider);
  final weather = ref.watch(weatherForecastProvider).value;
  final peaks = personalPeakHours(
      ref.watch(catchesProvider).where((c) => c.speciesId == speciesId).map((c) => c.time));
  return const BiteForecaster().forecast(day, p.latitude, p.longitude,
      weather: weather, species: findSpecies(speciesId), profile: profile, personalPeakHours: peaks);
});

// ------------------------------------------------------------------ Fischerkennung

final fishRecognizerProvider = Provider<FishRecognizer>((ref) => AppleFishRecognizer());

/// Ob die Fischerkennung auf diesem Gerät läuft (iOS 27 + Apple Intelligence).
final fishRecognitionStatusProvider =
    FutureProvider<FishRecognitionStatus>((ref) => ref.watch(fishRecognizerProvider).status());

// ------------------------------------------------------------------ Erinnerungen

final notificationServiceProvider = Provider<NotificationService>((ref) => NotificationService());

/// Plant Erinnerungen neu, wenn sich Dokumente, Lieblingsarten oder das Bundesland ändern.
final reminderSyncProvider = FutureProvider<int>((ref) async {
  final settings = ref.watch(settingsProvider);
  final docs = ref.watch(isProProvider) ? ref.watch(documentsProvider) : const <LicenseDocument>[];
  final home = ref.watch(homeStateProvider);
  StateRegulation? reg;
  if (home != null && settings.seasonReminders) reg = await ref.watch(regulationProvider(home).future);
  final planned = const ReminderPlanner().plan(
    now: ref.read(clockProvider)(),
    documents: docs,
    regulation: reg,
    favoriteSpecies: settings.favoriteSpecies,
  );
  await ref.read(notificationServiceProvider).reschedule(planned);
  return planned.length;
});

// ------------------------------------------------------------------ Forellenhöfe

final pondServiceProvider = Provider<PondService>((ref) => PondService());
