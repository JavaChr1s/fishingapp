import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:fangfuchs/app.dart';
import 'package:fangfuchs/core/app_info.dart';
import 'package:fangfuchs/models/app_data.dart';
import 'package:fangfuchs/models/catch_entry.dart';
import 'package:fangfuchs/models/fishing_session.dart';
import 'package:fangfuchs/models/spot.dart';
import 'package:fangfuchs/screens/catch_edit_screen.dart';
import 'package:fangfuchs/screens/catches_screen.dart';
import 'package:fangfuchs/screens/success_profile_screen.dart';
import 'package:fangfuchs/services/fish_recognition.dart';
import 'package:fangfuchs/models/federal_state.dart';
import 'package:fangfuchs/services/location_service.dart';
import 'package:fangfuchs/services/notification_service.dart';
import 'package:fangfuchs/services/pond_service.dart';
import 'package:fangfuchs/services/premium_service.dart';
import 'package:fangfuchs/services/regulation_repository.dart';
import 'package:fangfuchs/services/storage.dart';
import 'package:fangfuchs/services/weather_service.dart';
import 'package:fangfuchs/state/providers.dart';
import 'package:fangfuchs/state/sync_controller.dart';
import 'package:fangfuchs/services/sync/sync_backend.dart';
import 'package:fangfuchs/widgets/rig_diagram.dart';
import 'package:material_ui/material_ui.dart';

class FakeLocation extends LocationService {
  @override
  Future<LocationResult?> locate() async => null;
}

/// Liefert nacheinander die angegebenen Positionen und zählt die Messungen.
class SequenceLocation extends LocationService {
  SequenceLocation(this.results);
  final List<LocationResult?> results;
  int calls = 0;
  @override
  Future<LocationResult?> locate() async => results[(calls++).clamp(0, results.length - 1)];
}

class FakeNotifications extends NotificationService {
  int scheduled = 0;
  @override
  Future<void> reschedule(List<PlannedReminder> reminders) async => scheduled = reminders.length;
  @override
  Future<bool> requestPermission() async => true;
}

/// Liest Assets direkt von der Platte. rootBundle cached Futures über Tests hinweg,
/// was in der Fake-Async-Zone des zweiten Tests hängen bleibt.
class DiskBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async => ByteData.sublistView(File(key).readAsBytesSync());
}

final now = DateTime(2027, 3, 10, 9, 15);

WeatherService fakeWeather() => WeatherService(
      client: MockClient((_) async {
        final start = DateTime(2027, 3, 10).toUtc();
        return http.Response(
          jsonEncode({
            'weather': [
              for (var i = 0; i < 48; i++)
                {
                  'timestamp': start.add(Duration(hours: i)).toIso8601String(),
                  'temperature': 6.0,
                  'pressure_msl': 1015.0 - i * 0.3,
                  'wind_speed': 14.0,
                  'wind_direction': 250,
                  'cloud_cover': 60,
                  'icon': 'partly-cloudy-day',
                },
            ],
          }),
          200,
        );
      }),
    );

PondService fakePonds() => PondService(
      baseUrl: 'https://ponds.test',
      token: 't',
      deviceId: 'd',
      client: MockClient((req) async {
        final pro = req.url.queryParameters['ratings'] == '1';
        Map<String, Object?> p(String? name, double km, double rating, int count, String id) => {
              'name': name,
              'lat': 51.2,
              'lng': 6.8,
              'distanceKm': km,
              'address': name == null ? null : 'Teichweg 1, Düsseldorf',
              'placeId': id,
              'rating': pro ? rating : null,
              'ratingCount': pro ? count : 0,
              'source': name == null ? 'google' : 'osm+google',
            };
        return http.Response(
          jsonEncode({
            'ratings': pro ? 'live' : 'skipped',
            'places': [
              p('Forellenhof am Bach', 4.2, 4.7, 318, 'a'),
              p('Angelpark Sonnensee', 11, 3.9, 96, 'b'),
              p(null, 17, 4.5, 140, 'c'),
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

Future<ProviderContainer> pumpApp(WidgetTester tester, AppData data, {bool pro = false, FishRecognizer? recognizer, SyncBackend? sync, LocationService? location}) async {
  tester.view.physicalSize = const Size(1179, 2556);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final store = MemoryStore();
  final repo = AppRepository(store);
  await repo.save(data);
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      appRepositoryProvider.overrideWithValue(repo),
      premiumBackendProvider.overrideWithValue(DemoPremiumBackend(startPro: pro)),
      locationServiceProvider.overrideWithValue(location ?? FakeLocation()),
      notificationServiceProvider.overrideWithValue(FakeNotifications()),
      weatherServiceProvider.overrideWithValue(fakeWeather()),
      pondServiceProvider.overrideWithValue(fakePonds()),
      clockProvider.overrideWithValue(() => now),
      syncBackendProvider.overrideWithValue(sync),
      regulationRepositoryProvider.overrideWithValue(RegulationRepository(bundle: DiskBundle())),
      fishRecognizerProvider.overrideWithValue(recognizer ?? FakeRecognizer(FishRecognitionStatus.unsupported)),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const FangfuchsApp()));
  await tester.pumpAndSettle();
  return container;
}

class FakeRecognizer implements FishRecognizer {
  FakeRecognizer(this._status);
  final FishRecognitionStatus _status;
  @override
  Future<FishRecognitionStatus> status() async => _status;
  @override
  Future<FishRecognitionResult> identify(String imagePath) async =>
      const FishRecognitionResult(containsFish: false, suggestions: []);
}

AppData onboarded({List<CatchEntry> catches = const [], List<Spot> spots = const [], List<FishingSession> sessions = const []}) => AppData(
      settings: const AppSettings(homeStateCode: 'NW', onboardingDone: true, disclaimerAccepted: true, anglerName: 'Chris'),
      catches: catches,
      spots: spots,
      sessions: sessions,
    );

List<CatchEntry> manyCatches(int n) => [
      for (var i = 1; i <= n; i++)
        CatchEntry(id: 'c$i', speciesId: i.isEven ? 'barsch' : 'zander', time: DateTime(2027, 2, 1 + i % 27, 8), lengthCm: 30.0 + i),
    ];

List<Spot> manySpots(int n) => [for (var i = 1; i <= n; i++) Spot(id: 's$i', name: 'See ${i.toString().padLeft(2, '0')}')];

/// Echte Schrift statt der Test-Schrift "Ahem" laden, damit Überläufe realistisch geprüft werden.
Future<void> loadRealFonts() async {
  const dir = 'bin/cache/artifacts/material_fonts';
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final file = File('$root/$dir/$f');
      if (file.existsSync()) loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    }
    await loader.load();
  }

  await load('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Black.ttf']);
  await load('MaterialIcons', ['MaterialIcons-Regular.otf']);
}

final android = TargetPlatformVariant.only(TargetPlatform.android);

void main() {
  setUpAll(() async {
    await initializeDateFormatting('de_DE');
    await loadRealFonts();
  });

  testWidgets('Onboarding: Bundesland wählen und Hinweis bestätigen', variant: android, (tester) async {
    final c = await pumpApp(tester, const AppData());
    expect(find.text('Fangfuchs'), findsOneWidget);
    await tester.tap(find.text('Weiter'));
    await tester.pumpAndSettle();
    expect(find.text('Wo angelst du meistens?'), findsOneWidget);
    await tester.ensureVisible(find.text('Nordrhein-Westfalen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nordrhein-Westfalen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Weiter'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Verstanden – ich prüfe im Zweifel die Verordnung.'));
    await tester.tap(find.text('Verstanden – ich prüfe im Zweifel die Verordnung.'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Los geht’s'));
    await tester.pumpAndSettle();
    expect(c.read(settingsProvider).homeStateCode, 'NW');
    expect(c.read(settingsProvider).onboardingDone, isTrue);
    expect(find.text('Heute'), findsWidgets);
  });

  testWidgets('Startseite zeigt Begrüßung, Beißindex und Schonzeit', variant: android, (tester) async {
    await pumpApp(tester, onboarded());
    expect(find.textContaining('Chris'), findsWidgets);
    expect(find.textContaining('Hecht'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Fangbuch, Statistik und Regeln lassen sich öffnen', variant: android, (tester) async {
    await pumpApp(
      tester,
      onboarded(catches: [
        CatchEntry(id: '1', speciesId: 'zander', time: DateTime(2027, 3, 1, 18), lengthCm: 58, weightG: 1600, bait: 'Gummifisch'),
        CatchEntry(id: '2', speciesId: 'barsch', time: DateTime(2027, 2, 20, 8), lengthCm: 33, released: true),
      ]),
    );
    await tester.tap(find.text('Fangbuch').last);
    await tester.pumpAndSettle();
    expect(find.text('Zander'), findsWidgets);
    expect(find.text('Flussbarsch'), findsWidgets);

    await tester.tap(find.text('Statistik'));
    await tester.pumpAndSettle();
    expect(find.text('Persönliche Rekorde'), findsOneWidget);
    await tester.dragUntilVisible(find.text('Mit Pro freischalten'), find.byType(ListView).last, const Offset(0, -300));
    expect(find.text('Mit Pro freischalten'), findsWidgets);

    await tester.tap(find.text('Regeln'));
    await tester.pumpAndSettle();
    expect(find.text('Schonzeiten & Maße'), findsOneWidget);
    expect(find.text('Gerade in der Schonzeit'), findsOneWidget);

    await tester.tap(find.text('Kalender'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quellen'));
    await tester.pumpAndSettle();
    expect(find.text('Amtliche Quelle'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Paywall: Kauf schaltet Pro frei (Vorschau-Backend)', variant: android, (tester) async {
    final c = await pumpApp(tester, onboarded());
    await tester.tap(find.text('Mehr'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Jetzt Pro werden'));
    await tester.pumpAndSettle();
    expect(find.text('Angeln ohne Grenzen'), findsOneWidget);
    await tester.dragUntilVisible(find.textContaining('17,99'), find.byType(CustomScrollView), const Offset(0, -300));
    expect(find.textContaining('17,99'), findsOneWidget);
    await tester.tap(find.text('7 Tage gratis testen'));
    await tester.pumpAndSettle();
    expect(c.read(isProProvider), isTrue);
  });

  test('Gratis-Limit für Fänge', () {
    expect(AppInfo.freeCatchLimit, 20);
    expect(AppInfo.canAddCatch(isPro: false, count: 19), isTrue);
    expect(AppInfo.canAddCatch(isPro: false, count: 20), isFalse);
    expect(AppInfo.canAddCatch(isPro: false, count: 99), isFalse);
    expect(AppInfo.canAddCatch(isPro: true, count: 2000), isTrue);
  });

  testWidgets('Fänge gratis: der 20. Fang lässt sich eintragen', variant: android, (tester) async {
    await pumpApp(tester, onboarded(catches: manyCatches(19)));
    await tester.tap(find.byTooltip('Fang eintragen'));
    await tester.pumpAndSettle();
    expect(find.text('Angeln ohne Grenzen'), findsNothing);
    expect(find.byType(CatchEditScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Fischerkennung: im Artenwähler, gratis mit Schloss und Pro-Hinweis', variant: android, (tester) async {
    await pumpApp(tester, onboarded(), recognizer: FakeRecognizer(FishRecognitionStatus.available));
    await tester.tap(find.byTooltip('Fang eintragen'));
    await tester.pumpAndSettle();
    expect(find.text('Art per Foto erkennen'), findsOneWidget);
    await tester.tap(find.text('Art per Foto erkennen'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Fischart per Foto erkennen'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Fischerkennung: ohne Apple Intelligence nicht sichtbar', variant: android, (tester) async {
    await pumpApp(tester, onboarded(), pro: true);
    await tester.tap(find.byTooltip('Fang eintragen'));
    await tester.pumpAndSettle();
    expect(find.text('Art per Foto erkennen'), findsNothing);
    expect(find.byTooltip('Art per Foto erkennen'), findsNothing);
  });

  testWidgets('Fänge gratis: beim 21. Fang kommt der Pro-Hinweis', variant: android, (tester) async {
    final c = await pumpApp(tester, onboarded(catches: manyCatches(20)));
    await tester.tap(find.byTooltip('Fang eintragen'));
    await tester.pumpAndSettle();
    expect(find.text('Angeln ohne Grenzen'), findsOneWidget);
    expect(find.textContaining('Unbegrenztes Fangbuch'), findsOneWidget);
    expect(find.byType(CatchEditScreen), findsNothing);
    expect(c.read(catchesProvider), hasLength(20));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Fänge gratis: Hinweis kurz vor dem Limit, bestehende Fänge bleiben offen', variant: android, (tester) async {
    await pumpApp(tester, onboarded(catches: manyCatches(23)));
    await tester.tap(find.text('Fangbuch').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('23 von 20 Fängen'), findsOneWidget);
    await tester.tap(find.byType(CatchCard).first);
    await tester.pumpAndSettle();
    expect(find.text('Angeln ohne Grenzen'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Fänge gratis: kein Hinweis bei wenigen Fängen', variant: android, (tester) async {
    await pumpApp(tester, onboarded(catches: manyCatches(14)));
    await tester.tap(find.text('Fangbuch').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('von 20 Fängen'), findsNothing);
  });

  testWidgets('Fänge mit Pro: kein Limit und kein Hinweis', variant: android, (tester) async {
    await pumpApp(tester, onboarded(catches: manyCatches(23)), pro: true);
    await tester.tap(find.text('Fangbuch').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('von 20 Fängen'), findsNothing);
    await tester.tap(find.byTooltip('Fang eintragen'));
    await tester.pumpAndSettle();
    expect(find.text('Angeln ohne Grenzen'), findsNothing);
    expect(find.byType(CatchEditScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('Gratis-Limit für Gewässer', () {
    expect(AppInfo.freeSpotLimit, 10);
    expect(AppInfo.canAddSpot(isPro: false, count: 0), isTrue);
    expect(AppInfo.canAddSpot(isPro: false, count: 9), isTrue);
    expect(AppInfo.canAddSpot(isPro: false, count: 10), isFalse);
    expect(AppInfo.canAddSpot(isPro: false, count: 25), isFalse);
    expect(AppInfo.canAddSpot(isPro: true, count: 10), isTrue);
    expect(AppInfo.canAddSpot(isPro: true, count: 500), isTrue);
  });

  testWidgets('Gewässer gratis: 10. lässt sich anlegen, danach kommt der Pro-Hinweis', variant: android, (tester) async {
    final c = await pumpApp(tester, onboarded(spots: manySpots(9)));
    await tester.tap(find.text('Mehr'));
    await tester.pumpAndSettle();
    expect(find.text('9 von 10 gespeichert'), findsOneWidget);
    await tester.tap(find.text('9 von 10 gespeichert'));
    await tester.pumpAndSettle();

    // Das zehnte Gewässer ist noch frei.
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.text('Angeln ohne Grenzen'), findsNothing);
    await tester.enterText(find.byType(TextField).first, 'Zehnter See');
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    expect(c.read(spotsProvider), hasLength(10));

    // Beim elften öffnet sich die Pro-Seite, gespeichert wird nichts.
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.text('Angeln ohne Grenzen'), findsOneWidget);
    expect(find.textContaining('Unbegrenzt viele Gewässer'), findsOneWidget);
    expect(c.read(spotsProvider), hasLength(10));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Gewässer gratis: bestehende bleiben bearbeitbar, auch über dem Limit', variant: android, (tester) async {
    await pumpApp(tester, onboarded(spots: manySpots(12)));
    await tester.tap(find.text('Mehr'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('12 von 10 gespeichert'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('See 01'));
    await tester.pumpAndSettle();
    expect(find.text('Angeln ohne Grenzen'), findsNothing);
    expect(find.text('Speichern'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Gewässer mit Pro: kein Limit', variant: android, (tester) async {
    await pumpApp(tester, onboarded(spots: manySpots(12)), pro: true);
    await tester.tap(find.text('Mehr'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('12 gespeichert'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.text('Angeln ohne Grenzen'), findsNothing);
    expect(find.text('Speichern'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Fangdetail mit Regelprüfung', variant: android, (tester) async {
    await pumpApp(
      tester,
      onboarded(catches: [
        CatchEntry(id: 'h', speciesId: 'hecht', time: DateTime(2027, 3, 5, 7), lengthCm: 70, stateCode: 'NW'),
      ]),
    );
    await tester.tap(find.text('Fangbuch').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CatchCard));
    await tester.pumpAndSettle();
    expect(find.text('Zurücksetzen!'), findsOneWidget);
    expect(find.text('70 cm'), findsWidgets);
  });

  testWidgets('Pro: Prognose, Karte und Dokumente', variant: android, (tester) async {
    await pumpApp(tester, onboarded(), pro: true);
    await tester.tap(find.text('Mehr'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beißprognose'));
    await tester.pumpAndSettle();
    expect(find.text('Chancen je Stunde'), findsOneWidget);
    // Prognose je Fischart: Chip der Lieblingsart zeigt ihren Tageswert.
    await tester.tap(find.textContaining('Hecht '));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hecht · '), findsOneWidget);
    expect(find.textContaining('Für Hecht zählen zusätzlich'), findsOneWidget);
    // Klartext, aufklappbare Faktoren und Anleitung.
    expect(find.textContaining('Beste Zeit ab jetzt: '), findsOneWidget);
    expect(find.textContaining('Mit diesem Wert startet'), findsNothing);
    await tester.ensureVisible(find.text('Grundwert'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Grundwert'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Mit diesem Wert startet'), findsOneWidget);
    await tester.tap(find.byTooltip('So funktioniert der Beißindex'));
    await tester.pumpAndSettle();
    expect(find.text('Der Tageswert'), findsOneWidget);
    expect(tester.takeException(), isNull);
    Navigator.of(tester.element(find.text('Der Tageswert'))).pop();
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(find.text('Sonne & Mond'), find.byType(ListView).first, const Offset(0, -200));
    Navigator.of(tester.element(find.text('Sonne & Mond'))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dokumente'));
    await tester.pumpAndSettle();
    expect(find.text('Alles griffbereit'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Montagen: Übersicht, Detail und Verknüpfung im Steckbrief', variant: android, (tester) async {
    await pumpApp(tester, onboarded());
    await tester.tap(find.text('Mehr'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Montagen'));
    await tester.pumpAndSettle();
    expect(find.text('Posenmontagen'), findsWidgets);
    await tester.enterText(find.byType(TextField), 'Zander');
    await tester.pumpAndSettle();
    expect(find.text('Gummifisch am Jigkopf'), findsOneWidget);
    await tester.tap(find.text('Gummifisch am Jigkopf'));
    await tester.pumpAndSettle();
    expect(find.text('Aufbau'), findsOneWidget);
    expect(find.byType(RigDiagram), findsOneWidget);
    final list = find.byType(ListView).last;
    await tester.dragUntilVisible(find.text('Das brauchst du'), list, const Offset(0, -300));
    await tester.dragUntilVisible(find.text('Je nach Gewässer anders'), list, const Offset(0, -300));
    await tester.dragUntilVisible(find.byType(RigCloseUp), list, const Offset(0, -300));
    await tester.dragUntilVisible(find.text('So baust du sie'), list, const Offset(0, -300));
    expect(find.byType(RigNumber), findsWidgets);
    await tester.dragUntilVisible(find.text('Albright-Knoten'), list, const Offset(0, -300));
    await tester.ensureVisible(find.text('Albright-Knoten'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Albright-Knoten'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Geflecht 15 cm durch die Schlaufe'), findsOneWidget);
    await tester.dragUntilVisible(find.text('Häufige Fehler'), list, const Offset(0, -300));
    await tester.dragUntilVisible(find.text('Fängt vor allem'), list, const Offset(0, -400));
    final zanderTile = find.widgetWithText(ListTile, 'Zander');
    await tester.dragUntilVisible(zanderTile, find.byType(ListView).last, const Offset(0, -300));
    await tester.ensureVisible(zanderTile);
    await tester.pumpAndSettle();
    await tester.tap(zanderTile);
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(find.text('Die wichtigsten Montagen'), find.byType(CustomScrollView), const Offset(0, -300));
    expect(find.text('Erste Wahl'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Forellenhöfe ohne Pro: Liste ohne Sterne, Tipp fragt nach Google Maps', variant: android, (tester) async {
    await pumpApp(tester, onboarded());
    await tester.tap(find.text('Mehr'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(find.text('Forellenhöfe'), find.byType(ListView).last, const Offset(0, -200));
    await tester.tap(find.text('Forellenhöfe'));
    await tester.pumpAndSettle();
    expect(find.text('Forellenhof am Bach'), findsOneWidget);
    expect(find.text('Angelteich (Name in Google Maps)'), findsOneWidget);
    expect(find.text('Bewertungen in Google Maps'), findsNWidgets(3));
    expect(find.byIcon(Icons.star_rounded), findsWidgets); // nur im Sterne-Filter
    await tester.tap(find.text('10 km'));
    await tester.pumpAndSettle();
    expect(find.text('Angelpark Sonnensee'), findsNothing);
    await tester.tap(find.text('Forellenhof am Bach'));
    await tester.pumpAndSettle();
    expect(find.text('Google Maps öffnen'), findsOneWidget);
    await tester.tap(find.text('Pro: direkt hier'));
    await tester.pumpAndSettle();
    expect(find.text('Angeln ohne Grenzen'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Forellenhöfe messen den Standort beim Öffnen neu', variant: android, (tester) async {
    // Beim Start gibt es noch keinen GPS-Fix, beim Öffnen der Teichseite schon.
    final location = SequenceLocation([null, const LocationResult(GeoPoint(51.45, 7.01), FederalState.nw)]);
    await pumpApp(tester, onboarded(), location: location);
    expect(location.calls, 1);
    await tester.tap(find.text('Mehr'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(find.text('Forellenhöfe'), find.byType(ListView).last, const Offset(0, -200));
    await tester.tap(find.text('Forellenhöfe'));
    await tester.pumpAndSettle();
    expect(location.calls, 2);
    expect(find.textContaining('Kein GPS-Standort'), findsNothing);
    expect(find.text('Forellenhof am Bach'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Forellenhöfe ohne GPS sagen, um welchen Ort gesucht wird', variant: android, (tester) async {
    await pumpApp(tester, onboarded());
    await tester.tap(find.text('Mehr'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(find.text('Forellenhöfe'), find.byType(ListView).last, const Offset(0, -200));
    await tester.tap(find.text('Forellenhöfe'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Kein GPS-Standort'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Forellenhöfe mit Pro: Sterne, Filter und Details', variant: android, (tester) async {
    await pumpApp(tester, onboarded(), pro: true);
    await tester.tap(find.text('Mehr'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(find.text('Forellenhöfe'), find.byType(ListView).last, const Offset(0, -200));
    await tester.tap(find.text('Forellenhöfe'));
    await tester.pumpAndSettle();
    expect(find.text('4,7'), findsOneWidget);
    expect(find.text('(318)'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, '4,5+'));
    await tester.pumpAndSettle();
    expect(find.text('Angelpark Sonnensee'), findsNothing);
    expect(find.text('Forellenhof am Bach'), findsOneWidget);
    await tester.tap(find.text('Beste Bewertung'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Forellenhof am Bach'));
    await tester.pumpAndSettle();
    expect(find.textContaining('318 Bewertungen auf Google'), findsOneWidget);
    expect(find.text('Route'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Lexikon: Fanghistorie nur bei eigenen Fängen', variant: android, (tester) async {
    await pumpApp(
      tester,
      onboarded(catches: [
        CatchEntry(id: '1', speciesId: 'zander', time: DateTime(2027, 3, 1, 18), lengthCm: 58, weightG: 1600, latitude: 51.2, longitude: 6.8),
        CatchEntry(id: '2', speciesId: 'zander', time: DateTime(2026, 10, 3, 7), lengthCm: 64, weightG: 2100, released: true),
      ]),
      pro: true,
    );
    await tester.tap(find.text('Mehr'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fischlexikon'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'Lexikon');
    await tester.tap(find.text('Zander').first);
    await tester.pumpAndSettle();
    final scroll = find.byType(CustomScrollView);
    expect(tester.takeException(), isNull, reason: 'Steckbrief oben');
    await tester.dragUntilVisible(find.text('Deine Zander-Fänge'), scroll, const Offset(0, -300));
    expect(tester.takeException(), isNull, reason: 'Fanghistorie');
    await tester.dragUntilVisible(find.text('Schwerster'), scroll, const Offset(0, -200));
    expect(find.text('64 cm'), findsWidgets);
    expect(find.text('Zuletzt am 01.03.2027'), findsOneWidget);
    expect(tester.takeException(), isNull);

    Navigator.of(tester.element(scroll)).pop();
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Hecht');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hecht').last);
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(find.text('Die wichtigsten Montagen'), find.byType(CustomScrollView), const Offset(0, -300));
    expect(find.text('Deine Hecht-Fänge'), findsNothing);
    expect(find.textContaining('Noch keine Fänge'), findsNothing);
  });

  testWidgets('Angeltag starten und als Schneidertag beenden', variant: android, (tester) async {
    final container = await pumpApp(tester, onboarded());
    await tester.tap(find.text('Angeltag starten'));
    await tester.pumpAndSettle();
    expect(find.text('Am Wasser seit 0 Min.'), findsOneWidget);
    expect(container.read(runningSessionProvider), isNotNull);
    await tester.tap(find.text('Beenden'));
    await tester.pumpAndSettle();
    expect(find.text('Schneidertag'), findsOneWidget);
    await tester.tap(find.text('Fertig'));
    await tester.pumpAndSettle();
    expect(container.read(runningSessionProvider), isNull);
    expect(container.read(sessionsProvider).single.end, now);
    expect(find.text('Angeltag starten'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Fang kopieren übernimmt Art, Köder und Anzahl', variant: android, (tester) async {
    final container = await pumpApp(
      tester,
      onboarded(catches: [
        CatchEntry(id: 'b', speciesId: 'barsch', time: DateTime(2027, 3, 9, 7), lengthCm: 25, bait: 'Spinner', count: 4, stateCode: 'NW'),
      ]),
    );
    await tester.tap(find.text('Fangbuch').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CatchCard));
    await tester.pumpAndSettle();
    expect(find.textContaining('× 4'), findsWidgets);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Als neuen Fang kopieren'));
    await tester.pumpAndSettle();
    expect(find.byType(CatchEditScreen), findsOneWidget);
    expect(find.text('4 gleiche Fische'), findsOneWidget);
    await tester.tap(find.byTooltip('Mehr'));
    await tester.pump();
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle(const Duration(seconds: 5));
    final catches = container.read(catchesProvider);
    expect(catches, hasLength(2));
    final copy = catches.firstWhere((c) => c.id != 'b');
    expect(copy.speciesId, 'barsch');
    expect(copy.bait, 'Spinner');
    expect(copy.count, 5);
    expect(copy.time, now);
  });

  testWidgets('Erfolgsprofil mit Pro zeigt Muster', variant: android, (tester) async {
    FishingSession day(String id, int d, int h) =>
        FishingSession(id: id, start: DateTime(2027, 2, d, h), end: DateTime(2027, 2, d, h + 3), spotId: 's');
    await pumpApp(
      tester,
      onboarded(
        spots: const [Spot(id: 's', name: 'Baggersee')],
        sessions: [day('a', 1, 5), day('b', 2, 5), day('c', 3, 17)],
        catches: [
          CatchEntry(id: '1', speciesId: 'barsch', time: DateTime(2027, 2, 1, 6), spotId: 's', count: 3, bait: 'Spinner'),
          CatchEntry(id: '2', speciesId: 'barsch', time: DateTime(2027, 2, 2, 6), spotId: 's', count: 2, bait: 'Spinner'),
        ],
      ),
      pro: true,
    );
    await tester.tap(find.text('Fangbuch').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Statistik'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Erfolgsprofil'), 200, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('Erfolgsprofil'));
    await tester.pumpAndSettle();
    expect(find.byType(SuccessProfileScreen), findsOneWidget);
    expect(find.textContaining('Morgens (4–8 Uhr) fängst du'), findsOneWidget);
    expect(find.text('Schneidertage'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Sync einschalten gleicht mit der Cloud ab', variant: android, (tester) async {
    final cloud = MemoryCloud();
    final container = await pumpApp(
      tester,
      onboarded(catches: [CatchEntry(id: 'h', speciesId: 'hecht', time: DateTime(2027, 3, 5, 7), lengthCm: 70)]),
      sync: cloud,
    );
    await tester.tap(find.text('Mehr').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Einstellungen'), 200, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('Einstellungen'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Sync & andere Geräte'), 200, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('Sync & andere Geräte'));
    await tester.pumpAndSettle();
    expect(find.text('Mit Test-Cloud abgleichen'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byType(Switch).first);
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).cloudSync, isTrue);
    expect(cloud.snapshot, contains('catch:h'));
    expect(find.textContaining('Zuletzt abgeglichen'), findsOneWidget);
    expect(find.text('QR-Code anzeigen'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Alles löschen mit Sync fragt nach der Cloud-Kopie', variant: android, (tester) async {
    final cloud = MemoryCloud()..snapshot = '{}';
    final data = onboarded(catches: [CatchEntry(id: 'h', speciesId: 'hecht', time: DateTime(2027, 3, 5, 7))]);
    final container = await pumpApp(
      tester,
      data.copyWith(settings: data.settings.copyWith(cloudSync: true)),
      sync: cloud,
    );
    await tester.tap(find.text('Mehr').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Einstellungen'), 200, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('Einstellungen'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Alle Daten löschen'), 200, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('Alle Daten löschen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alles löschen'));
    await tester.pumpAndSettle();
    expect(find.text('Auch die Kopie in Test-Cloud löschen?'), findsOneWidget);
    await tester.tap(find.text('Auch in Test-Cloud löschen'));
    await tester.pumpAndSettle();
    expect(cloud.snapshot, isNull);
    expect(container.read(catchesProvider), isEmpty);
    expect(container.read(settingsProvider).cloudSync, isFalse);
  });
}

class MemoryCloud extends SyncBackend {
  String? snapshot;
  @override
  String get label => 'Test-Cloud';
  @override
  Future<SyncAvailability> availability() async => SyncAvailability.available;
  @override
  Future<String?> fetchSnapshot() async => snapshot;
  @override
  Future<bool> saveSnapshot(String payload) async {
    snapshot = payload;
    return true;
  }

  @override
  Future<Set<String>> existingPhotos(Set<String> names) async => {};
  @override
  Future<void> uploadPhoto(String name, String path) async {}
  @override
  Future<bool> downloadPhoto(String name, String path) async => false;
  @override
  Future<void> deleteAll() async => snapshot = null;
}
