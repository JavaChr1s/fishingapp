import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart' show ReplacementMode;
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_info.dart';

class ProPlan {
  const ProPlan({required this.id, required this.title, required this.price, this.rawPrice});
  final String id;
  final String title;
  final String price;
  final double? rawPrice;
}

class PremiumState {
  const PremiumState({
    this.isPro = false,
    this.expiresAt,
    this.activeProductId,
    this.plans = const [],
    this.storeAvailable = false,
    this.busy = false,
    this.message,
  });

  final bool isPro;

  /// Bei Abos das geschätzte Ablaufdatum, bei Lifetime null.
  final DateTime? expiresAt;
  final String? activeProductId;
  final List<ProPlan> plans;
  final bool storeAvailable;
  final bool busy;
  final String? message;

  PremiumState copyWith({
    bool? isPro,
    DateTime? expiresAt,
    String? activeProductId,
    List<ProPlan>? plans,
    bool? storeAvailable,
    bool? busy,
    String? message,
    bool clearMessage = false,
  }) =>
      PremiumState(
        isPro: isPro ?? this.isPro,
        expiresAt: expiresAt ?? this.expiresAt,
        activeProductId: activeProductId ?? this.activeProductId,
        plans: plans ?? this.plans,
        storeAvailable: storeAvailable ?? this.storeAvailable,
        busy: busy ?? this.busy,
        message: clearMessage ? null : (message ?? this.message),
      );
}

/// Kauf-Abwicklung. Tauschbar, damit Tests und die Web-Vorschau ohne Store laufen.
abstract class PremiumBackend {
  Stream<PremiumState> get updates;
  PremiumState get state;
  Future<void> init();
  Future<void> buy(String productId);
  Future<void> restore();
  void dispose();
}

/// Abwicklung über App Store / Google Play mit dem offiziellen `in_app_purchase`-Plugin.
///
/// Hinweis: Ohne eigenen Server wird die Laufzeit von Abos auf iOS aus dem letzten
/// Transaktionsdatum geschätzt. Google Play liefert beim Wiederherstellen dagegen
/// genau die Käufe, die gerade gültig sind; auf Android ist dieser Abgleich bei
/// jedem Start deshalb maßgeblich (siehe [androidEntitlementFromRestore]).
/// Für den Produktivbetrieb empfiehlt sich Server-seitige Belegprüfung
/// (z. B. RevenueCat), siehe docs/MONETARISIERUNG.md.
class StorePremiumBackend implements PremiumBackend {
  StorePremiumBackend({InAppPurchase? iap, bool? android})
      : _iap = iap ?? InAppPurchase.instance,
        _android = android ?? (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  final InAppPurchase _iap;
  final _controller = StreamController<PremiumState>.broadcast();
  StreamSubscription<List<PurchaseDetails>>? _sub;
  PremiumState _state = const PremiumState();
  final Map<String, ProductDetails> _products = {};
  final bool _android;

  /// Android: das laufende Abo, nötig für den Wechsel Monat ↔ Jahr ohne Doppelabo.
  GooglePlayPurchaseDetails? _androidSubscription;

  static const _prefsKey = 'pro_entitlement_v1';

  /// Android: so lange gilt ein bestätigtes Abo ohne erneuten Abgleich mit Google Play,
  /// z. B. wenn die App offline gestartet wird.
  static const androidOfflineGrace = Duration(days: 14);

  @override
  Stream<PremiumState> get updates => _controller.stream;
  @override
  PremiumState get state => _state;

  void _emit(PremiumState s) {
    _state = s;
    _controller.add(s);
  }

  @override
  Future<void> init() async {
    await _loadCached();
    final available = await _iap.isAvailable();
    _emit(_state.copyWith(storeAvailable: available, plans: _fallbackPlans()));
    if (!available) return;
    _sub = _iap.purchaseStream.listen(_onPurchases, onError: (Object e) {
      _emit(_state.copyWith(busy: false, message: 'Kauf fehlgeschlagen: $e'));
    });
    final resp = await _iap.queryProductDetails(ProProducts.all);
    for (final p in resp.productDetails) {
      final existing = _products[p.id];
      if (existing == null || _preferOffer(p, existing)) _products[p.id] = p;
    }
    if (_products.isNotEmpty) {
      _emit(_state.copyWith(plans: [
        for (final id in [ProProducts.yearly, ProProducts.monthly, ProProducts.lifetime])
          if (_products[id] != null)
            ProPlan(id: id, title: _titleFor(id), price: _basePrice(_products[id]!).$1, rawPrice: _basePrice(_products[id]!).$2),
      ]));
    }
    // Abos bei jedem Start still wiederherstellen, um Verlängerungen zu erkennen.
    // Fehler (z. B. offline) ignorieren: dann gilt der zwischengespeicherte Stand.
    unawaited(_iap.restorePurchases().catchError((Object _) {}));
  }

  @override
  Future<void> buy(String productId) async {
    final product = _products[productId];
    if (product == null) {
      _emit(_state.copyWith(message: 'Produkt ist im Store noch nicht verfügbar.'));
      return;
    }
    _emit(_state.copyWith(busy: true, clearMessage: true));
    try {
      await _iap.buyNonConsumable(purchaseParam: _purchaseParam(product));
    } catch (e) {
      _emit(_state.copyWith(busy: false, message: 'Kauf fehlgeschlagen: $e'));
    }
  }

  PurchaseParam _purchaseParam(ProductDetails product) {
    if (product is! GooglePlayProductDetails) return PurchaseParam(productDetails: product);
    final old = _androidSubscription;
    final isSub = product.id != ProProducts.lifetime;
    return GooglePlayPurchaseParam(
      productDetails: product,
      offerToken: product.offerToken,
      // Wechsel zwischen Monats- und Jahresabo ersetzt das alte Abo, statt ein zweites abzuschließen.
      changeSubscriptionParam: isSub && old != null && old.productID != product.id
          ? ChangeSubscriptionParam(
              oldPurchaseDetails: old,
              // Monat → Jahr: Restzeit wird angerechnet, sofort Jahresabo.
              // Jahr → Monat: Wechsel erst zum Ende des bezahlten Jahres.
              replacementMode:
                  product.id == ProProducts.yearly ? ReplacementMode.withTimeProration : ReplacementMode.deferred,
            )
          : null,
    );
  }

  /// Google Play liefert je Abo mehrere Einträge (Basis-Abo und Angebote wie die Probezeit).
  /// Ein Angebot mit kostenloser Phase wird nur gelistet, wenn der Nutzer berechtigt ist,
  /// und hat dann Vorrang; sonst gilt das Basis-Abo.
  static bool _preferOffer(ProductDetails candidate, ProductDetails existing) {
    if (candidate is! GooglePlayProductDetails || existing is! GooglePlayProductDetails) return false;
    bool hasTrial(GooglePlayProductDetails p) {
      final i = p.subscriptionIndex;
      final offers = p.productDetails.subscriptionOfferDetails;
      if (i == null || offers == null) return false;
      return offers[i].pricingPhases.any((ph) => ph.priceAmountMicros == 0);
    }

    return hasTrial(candidate) && !hasTrial(existing);
  }

  /// Regulärer Preis, auch wenn das gewählte Angebot mit einer Gratis-Phase beginnt.
  static (String, double?) _basePrice(ProductDetails p) {
    if (p is GooglePlayProductDetails) {
      final i = p.subscriptionIndex;
      final offers = p.productDetails.subscriptionOfferDetails;
      if (i != null && offers != null && offers[i].pricingPhases.isNotEmpty) {
        final last = offers[i].pricingPhases.last;
        return (last.formattedPrice, last.priceAmountMicros / 1000000.0);
      }
    }
    return (p.price, p.rawPrice);
  }

  @override
  Future<void> restore() async {
    _emit(_state.copyWith(busy: true, clearMessage: true));
    try {
      await _iap.restorePurchases();
    } catch (e) {
      _emit(_state.copyWith(busy: false, message: 'Wiederherstellen fehlgeschlagen. Bitte später erneut versuchen.'));
      return;
    }
    Future<void>.delayed(const Duration(seconds: 8), () {
      if (_state.busy) {
        _emit(_state.copyWith(busy: false, message: _state.isPro ? null : 'Keine aktiven Käufe gefunden.'));
      }
    });
  }

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    // Google Play: Eine Wiederherstellung (auch leer) enthält genau die gültigen Käufe.
    if (_android && list.every((p) => p.status == PurchaseStatus.restored)) {
      _androidSubscription = list
          .whereType<GooglePlayPurchaseDetails>()
          .where((p) => p.productID != ProProducts.lifetime)
          .firstOrNull;
      for (final p in list) {
        if (p.pendingCompletePurchase) await _iap.completePurchase(p);
      }
      _emit(androidEntitlementFromRestore(_state, list.map((p) => p.productID), DateTime.now()));
      await _saveCached();
      return;
    }
    DateTime? bestExpiry = _state.expiresAt;
    var lifetime = _state.isPro && _state.expiresAt == null && _state.activeProductId == ProProducts.lifetime;
    String? active = _state.activeProductId;
    for (final p in list) {
      if (p.status == PurchaseStatus.pending) {
        _emit(_state.copyWith(busy: true));
        continue;
      }
      if (p.status == PurchaseStatus.error) {
        _emit(_state.copyWith(busy: false, message: p.error?.message ?? 'Kauf fehlgeschlagen'));
      }
      if (p.status == PurchaseStatus.canceled) {
        _emit(_state.copyWith(busy: false));
      }
      if (p.status == PurchaseStatus.purchased || p.status == PurchaseStatus.restored) {
        if (p.productID == ProProducts.lifetime) {
          lifetime = true;
          active = ProProducts.lifetime;
        } else if (_android) {
          // Google Play meldet bei Abos den ursprünglichen Kaufzeitpunkt; gültig ist es jetzt.
          if (p is GooglePlayPurchaseDetails) _androidSubscription = p;
          final expiry = DateTime.now().add(androidOfflineGrace);
          if (bestExpiry == null || expiry.isAfter(bestExpiry)) bestExpiry = expiry;
          if (!lifetime) active = p.productID;
        } else {
          final ms = int.tryParse(p.transactionDate ?? '');
          final date = ms == null ? DateTime.now() : DateTime.fromMillisecondsSinceEpoch(ms);
          final period = p.productID == ProProducts.yearly ? const Duration(days: 366) : const Duration(days: 31);
          // 3 Tage Kulanz für verspätete Verlängerungen
          final expiry = date.add(period).add(const Duration(days: 3));
          if (bestExpiry == null || expiry.isAfter(bestExpiry)) {
            bestExpiry = expiry;
            if (!lifetime) active = p.productID;
          }
        }
      }
      if (p.pendingCompletePurchase) await _iap.completePurchase(p);
    }
    final isPro = lifetime || (bestExpiry != null && bestExpiry.isAfter(DateTime.now()));
    _emit(_state.copyWith(
      isPro: isPro,
      expiresAt: lifetime ? null : bestExpiry,
      activeProductId: active,
      busy: false,
    ));
    await _saveCached();
  }

  Future<void> _loadCached() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString('${_prefsKey}_product');
    final exp = prefs.getInt('${_prefsKey}_expires');
    if (id == null) return;
    final expires = exp == null ? null : DateTime.fromMillisecondsSinceEpoch(exp);
    final isPro = id == ProProducts.lifetime || (expires != null && expires.isAfter(DateTime.now()));
    _emit(_state.copyWith(isPro: isPro, activeProductId: id, expiresAt: expires));
  }

  Future<void> _saveCached() async {
    final prefs = await SharedPreferences.getInstance();
    if (_state.activeProductId != null) {
      await prefs.setString('${_prefsKey}_product', _state.activeProductId!);
    } else {
      await prefs.remove('${_prefsKey}_product');
    }
    if (_state.expiresAt != null) {
      await prefs.setInt('${_prefsKey}_expires', _state.expiresAt!.millisecondsSinceEpoch);
    } else {
      await prefs.remove('${_prefsKey}_expires');
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _controller.close();
  }
}

/// Pro-Status nach einer Wiederherstellung über Google Play.
///
/// Play listet nur Käufe, die gerade gelten: aktive (auch gekündigte, noch bezahlte) Abos
/// und nicht erstattete Einmalkäufe. Fehlt etwas, das vorher galt, ist Pro vorbei.
@visibleForTesting
PremiumState androidEntitlementFromRestore(PremiumState current, Iterable<String> ownedIds, DateTime now) {
  final owned = ownedIds.toSet();
  if (owned.contains(ProProducts.lifetime)) {
    return PremiumState(
      isPro: true,
      activeProductId: ProProducts.lifetime,
      plans: current.plans,
      storeAvailable: current.storeAvailable,
      message: current.message,
    );
  }
  final sub = [ProProducts.yearly, ProProducts.monthly].where(owned.contains).firstOrNull;
  return PremiumState(
    isPro: sub != null,
    activeProductId: sub,
    expiresAt: sub == null ? null : now.add(StorePremiumBackend.androidOfflineGrace),
    plans: current.plans,
    storeAvailable: current.storeAvailable,
    message: current.busy && sub == null ? 'Keine aktiven Käufe gefunden.' : current.message,
  );
}

/// Vorschau-/Test-Variante ohne Store: "Kaufen" schaltet Pro sofort frei.
class DemoPremiumBackend implements PremiumBackend {
  DemoPremiumBackend({bool startPro = false}) : _state = PremiumState(isPro: startPro, plans: _fallbackPlans());

  final _controller = StreamController<PremiumState>.broadcast();
  PremiumState _state;

  @override
  Stream<PremiumState> get updates => _controller.stream;
  @override
  PremiumState get state => _state;

  void _emit(PremiumState s) {
    _state = s;
    _controller.add(s);
  }

  @override
  Future<void> init() async {}

  @override
  Future<void> buy(String productId) async {
    _emit(_state.copyWith(
      isPro: true,
      activeProductId: productId,
      expiresAt: productId == ProProducts.lifetime ? null : DateTime.now().add(const Duration(days: 365)),
      message: 'Vorschau: Pro freigeschaltet (kein echter Kauf).',
    ));
  }

  @override
  Future<void> restore() async => _emit(_state.copyWith(message: 'Vorschau: nichts wiederherzustellen.'));

  @override
  void dispose() => _controller.close();
}

String _titleFor(String id) => switch (id) {
      ProProducts.monthly => 'Monatlich',
      ProProducts.yearly => 'Jährlich',
      ProProducts.lifetime => 'Einmalkauf',
      _ => id,
    };

List<ProPlan> _fallbackPlans() => [
      for (final id in [ProProducts.yearly, ProProducts.monthly, ProProducts.lifetime])
        ProPlan(
          id: id,
          title: _titleFor(id),
          price: ProProducts.fallbackPrices[id]!,
          rawPrice: double.tryParse(ProProducts.fallbackPrices[id]!.replaceAll(RegExp(r'[^0-9,]'), '').replaceAll(',', '.')),
        ),
    ];

PremiumBackend createDefaultPremiumBackend() =>
    (kIsWeb || defaultTargetPlatform == TargetPlatform.linux) ? DemoPremiumBackend() : StorePremiumBackend();
