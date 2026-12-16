import 'package:fangfuchs/core/app_info.dart';
import 'package:fangfuchs/services/premium_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2027, 1, 10, 12);

  group('Google Play: Pro-Status nach Wiederherstellung', () {
    test('Einmalkauf gilt dauerhaft', () {
      final s = androidEntitlementFromRestore(const PremiumState(), [ProProducts.lifetime, ProProducts.monthly], now);
      expect(s.isPro, isTrue);
      expect(s.activeProductId, ProProducts.lifetime);
      expect(s.expiresAt, isNull);
    });

    test('aktives Abo gilt, unabhängig vom ursprünglichen Kaufdatum', () {
      final s = androidEntitlementFromRestore(const PremiumState(), [ProProducts.monthly], now);
      expect(s.isPro, isTrue);
      expect(s.activeProductId, ProProducts.monthly);
      expect(s.expiresAt, now.add(StorePremiumBackend.androidOfflineGrace));
    });

    test('abgelaufenes Abo fehlt in der Liste und beendet Pro', () {
      final before = PremiumState(isPro: true, activeProductId: ProProducts.yearly, expiresAt: now.add(const Duration(days: 300)));
      final s = androidEntitlementFromRestore(before, const [], now);
      expect(s.isPro, isFalse);
      expect(s.activeProductId, isNull);
      expect(s.expiresAt, isNull);
    });

    test('manuelles Wiederherstellen ohne Käufe meldet das', () {
      final s = androidEntitlementFromRestore(const PremiumState(busy: true), const [], now);
      expect(s.busy, isFalse);
      expect(s.message, 'Keine aktiven Käufe gefunden.');
    });
  });
}
