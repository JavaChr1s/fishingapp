import 'dart:async';

import 'package:fangfuchs/core/app_info.dart';
import 'package:fangfuchs/core/theme.dart';
import 'package:fangfuchs/screens/paywall_screen.dart';
import 'package:fangfuchs/services/premium_service.dart';
import 'package:fangfuchs/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_test.dart' show loadRealFonts;

/// Store-Attrappe: liefert die angegebenen Produkte und verhält sich beim Kauf wie vorgegeben.
class FakeIap implements InAppPurchase {
  FakeIap({this.available = true, this.products = const [], this.buyResult, this.buyError});

  bool available;
  List<ProductDetails> products;
  bool? buyResult;
  Object? buyError;
  int queries = 0;
  final purchases = StreamController<List<PurchaseDetails>>.broadcast();

  @override
  Future<bool> isAvailable() async => available;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => purchases.stream;

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> identifiers) async {
    queries++;
    return ProductDetailsResponse(
      productDetails: products.where((p) => identifiers.contains(p.id)).toList(),
      notFoundIDs: identifiers.where((id) => !products.any((p) => p.id == id)).toList(),
    );
  }

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    if (buyError != null) throw buyError!;
    return buyResult ?? true;
  }

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {}

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

ProductDetails product(String id) =>
    ProductDetails(id: id, title: id, description: '', price: '2,99 €', rawPrice: 2.99, currencyCode: 'EUR');

Future<StorePremiumBackend> backendWith(FakeIap iap) async {
  final b = StorePremiumBackend(iap: iap, android: false);
  await b.init();
  return b;
}

void main() {
  setUpAll(loadRealFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Kauf-Fehlermeldungen', () {
    test('fehlendes Produkt: verständliche Fehlermeldung, auch beim zweiten Tippen', () async {
      final iap = FakeIap();
      final b = await backendWith(iap);
      expect(b.state.plans.map((p) => p.available), everyElement(isFalse));

      await b.buy(ProProducts.monthly);
      expect(b.state.busy, isFalse);
      expect(b.state.messageIsError, isTrue);
      expect(b.state.message, contains('Monatlich'));
      final first = b.state.messageSeq;

      await b.buy(ProProducts.monthly);
      expect(b.state.messageSeq, greaterThan(first), reason: 'gleiche Meldung muss erneut erscheinen');
      expect(iap.queries, greaterThanOrEqualTo(3), reason: 'Produkte werden beim Kauf neu geladen');
    });

    test('Produkt wird beim Kauf nachgeladen, wenn es inzwischen verfügbar ist', () async {
      final iap = FakeIap();
      final b = await backendWith(iap);
      iap.products = [product(ProProducts.monthly)];
      await b.buy(ProProducts.monthly);
      expect(b.state.messageIsError, isFalse);
      expect(b.state.busy, isTrue, reason: 'Kauf läuft, Store-Dialog ist offen');
      expect(b.state.plans.firstWhere((p) => p.id == ProProducts.monthly).available, isTrue);
    });

    test('Store nicht erreichbar', () async {
      final b = await backendWith(FakeIap(available: false));
      await b.buy(ProProducts.yearly);
      expect(b.state.messageIsError, isTrue);
      expect(b.state.message, contains('nicht erreichbar'));
    });

    test('Kauf startet nicht', () async {
      final b = await backendWith(FakeIap(products: [product(ProProducts.lifetime)], buyResult: false));
      await b.buy(ProProducts.lifetime);
      expect(b.state.messageIsError, isTrue);
      expect(b.state.message, contains('nicht gestartet'));
    });

    test('Store wirft beim Kauf einen Fehler', () async {
      final b = await backendWith(
        FakeIap(
          products: [product(ProProducts.monthly)],
          buyError: PlatformException(code: 'storekit_purchase_failed', message: 'Cannot connect'),
        ),
      );
      await b.buy(ProProducts.monthly);
      expect(b.state.busy, isFalse);
      expect(b.state.messageIsError, isTrue);
      expect(b.state.message, contains('storekit_purchase_failed'));
    });

    test('Fehler aus dem Kauf-Stream', () async {
      final iap = FakeIap(products: [product(ProProducts.monthly)]);
      final b = await backendWith(iap);
      await b.buy(ProProducts.monthly);
      iap.purchases.add([
        PurchaseDetails(
          productID: ProProducts.monthly,
          verificationData: PurchaseVerificationData(
            localVerificationData: '',
            serverVerificationData: '',
            source: 'test',
          ),
          transactionDate: null,
          status: PurchaseStatus.error,
        )..error = IAPError(source: 'test', code: 'purchase_error', message: 'BillingResponse.itemAlreadyOwned'),
      ]);
      await pumpEventQueue();
      expect(b.state.busy, isFalse);
      expect(b.state.messageIsError, isTrue);
      expect(b.state.message, contains('wiederherstellen'));
    });

    test('Texte', () {
      expect(purchaseErrorText('x', 'Network error'), contains('Internetverbindung'));
      expect(purchaseErrorText(null, null), isNot(contains('Meldung von')));
      expect(purchaseErrorText('code', 'detail'), contains('code: detail'));
    });
  });

  testWidgets('Kaufseite zeigt Dialog, wenn das Monatsabo nicht geladen ist', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final backend = StorePremiumBackend(iap: FakeIap(), android: false);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [premiumBackendProvider.overrideWithValue(backend)],
        child: MaterialApp(theme: AppTheme.light(), home: const PaywallScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Monatlich'));
    await tester.pumpAndSettle();
    expect(find.textContaining('gerade nicht abrufbar'), findsOneWidget);

    await tester.tap(find.text('Monatlich starten'));
    await tester.pumpAndSettle();
    expect(find.text('Das hat nicht geklappt'), findsOneWidget);
    expect(find.textContaining('„Monatlich“ kann im Moment nicht gekauft werden'), findsOneWidget);

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Monatlich starten'));
    await tester.pumpAndSettle();
    expect(find.text('Das hat nicht geklappt'), findsOneWidget, reason: 'erneutes Tippen zeigt die Meldung wieder');
  });
}
