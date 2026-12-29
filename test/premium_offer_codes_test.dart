import 'package:fangfuchs/core/app_info.dart';
import 'package:fangfuchs/services/premium_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'premium_purchase_errors_test.dart' show FakeIap;

/// Store-Attrappe, die beim Wiederherstellen wie StoreKit 2 bzw. Google Play die gültigen Käufe meldet.
class EntitledIap extends FakeIap {
  List<PurchaseDetails> owned = [];
  int restores = 0;
  final completed = <String>[];

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {
    restores++;
    purchases.add([...owned]);
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async => completed.add(purchase.productID);
}

PurchaseDetails apple(String id, {required DateTime bought, DateTime? expires, PurchaseStatus status = PurchaseStatus.restored}) =>
    SK2PurchaseDetails(
      productID: id,
      purchaseID: '1',
      verificationData: PurchaseVerificationData(localVerificationData: '', serverVerificationData: '', source: 'app_store'),
      transactionDate: '${bought.millisecondsSinceEpoch}',
      status: status,
      expirationDate: expires == null ? null : '${expires.millisecondsSinceEpoch}',
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  final now = DateTime.now();
  DateTime days(int d) => now.add(Duration(days: d));

  Future<StorePremiumBackend> start(
    EntitledIap iap, {
    bool android = false,
    Future<void> Function()? sheet,
    Future<void> Function()? sync,
    List<Uri>? opened,
  }) async {
    final b = StorePremiumBackend(
      iap: iap,
      android: android,
      showRedeemSheet: sheet ?? () async {},
      syncStore: sync ?? () async {},
      openUrl: (u) async {
        opened?.add(u);
        return true;
      },
    );
    addTearDown(b.dispose);
    await b.init();
    await pumpEventQueue();
    return b;
  }

  test('6 Monate gratis aufs Monatsabo: Pro gilt auch nach dem ersten Monat', () async {
    final iap = EntitledIap()..owned = [apple(ProProducts.monthly, bought: days(-60), expires: days(120))];
    final b = await start(iap);
    expect(b.state.isPro, isTrue);
    expect(b.state.expiresAt!.difference(days(123)).inHours, 0);
  });

  test('1 Monat gratis aufs Jahresabo: Pro endet nach dem Gratis-Monat, nicht nach einem Jahr', () async {
    final code = apple(ProProducts.yearly, bought: days(-40), expires: days(-10), status: PurchaseStatus.purchased);
    final iap = EntitledIap();
    final b = await start(iap);
    iap.purchases.add([code]);
    await pumpEventQueue();
    expect(b.state.isPro, isFalse);
  });

  test('zu lang geschätztes Ablaufdatum aus älterer Version wird beim Start berichtigt', () async {
    SharedPreferences.setMockInitialValues({
      'pro_entitlement_v1_product': ProProducts.yearly,
      'pro_entitlement_v1_expires': days(300).millisecondsSinceEpoch,
    });
    final b = await start(EntitledIap()..owned = [apple(ProProducts.yearly, bought: days(-5), expires: days(25))]);
    expect(b.state.expiresAt!.isBefore(days(29)), isTrue);
  });

  test('Lifetime-Code im App Store eingelöst: beim Start erkannt', () async {
    final b = await start(EntitledIap()..owned = [apple(ProProducts.lifetime, bought: now)]);
    expect(b.state.isPro, isTrue);
    expect(b.state.expiresAt, isNull);
  });

  test('Lifetime-Code bei laufendem Abo: Stream schaltet um, spätere Abo-Meldung ändert nichts', () async {
    final iap = EntitledIap()..owned = [apple(ProProducts.monthly, bought: now, expires: days(30))];
    final b = await start(iap);
    iap.purchases.add([apple(ProProducts.lifetime, bought: now, status: PurchaseStatus.purchased)]);
    await pumpEventQueue();
    expect(b.state.activeProductId, ProProducts.lifetime);
    expect(b.state.expiresAt, isNull);
    expect(iap.completed, [ProProducts.lifetime]);
    iap.purchases.add([apple(ProProducts.monthly, bought: now, expires: days(30), status: PurchaseStatus.purchased)]);
    await pumpEventQueue();
    expect(b.state.activeProductId, ProProducts.lifetime);
  });

  test('Rückkehr in die App erkennt Code', () async {
    final iap = EntitledIap();
    final b = await start(iap);
    expect(b.state.isPro, isFalse);
    iap.owned = [apple(ProProducts.lifetime, bought: now)];
    await b.refresh();
    await pumpEventQueue();
    expect(b.state.isPro, isTrue);
    expect(b.state.message, isNull);
  });

  test('leerer Abgleich im Hintergrund meldet nichts und nimmt Pro nicht weg', () async {
    SharedPreferences.setMockInitialValues({'pro_entitlement_v1_product': ProProducts.lifetime});
    final b = await start(EntitledIap());
    expect(b.state.isPro, isTrue);
    expect(b.state.message, isNull);
  });

  test('Wiederherstellen fragt den App Store, wenn das Gerät nichts kennt', () async {
    final iap = EntitledIap();
    final b = await start(iap, sync: () async => iap.owned = [apple(ProProducts.lifetime, bought: now)]);
    await b.restore();
    await pumpEventQueue();
    expect(b.state.isPro, isTrue);
    expect(b.state.busy, isFalse);
  });

  test('Wiederherstellen ohne Käufe oder mit abgebrochener Anmeldung meldet das', () async {
    for (final sync in [() async {}, () async => throw Exception('abgebrochen')]) {
      final b = await start(EntitledIap(), sync: sync);
      await b.restore();
      await pumpEventQueue();
      expect(b.state.busy, isFalse);
      expect(b.state.message, 'Keine aktiven Käufe gefunden.');
    }
  });

  test('Einlösen in der App: Dialog, danach Abgleich', () async {
    final iap = EntitledIap();
    final opened = <Uri>[];
    final b = await start(iap,
        opened: opened, sheet: () async => iap.owned = [apple(ProProducts.monthly, bought: now, expires: days(90))]);
    await b.redeemCode();
    await pumpEventQueue();
    expect(b.state.isPro, isTrue);
    expect(opened, isEmpty);
  });

  test('ohne Einlöse-Dialog (altes iOS) öffnet sich der App Store, auf Android Google Play', () async {
    final opened = <Uri>[];
    final ios = await start(EntitledIap(), opened: opened, sheet: () async => throw Exception('iOS 15'));
    await ios.redeemCode();
    final android = await start(EntitledIap(), android: true, opened: opened);
    await android.redeemCode();
    expect(opened.map((u) => '$u'), [AppInfo.redeemUrlApple, AppInfo.redeemUrlGooglePlay]);
  });

  test('Google Play: Abgleich während eines Kaufs meldet nicht „nichts gefunden“', () async {
    final iap = EntitledIap()..products = [
        ProductDetails(id: ProProducts.lifetime, title: '', description: '', price: '', rawPrice: 1, currencyCode: 'EUR'),
      ];
    final b = await start(iap, android: true);
    await b.buy(ProProducts.lifetime);
    final before = iap.restores;
    await b.refresh();
    expect(iap.restores, before);
    iap.purchases.add([]);
    await pumpEventQueue();
    expect(b.state.busy, isTrue);
    expect(b.state.message, isNull);
  });

  test('Kulanz: von Apple noch gelistetes Abo gilt trotz überschrittenem Datum', () {
    final p = apple(ProProducts.monthly, bought: days(-40), expires: days(-9));
    expect(appleExpiry(p, now), now.add(StorePremiumBackend.appleGrace));
  });
}
