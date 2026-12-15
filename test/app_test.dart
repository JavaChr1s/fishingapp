import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kescher/app.dart';
import 'package:kescher/models/app_data.dart';
import 'package:kescher/models/catch_entry.dart';
import 'package:kescher/screens/catches_screen.dart';
import 'package:kescher/services/location_service.dart';
import 'package:kescher/services/notification_service.dart';
import 'package:kescher/services/premium_service.dart';
import 'package:kescher/services/regulation_repository.dart';
import 'package:kescher/services/storage.dart';
import 'package:kescher/services/weather_service.dart';
import 'package:kescher/state/providers.dart';
import 'package:material_ui/material_ui.dart';

class FakeLocation extends LocationService {
  @override
  Future<LocationResult?> locate() async => null;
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

Future<ProviderContainer> pumpApp(WidgetTester tester, AppData data, {bool pro = false}) async {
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
      locationServiceProvider.overrideWithValue(FakeLocation()),
      notificationServiceProvider.overrideWithValue(FakeNotifications()),
      weatherServiceProvider.overrideWithValue(fakeWeather()),
      clockProvider.overrideWithValue(() => now),
      regulationRepositoryProvider.overrideWithValue(RegulationRepository(bundle: DiskBundle())),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const KescherApp()));
  await tester.pumpAndSettle();
  return container;
}

AppData onboarded({List<CatchEntry> catches = const []}) => AppData(
      settings: const AppSettings(homeStateCode: 'NW', onboardingDone: true, disclaimerAccepted: true, anglerName: 'Chris'),
      catches: catches,
    );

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
    expect(find.text('Kescher'), findsOneWidget);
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
    expect(find.text('Sonne & Mond'), findsOneWidget);
    Navigator.of(tester.element(find.text('Sonne & Mond'))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dokumente'));
    await tester.pumpAndSettle();
    expect(find.text('Alles griffbereit'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
