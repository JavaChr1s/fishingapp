import 'catch_entry.dart';
import 'fishing_session.dart';
import 'license_document.dart';
import 'spot.dart';

class AppSettings {
  const AppSettings({
    this.homeStateCode,
    this.onboardingDone = false,
    this.disclaimerAccepted = false,
    this.useLocation = true,
    this.favoriteSpecies = const ['hecht', 'zander', 'barsch'],
    this.seasonReminders = true,
    this.anglerName,
    this.cloudSync = false,
    this.syncHintShown = false,
  });

  final String? homeStateCode;
  final bool onboardingDone;
  final bool disclaimerAccepted;
  final bool useLocation;

  /// Arten, für die der Nutzer Schonzeit-Erinnerungen bekommt und die oben angezeigt werden.
  final List<String> favoriteSpecies;
  final bool seasonReminders;
  final String? anglerName;

  /// Abgleich über die eigene iCloud bzw. das eigene Google Drive. Gilt nur für dieses Gerät.
  final bool cloudSync;

  /// Hinweis auf den Sync wurde schon einmal gezeigt.
  final bool syncHintShown;

  AppSettings copyWith({
    String? homeStateCode,
    bool? onboardingDone,
    bool? disclaimerAccepted,
    bool? useLocation,
    List<String>? favoriteSpecies,
    bool? seasonReminders,
    String? anglerName,
    bool? cloudSync,
    bool? syncHintShown,
  }) =>
      AppSettings(
        homeStateCode: homeStateCode ?? this.homeStateCode,
        onboardingDone: onboardingDone ?? this.onboardingDone,
        disclaimerAccepted: disclaimerAccepted ?? this.disclaimerAccepted,
        useLocation: useLocation ?? this.useLocation,
        favoriteSpecies: favoriteSpecies ?? this.favoriteSpecies,
        seasonReminders: seasonReminders ?? this.seasonReminders,
        anglerName: anglerName ?? this.anglerName,
        cloudSync: cloudSync ?? this.cloudSync,
        syncHintShown: syncHintShown ?? this.syncHintShown,
      );

  Map<String, dynamic> toJson() => {
        if (homeStateCode != null) 'homeStateCode': homeStateCode,
        'onboardingDone': onboardingDone,
        'disclaimerAccepted': disclaimerAccepted,
        'useLocation': useLocation,
        'favoriteSpecies': favoriteSpecies,
        'seasonReminders': seasonReminders,
        if (anglerName != null) 'anglerName': anglerName,
        if (cloudSync) 'cloudSync': true,
        if (syncHintShown) 'syncHintShown': true,
      };

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
        homeStateCode: j['homeStateCode'] as String?,
        onboardingDone: j['onboardingDone'] as bool? ?? false,
        disclaimerAccepted: j['disclaimerAccepted'] as bool? ?? false,
        useLocation: j['useLocation'] as bool? ?? true,
        favoriteSpecies: [for (final s in (j['favoriteSpecies'] as List? ?? const [])) s as String],
        seasonReminders: j['seasonReminders'] as bool? ?? true,
        anglerName: j['anglerName'] as String?,
        cloudSync: j['cloudSync'] as bool? ?? false,
        syncHintShown: j['syncHintShown'] as bool? ?? false,
      );
}

/// Alle lokal gespeicherten Daten. Wird als eine JSON-Datei abgelegt.
class AppData {
  const AppData({
    this.catches = const [],
    this.spots = const [],
    this.documents = const [],
    this.sessions = const [],
    this.settings = const AppSettings(),
  });

  static const int schemaVersion = 1;

  final List<CatchEntry> catches;
  final List<Spot> spots;
  final List<LicenseDocument> documents;

  /// Angeltage, neueste zuerst.
  final List<FishingSession> sessions;
  final AppSettings settings;

  AppData copyWith({
    List<CatchEntry>? catches,
    List<Spot>? spots,
    List<LicenseDocument>? documents,
    List<FishingSession>? sessions,
    AppSettings? settings,
  }) =>
      AppData(
        catches: catches ?? this.catches,
        spots: spots ?? this.spots,
        documents: documents ?? this.documents,
        sessions: sessions ?? this.sessions,
        settings: settings ?? this.settings,
      );

  Map<String, dynamic> toJson() => {
        'schemaVersion': schemaVersion,
        'catches': [for (final c in catches) c.toJson()],
        'spots': [for (final s in spots) s.toJson()],
        'documents': [for (final d in documents) d.toJson()],
        if (sessions.isNotEmpty) 'sessions': [for (final s in sessions) s.toJson()],
        'settings': settings.toJson(),
      };

  factory AppData.fromJson(Map<String, dynamic> j) => AppData(
        catches: [
          for (final c in (j['catches'] as List? ?? const []))
            CatchEntry.fromJson(Map<String, dynamic>.from(c as Map)),
        ],
        spots: [
          for (final s in (j['spots'] as List? ?? const [])) Spot.fromJson(Map<String, dynamic>.from(s as Map)),
        ],
        documents: [
          for (final d in (j['documents'] as List? ?? const []))
            LicenseDocument.fromJson(Map<String, dynamic>.from(d as Map)),
        ],
        sessions: [
          for (final s in (j['sessions'] as List? ?? const []))
            FishingSession.fromJson(Map<String, dynamic>.from(s as Map)),
        ],
        settings: j['settings'] == null
            ? const AppSettings()
            : AppSettings.fromJson(Map<String, dynamic>.from(j['settings'] as Map)),
      );
}
