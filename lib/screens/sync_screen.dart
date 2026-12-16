import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../services/sync/lan_transfer.dart';
import '../state/providers.dart';
import '../state/sync_controller.dart';
import '../widgets/common.dart';

/// „Sync & andere Geräte“: Abgleich über die eigene Cloud und Übertragung per WLAN.
class SyncScreen extends ConsumerWidget {
  const SyncScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SyncScreen()));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final backend = ref.watch(syncBackendProvider);
    final enabled = ref.watch(settingsProvider.select((s) => s.cloudSync));
    final sync = ref.watch(syncControllerProvider);
    final controller = ref.read(syncControllerProvider.notifier);
    final now = ref.watch(clockProvider)();

    return Scaffold(
      appBar: AppBar(title: const Text('Sync & andere Geräte')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
        children: [
          const SectionTitle('Automatisch abgleichen'),
          if (backend == null)
            const SectionCard(child: Text('Der Abgleich über die Cloud ist auf diesem Gerät nicht verfügbar.'))
          else
            SectionCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [
                SwitchListTile(
                  secondary: Icon(backend.label == 'iCloud' ? Icons.cloud_rounded : Icons.add_to_drive_rounded),
                  title: Text('Mit ${backend.label} abgleichen'),
                  subtitle: Text(backend.label == 'iCloud'
                      ? 'Fänge, Gewässer, Angeltage, Dokumente und Fotos erscheinen auf all deinen Apple-Geräten.'
                      : 'Fänge, Gewässer, Angeltage, Dokumente und Fotos erscheinen auf all deinen Android-Geräten.'),
                  value: enabled,
                  onChanged: sync.running ? null : (v) => v ? _enable(context, ref) : _disable(context, ref, backend.label),
                ),
                if (enabled)
                  ListTile(
                    leading: sync.running
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                        : Icon(sync.error == null ? Icons.check_circle_rounded : Icons.error_rounded,
                            color: sync.error == null ? AppColors.ok : AppColors.danger),
                    title: Text(sync.running
                        ? 'Wird abgeglichen …'
                        : (sync.error ?? (sync.lastSync == null ? 'Noch nicht abgeglichen' : 'Zuletzt abgeglichen ${_ago(sync.lastSync!, now)}'))),
                    trailing: TextButton(
                      onPressed: sync.running ? null : controller.syncNow,
                      child: const Text('Jetzt'),
                    ),
                  ),
              ]),
            ),
          const SizedBox(height: 8),
          Text(
            'Deine Daten bleiben auf diesem Gerät. In ${backend?.label ?? 'der Cloud'} liegt nur eine Kopie '
            'in deinem eigenen Konto, nicht bei uns. Fangfuchs betreibt keinen Server für deine Daten. '
            'Die App funktioniert weiter ohne Netz und gleicht ab, sobald wieder Verbindung besteht.',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          if (!kIsWeb) ...[
            const SectionTitle('Per WLAN übertragen'),
            SectionCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [
                ListTile(
                  leading: const Icon(Icons.qr_code_2_rounded),
                  title: const Text('QR-Code anzeigen'),
                  subtitle: const Text('Auf dem Gerät, das die Daten schon hat'),
                  onTap: () => _host(context, ref),
                ),
                ListTile(
                  leading: const Icon(Icons.qr_code_scanner_rounded),
                  title: const Text('QR-Code scannen'),
                  subtitle: const Text('Auf dem anderen Gerät, auch zwischen iPhone und Android'),
                  onTap: () => _scan(context, ref),
                ),
              ]),
            ),
            const SizedBox(height: 8),
            Text(
              'Beide Geräte müssen im selben WLAN sein. Die Daten gehen direkt von Gerät zu Gerät und werden '
              'zusammengeführt, nichts wird überschrieben. Bei gleichen Einträgen gewinnt die neueste Änderung.',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }

  static String _ago(DateTime t, DateTime now) {
    final d = now.difference(t);
    if (d.inMinutes < 1) return 'gerade eben';
    if (d.inHours < 1) return 'vor ${d.inMinutes} Min.';
    if (t.year == now.year && t.month == now.month && t.day == now.day) return 'heute um ${Fmt.time(t)} Uhr';
    return 'am ${Fmt.dateTime(t)}';
  }

  static Future<void> _enable(BuildContext context, WidgetRef ref) async {
    final error = await ref.read(syncControllerProvider.notifier).enable();
    if (error != null && context.mounted) showSnack(context, error);
  }

  static Future<void> _disable(BuildContext context, WidgetRef ref, String label) async {
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Abgleich ausschalten?'),
        content: Text('Deine Daten auf diesem Gerät bleiben erhalten. Soll auch die Kopie in $label gelöscht werden? '
            'Dann sehen deine anderen Geräte dort keine Daten mehr, ihre eigenen Daten bleiben aber.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen')),
          TextButton(onPressed: () => Navigator.pop(ctx, 'delete'), child: Text('Kopie in $label löschen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'keep'), child: const Text('Nur ausschalten')),
        ],
      ),
    );
    if (choice == null) return;
    final error = await ref.read(syncControllerProvider.notifier).disable(deleteCloudCopy: choice == 'delete');
    if (context.mounted) showSnack(context, error ?? (choice == 'delete' ? 'Ausgeschaltet, Kopie in $label gelöscht.' : 'Abgleich ausgeschaltet.'));
  }

  static Future<void> _host(BuildContext context, WidgetRef ref) async {
    final host = LanHost(ref.read(localSyncStateProvider), photos: ref.read(photoFilesProvider), clock: ref.read(clockProvider));
    final LanInvite invite;
    try {
      invite = await host.start();
    } on LanException catch (e) {
      if (context.mounted) showSnack(context, e.message);
      return;
    } catch (e) {
      if (context.mounted) showSnack(context, 'Übertragung nicht möglich: $e');
      return;
    }
    if (!context.mounted) return;
    final result = await showDialog<LanResult>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        host.done.then((r) {
          if (ctx.mounted) Navigator.pop(ctx, r);
        });
        return AlertDialog(
          title: const Text('Mit dem anderen Gerät scannen'),
          content: SizedBox(
            width: 260,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                color: Colors.white,
                padding: const EdgeInsets.all(8),
                child: QrImageView(data: invite.encode(), size: 240),
              ),
              const SizedBox(height: 12),
              const Text('Öffne auf dem anderen Gerät „Sync & andere Geräte → QR-Code scannen“. '
                  'Lass diese Seite offen, bis die Übertragung fertig ist.'),
            ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen'))],
        );
      },
    );
    await host.stop();
    if (result != null && context.mounted) {
      showSnack(context, 'Fertig: ${result.photosIn + result.photosOut} Fotos übertragen, Daten zusammengeführt.');
    }
  }

  static Future<void> _scan(BuildContext context, WidgetRef ref) async {
    final code = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => const _ScanPage()));
    if (code == null || !context.mounted) return;
    final invite = LanInvite.tryParse(code);
    if (invite == null) {
      showSnack(context, 'Das ist kein Fangfuchs-Code.');
      return;
    }
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AlertDialog(
        content: Row(children: [
          CircularProgressIndicator(),
          SizedBox(width: 16),
          Expanded(child: Text('Daten werden übertragen …')),
        ]),
      ),
    );
    String message;
    try {
      final r = await LanClient(ref.read(localSyncStateProvider), photos: ref.read(photoFilesProvider), clock: ref.read(clockProvider))
          .run(invite);
      message = 'Fertig: ${r.photosIn + r.photosOut} Fotos übertragen, Daten zusammengeführt.';
    } on LanException catch (e) {
      message = e.message;
    } catch (e) {
      message = 'Übertragung fehlgeschlagen: $e';
    }
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      showSnack(context, message);
    }
  }
}

class _ScanPage extends StatefulWidget {
  const _ScanPage();

  @override
  State<_ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<_ScanPage> {
  bool _done = false;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('QR-Code scannen')),
        body: MobileScanner(
          onDetect: (capture) {
            final v = capture.barcodes.map((b) => b.rawValue).whereType<String>().firstOrNull;
            if (v == null || _done) return;
            _done = true;
            Navigator.pop(context, v);
          },
        ),
      );
}
