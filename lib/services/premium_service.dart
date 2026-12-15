import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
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
/// Hinweis: Ohne eigenen Server wird die Laufzeit von Abos aus dem letzten
/// Transaktionsdatum geschätzt. Für den Produktivbetrieb empfiehlt sich
/// Server-seitige Belegprüfung (z. B. RevenueCat), siehe docs/MONETARISIERUNG.md.
class StorePremiumBackend implements PremiumBackend {
  StorePremiumBackend({InAppPurchase? iap}) : _iap = iap ?? InAppPurchase.instance;

  final InAppPurchase _iap;
  final _controller = StreamController<PremiumState>.broadcast();
  StreamSubscription<List<PurchaseDetails>>? _sub;
  PremiumState _state = const PremiumState();
  final Map<String, ProductDetails> _products = {};

  static const _prefsKey = 'pro_entitlement_v1';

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
      _products[p.id] = p;
    }
    if (_products.isNotEmpty) {
      _emit(_state.copyWith(plans: [
        for (final id in [ProProducts.yearly, ProProducts.monthly, ProProducts.lifetime])
          if (_products[id] != null)
            ProPlan(id: id, title: _titleFor(id), price: _products[id]!.price, rawPrice: _products[id]!.rawPrice),
      ]));
    }
    // Abos bei jedem Start still wiederherstellen, um Verlängerungen zu erkennen.
    unawaited(_iap.restorePurchases());
  }

  @override
  Future<void> buy(String productId) async {
    final product = _products[productId];
    if (product == null) {
      _emit(_state.copyWith(message: 'Produkt ist im Store noch nicht verfügbar.'));
      return;
    }
    _emit(_state.copyWith(busy: true, clearMessage: true));
    await _iap.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: product));
  }

  @override
  Future<void> restore() async {
    _emit(_state.copyWith(busy: true, clearMessage: true));
    await _iap.restorePurchases();
    Future<void>.delayed(const Duration(seconds: 8), () {
      if (_state.busy) {
        _emit(_state.copyWith(busy: false, message: _state.isPro ? null : 'Keine aktiven Käufe gefunden.'));
      }
    });
  }

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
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
    }
    if (_state.expiresAt != null) {
      await prefs.setInt('${_prefsKey}_expires', _state.expiresAt!.millisecondsSinceEpoch);
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _controller.close();
  }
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
