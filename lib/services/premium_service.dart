import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart' show ReplacementMode;
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_info.dart';

class ProPlan {
  const ProPlan({required this.id, required this.title, required this.price, this.rawPrice, this.available = true});
  final String id;
  final String title;
  final String price;
  final double? rawPrice;

  /// false, solange der Store das Produkt nicht geliefert hat. Der Preis ist dann der hinterlegte Richtpreis.
  final bool available;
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
    this.messageIsError = false,
    this.messageSeq = 0,
  });

  final bool isPro;

  /// Bei Abos das geschätzte Ablaufdatum, bei Lifetime null.
  final DateTime? expiresAt;
  final String? activeProductId;
  final List<ProPlan> plans;
  final bool storeAvailable;
  final bool busy;
  final String? message;

  /// true: [message] beschreibt einen Fehler (z. B. Kauf nicht möglich) und wird als Dialog gezeigt.
  final bool messageIsError;

  /// Zählt jede neue Meldung hoch, damit auch dieselbe Meldung bei erneutem Tippen wieder erscheint.
  final int messageSeq;

  PremiumState copyWith({
    bool? isPro,
    DateTime? expiresAt,
    String? activeProductId,
    List<ProPlan>? plans,
    bool? storeAvailable,
    bool? busy,
    String? message,
    bool? messageIsError,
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
        messageIsError: message != null ? (messageIsError ?? false) : (clearMessage ? false : this.messageIsError),
        messageSeq: message != null ? messageSeq + 1 : messageSeq,
      );

  /// Neue Fehlermeldung, die die Kaufseite als Dialog zeigt.
  PremiumState withError(String text) => copyWith(busy: false, message: text, messageIsError: true);
}

/// Name des Stores der laufenden Plattform, für Meldungen.
String get storeName =>
    (!kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS))
        ? 'App Store'
        : 'Google Play';

/// Verständlicher Text, wenn der Store ein Produkt nicht liefert.
@visibleForTesting
String productUnavailableText(String productId, {required bool storeReachable}) {
  if (!storeReachable) {
    return '$storeName ist gerade nicht erreichbar. Bitte prüfe die Internetverbindung und ob du bei '
        '$storeName angemeldet bist, und versuche es dann noch einmal.';
  }
  return '„${_titleFor(productId)}“ kann im Moment nicht gekauft werden, weil $storeName das Angebot noch nicht '
      'bereitstellt. Es wurde nichts abgebucht. Bitte versuche es später noch einmal.';
}

/// Verständlicher Text für einen fehlgeschlagenen Kauf. [detail] ist die technische Meldung des Stores.
@visibleForTesting
String purchaseErrorText(String? code, String? detail) {
  final raw = '${code ?? ''} ${detail ?? ''}'.toLowerCase();
  bool has(List<String> words) => words.any(raw.contains);
  if (has(['alreadyowned', 'already_owned'])) {
    return 'Du hast Pro bereits gekauft. Tippe auf „Käufe wiederherstellen“, um es freizuschalten.';
  }
  if (has(['network', 'serviceunavailable', 'service_unavailable', 'servicedisconnected', 'timeout', 'offline'])) {
    return 'Keine Verbindung zu $storeName. Bitte prüfe die Internetverbindung und versuche es noch einmal.';
  }
  if (has(['billingunavailable', 'notallowed', 'not_allowed', 'not allowed'])) {
    return 'Käufe sind auf diesem Gerät gerade nicht möglich, zum Beispiel wegen Bildschirmzeit oder Jugendschutz. '
        'Bitte prüfe die Einstellungen des Geräts.';
  }
  if (has(['duplicate', 'pending'])) {
    return 'Ein früherer Kauf ist noch nicht abgeschlossen. Bitte warte kurz und versuche es dann noch einmal.';
  }
  final info = [code, detail].whereType<String>().where((t) => t.trim().isNotEmpty).join(': ');
  return 'Der Kauf konnte nicht abgeschlossen werden. Bitte versuche es später noch einmal.'
      '${info.isEmpty ? '' : '\n\nMeldung von $storeName: $info'}';
}

/// Kauf-Abwicklung. Tauschbar, damit Tests und die Web-Vorschau ohne Store laufen.
abstract class PremiumBackend {
  Stream<PremiumState> get updates;
  PremiumState get state;
  Future<void> init();
  Future<void> buy(String productId);
  Future<void> restore();

  /// Gleicht den Pro-Status still mit dem Store ab, z. B. nach der Rückkehr in die App.
  /// So wirkt ein Code, der im App Store oder bei Google Play eingelöst wurde, ohne Neustart.
  Future<void> refresh();

  /// Öffnet das Einlösen eines Angebotscodes (Apple) bzw. Aktionscodes (Google Play).
  Future<void> redeemCode();
  void dispose();
}

/// Abwicklung über App Store / Google Play mit dem offiziellen `in_app_purchase`-Plugin.
///
/// Hinweis: Auf iOS gilt das Ablaufdatum, das Apple mit der Transaktion liefert. Das ist wichtig
/// für Angebotscodes, deren Gratis-Zeit vom normalen Abo-Zeitraum abweicht. Google Play liefert beim Wiederherstellen dagegen
/// genau die Käufe, die gerade gültig sind; auf Android ist dieser Abgleich bei
/// jedem Start deshalb maßgeblich (siehe [androidEntitlementFromRestore]).
/// Für den Produktivbetrieb empfiehlt sich Server-seitige Belegprüfung
/// (z. B. RevenueCat), siehe docs/MONETARISIERUNG.md.
class StorePremiumBackend implements PremiumBackend {
  StorePremiumBackend({
    InAppPurchase? iap,
    bool? android,
    Future<void> Function()? showRedeemSheet,
    Future<void> Function()? syncStore,
    Future<bool> Function(Uri url)? openUrl,
  })  : _iap = iap ?? InAppPurchase.instance,
        _showRedeemSheet = showRedeemSheet ?? _appleRedeemSheet,
        _syncStore = syncStore ?? _appleSync,
        _openUrl = openUrl ?? ((url) => launchUrl(url, mode: LaunchMode.externalApplication)),
        _android = android ?? (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  final InAppPurchase _iap;
  final _controller = StreamController<PremiumState>.broadcast();
  StreamSubscription<List<PurchaseDetails>>? _sub;
  PremiumState _state = const PremiumState();
  final Map<String, ProductDetails> _products = {};
  final bool _android;
  final Future<void> Function() _showRedeemSheet;
  final Future<void> Function() _syncStore;
  final Future<bool> Function(Uri url) _openUrl;

  /// Läuft gerade „Käufe wiederherstellen“? Nur dann wird gemeldet, dass nichts gefunden wurde.
  bool _restoring = false;

  /// iOS: Wurde bei diesem Wiederherstellen schon ausdrücklich mit dem App Store abgeglichen?
  bool _synced = false;

  static InAppPurchaseStoreKitPlatformAddition get _apple =>
      InAppPurchase.instance.getPlatformAddition<InAppPurchaseStoreKitPlatformAddition>();
  static Future<void> _appleRedeemSheet() => _apple.presentCodeRedemptionSheet();
  static Future<void> _appleSync() => _apple.sync();

  /// Android: das laufende Abo, nötig für den Wechsel Monat ↔ Jahr ohne Doppelabo.
  GooglePlayPurchaseDetails? _androidSubscription;

  static const _prefsKey = 'pro_entitlement_v1';

  /// Android: so lange gilt ein bestätigtes Abo ohne erneuten Abgleich mit Google Play,
  /// z. B. wenn die App offline gestartet wird.
  static const androidOfflineGrace = Duration(days: 14);

  /// iOS: Kulanz für verspätete Verlängerungen und Offline-Starts.
  static const appleGrace = Duration(days: 3);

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
    _emit(_state.copyWith(plans: _fallbackPlans(available: false)));
    if (await _connect()) {
      // Abos bei jedem Start still wiederherstellen, um Verlängerungen zu erkennen.
      // Fehler (z. B. offline) ignorieren: dann gilt der zwischengespeicherte Stand.
      unawaited(_iap.restorePurchases().catchError((Object _) {}));
    }
  }

  /// Verbindet mit dem Store und lädt die Produkte. Gibt zurück, ob der Store erreichbar ist.
  /// Läuft beim Start und noch einmal beim Kauf, falls ein Produkt fehlt.
  Future<bool> _connect() async {
    bool available;
    try {
      available = await _iap.isAvailable();
    } catch (_) {
      available = false;
    }
    _emit(_state.copyWith(storeAvailable: available));
    if (!available) return false;
    _sub ??= _iap.purchaseStream.listen(_onPurchases, onError: (Object e) {
      _emit(_state.withError(_errorTextFor(e)));
    });
    try {
      final resp = await _iap.queryProductDetails(ProProducts.all);
      for (final p in resp.productDetails) {
        final existing = _products[p.id];
        if (existing == null || _preferOffer(p, existing)) _products[p.id] = p;
      }
    } catch (_) {
      // Bleibt bei den Richtpreisen; der Kauf meldet dann verständlich, dass das Angebot fehlt.
    }
    final fallback = {for (final p in _fallbackPlans(available: false)) p.id: p};
    _emit(_state.copyWith(plans: [
      for (final id in [ProProducts.yearly, ProProducts.monthly, ProProducts.lifetime])
        if (_products[id] case final product?)
          ProPlan(id: id, title: _titleFor(id), price: _basePrice(product).$1, rawPrice: _basePrice(product).$2)
        else
          fallback[id]!,
    ]));
    return true;
  }

  @override
  Future<void> buy(String productId) async {
    var product = _products[productId];
    if (product == null) {
      // Vielleicht war der Store beim Start nicht erreichbar oder das Angebot noch nicht freigegeben: neu laden.
      _emit(_state.copyWith(busy: true, clearMessage: true));
      final reachable = await _connect();
      product = _products[productId];
      if (product == null) {
        _emit(_state.withError(productUnavailableText(productId, storeReachable: reachable)));
        return;
      }
    }
    _emit(_state.copyWith(busy: true, clearMessage: true));
    try {
      final started = await _iap.buyNonConsumable(purchaseParam: _purchaseParam(product));
      if (!started) {
        _emit(_state.withError('Der Kauf konnte nicht gestartet werden. Bitte versuche es später noch einmal.'));
      }
    } catch (e) {
      _emit(_state.withError(_errorTextFor(e)));
    }
  }

  static String _errorTextFor(Object e) => switch (e) {
        PlatformException(:final code, :final message) => purchaseErrorText(code, message),
        IAPError(:final code, :final message) => purchaseErrorText(code, message),
        _ => purchaseErrorText(null, e.toString()),
      };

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
  Future<void> refresh() async {
    // Während eines Kaufs nicht dazwischenfunken: Der Kauf-Dialog von Google Play löst selbst eine Rückkehr aus.
    if (_state.busy) return;
    try {
      if (_sub == null && !await _connect()) return;
      await _iap.restorePurchases();
    } catch (_) {
      // Offline o. Ä.: Der gespeicherte Stand gilt weiter.
    }
  }

  @override
  Future<void> redeemCode() async {
    if (_android) {
      if (!await _tryOpen(AppInfo.redeemUrlGooglePlay)) {
        _emit(_state.withError('Google Play konnte nicht geöffnet werden. Du kannst den Code auch direkt in der '
            'Play-Store-App unter „Zahlungen und Abos“ einlösen.'));
      }
      return; // Der Abgleich läuft bei der Rückkehr in die App.
    }
    try {
      await _showRedeemSheet();
    } catch (_) {
      // Vor iOS 16 gibt es den Dialog nicht: dann im App Store einlösen.
      if (!await _tryOpen(AppInfo.redeemUrlApple)) {
        _emit(_state.withError('Das Einlösen konnte nicht geöffnet werden. Du kannst den Code auch direkt im '
            'App Store einlösen: auf dein Profilbild tippen, dann „Karte oder Code einlösen“.'));
      }
      return;
    }
    await refresh();
  }

  Future<bool> _tryOpen(String url) async {
    try {
      return await _openUrl(Uri.parse(url));
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> restore() async {
    _restoring = true;
    _synced = false;
    _emit(_state.copyWith(busy: true, clearMessage: true));
    try {
      await _iap.restorePurchases();
    } catch (e) {
      _restoring = false;
      _emit(_state.withError('Wiederherstellen fehlgeschlagen. Bitte prüfe die Internetverbindung und versuche es später noch einmal.'));
      return;
    }
    Future<void>.delayed(const Duration(seconds: 8), () {
      // Läuft der Abgleich mit dem App Store, gibt der Nutzer vielleicht gerade sein Passwort ein.
      if (_restoring && !_synced && _state.busy) _finishEmptyRestore();
    });
  }

  /// iOS: Das Gerät kennt keine Käufe. Einmal ausdrücklich mit dem App Store abgleichen
  /// (Apple fragt dabei eventuell nach der Anmeldung) und noch einmal nachsehen.
  Future<void> _syncAndRestore() async {
    try {
      await _syncStore();
      await _iap.restorePurchases();
    } catch (_) {
      // Abgebrochen oder offline.
      _finishEmptyRestore();
    }
  }

  void _finishEmptyRestore() {
    _restoring = false;
    _emit(_state.copyWith(busy: false, message: _state.isPro ? null : 'Keine aktiven Käufe gefunden.'));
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
      // „Nichts gefunden“ nur melden, wenn der Nutzer selbst wiederherstellt; ein laufender Kauf bleibt beschäftigt.
      final purchasing = _state.busy && !_restoring;
      final next = androidEntitlementFromRestore(
          purchasing ? _state.copyWith(busy: false) : _state, list.map((p) => p.productID), DateTime.now());
      _restoring = false;
      _emit(purchasing ? next.copyWith(busy: true) : next);
      await _saveCached();
      return;
    }
    if (list.isEmpty) {
      // iOS: Das Gerät kennt keine gültigen Käufe. Abos laufen über ihr Ablaufdatum aus.
      if (!_restoring) return;
      if (_state.isPro || _synced) {
        _finishEmptyRestore();
      } else {
        _synced = true;
        await _syncAndRestore();
      }
      return;
    }
    // iOS: Eine Wiederherstellung enthält genau die gültigen Käufe mit ihrem echten Ablaufdatum
    // und ersetzt deshalb den gespeicherten Stand.
    final authoritative = !_android && list.every((p) => p.status == PurchaseStatus.restored);
    var lifetime = !authoritative && _state.isPro && _state.activeProductId == ProProducts.lifetime;
    DateTime? bestExpiry = authoritative ? null : _state.expiresAt;
    String? active = authoritative ? null : _state.activeProductId;
    for (final p in list) {
      if (p.status == PurchaseStatus.pending) {
        _emit(_state.copyWith(busy: true));
        continue;
      }
      if (p.status == PurchaseStatus.error) {
        _emit(_state.withError(purchaseErrorText(p.error?.code, p.error?.message)));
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
          final expiry = appleExpiry(p, DateTime.now());
          if (bestExpiry == null || expiry.isAfter(bestExpiry)) {
            bestExpiry = expiry;
            if (!lifetime) active = p.productID;
          }
        }
      }
      if (p.pendingCompletePurchase) await _iap.completePurchase(p);
    }
    final isPro = lifetime || (bestExpiry != null && bestExpiry.isAfter(DateTime.now()));
    _restoring = false;
    // Nicht über copyWith: Beim Einmalkauf muss das Ablaufdatum eines früheren Abos verschwinden.
    _emit(PremiumState(
      isPro: isPro,
      expiresAt: lifetime ? null : bestExpiry,
      activeProductId: active,
      plans: _state.plans,
      storeAvailable: _state.storeAvailable,
      message: _state.message,
      messageIsError: _state.messageIsError,
      messageSeq: _state.messageSeq,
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

/// iOS: bis wann ein Abo gilt, einschließlich Kulanz.
///
/// Maßgeblich ist das Ablaufdatum von Apple. Bei Angebotscodes kann es stark vom normalen Zeitraum
/// abweichen, z. B. sechs Monate gratis auf das Monatsabo. Nur ohne dieses Datum wird geschätzt.
@visibleForTesting
DateTime appleExpiry(PurchaseDetails p, DateTime now) {
  DateTime? parse(String? ms) => switch (int.tryParse(ms ?? '')) {
        final v? => DateTime.fromMillisecondsSinceEpoch(v),
        null => null,
      };
  var end = p is SK2PurchaseDetails ? parse(p.expirationDate) : null;
  end ??= (parse(p.transactionDate) ?? now)
      .add(p.productID == ProProducts.yearly ? const Duration(days: 366) : const Duration(days: 31));
  // Apple listet ein Abo auch nach dem Datum noch als gültig, wenn eine Zahlung nachgeholt wird.
  if (p.status == PurchaseStatus.restored && end.isBefore(now)) end = now;
  return end.add(StorePremiumBackend.appleGrace);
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
      messageIsError: current.messageIsError,
      messageSeq: current.messageSeq,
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
    messageIsError: current.busy && sub == null ? false : current.messageIsError,
    messageSeq: current.busy && sub == null ? current.messageSeq + 1 : current.messageSeq,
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
  Future<void> refresh() async {}

  @override
  Future<void> redeemCode() async => _emit(_state.copyWith(message: 'Vorschau: Codes lassen sich nur in der App einlösen.'));

  @override
  void dispose() => _controller.close();
}

String _titleFor(String id) => switch (id) {
      ProProducts.monthly => 'Monatlich',
      ProProducts.yearly => 'Jährlich',
      ProProducts.lifetime => 'Einmalkauf',
      _ => id,
    };

List<ProPlan> _fallbackPlans({bool available = true}) => [
      for (final id in [ProProducts.yearly, ProProducts.monthly, ProProducts.lifetime])
        ProPlan(
          id: id,
          title: _titleFor(id),
          price: ProProducts.fallbackPrices[id]!,
          rawPrice: double.tryParse(ProProducts.fallbackPrices[id]!.replaceAll(RegExp(r'[^0-9,]'), '').replaceAll(',', '.')),
          available: available,
        ),
    ];

PremiumBackend createDefaultPremiumBackend() =>
    (kIsWeb || defaultTargetPlatform == TargetPlatform.linux) ? DemoPremiumBackend() : StorePremiumBackend();
