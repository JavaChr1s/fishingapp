import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_info.dart';
import '../core/theme.dart';
import '../data/species_catalog.dart';
import '../models/app_data.dart';
import '../models/federal_state.dart';
import '../services/export_service.dart';
import '../services/review_access.dart';
import '../services/storage_file_stub.dart' if (dart.library.io) '../services/storage_file_io.dart' as files;
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/species_picker.dart';
import 'image_credits_screen.dart';
import 'paywall_screen.dart';
import 'sync_screen.dart';
import '../state/sync_controller.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final notifier = ref.read(appDataProvider.notifier);
    final theme = Theme.of(context);
    final home = FederalState.fromCode(s.homeStateCode);
    return Scaffold(
      appBar: AppBar(title: const Text('Einstellungen')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
        children: [
          const SectionTitle('Profil'),
          SectionCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.person_rounded),
                title: const Text('Dein Name'),
                subtitle: Text(s.anglerName?.isNotEmpty == true ? s.anglerName! : 'für Begrüßung & Fangmeldung'),
                onTap: () async {
                  final name = await _textDialog(context, 'Dein Name', s.anglerName ?? '');
                  if (name != null) await notifier.updateSettings((x) => x.copyWith(anglerName: name.trim()));
                },
              ),
              ListTile(
                leading: const Icon(Icons.flag_rounded),
                title: const Text('Heimat-Bundesland'),
                subtitle: Text(home?.label ?? 'nicht gewählt'),
                onTap: () async {
                  final picked = await showDialog<FederalState>(
                    context: context,
                    builder: (ctx) => SimpleDialog(
                      title: const Text('Heimat-Bundesland'),
                      children: [
                        for (final st in FederalState.values)
                          SimpleDialogOption(onPressed: () => Navigator.pop(ctx, st), child: Text(st.label)),
                      ],
                    ),
                  );
                  if (picked != null) await notifier.updateSettings((x) => x.copyWith(homeStateCode: picked.code));
                },
              ),
              SwitchListTile(
                secondary: const Icon(Icons.my_location_rounded),
                title: const Text('Standort verwenden'),
                subtitle: const Text('Für Wetter, Mondzeiten und Bundesland-Erkennung'),
                value: s.useLocation,
                onChanged: (v) => notifier.updateSettings((x) => x.copyWith(useLocation: v)),
              ),
            ]),
          ),
          const SectionTitle('Lieblingsarten'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final id in s.favoriteSpecies)
              InputChip(
                label: Text(findSpecies(id)?.name ?? id),
                onDeleted: () => notifier.updateSettings(
                    (x) => x.copyWith(favoriteSpecies: x.favoriteSpecies.where((e) => e != id).toList())),
              ),
            ActionChip(
              avatar: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Art hinzufügen'),
              onPressed: () async {
                final id = await pickSpecies(context);
                if (id != null && !s.favoriteSpecies.contains(id)) {
                  await notifier.updateSettings((x) => x.copyWith(favoriteSpecies: [...x.favoriteSpecies, id]));
                }
              },
            ),
          ]),
          const SizedBox(height: 8),
          SectionCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: SwitchListTile(
              secondary: const Icon(Icons.notifications_active_rounded),
              title: const Text('Schonzeit-Erinnerungen'),
              subtitle: const Text('Benachrichtigung, wenn für deine Lieblingsarten eine Schonzeit beginnt oder endet'),
              value: s.seasonReminders,
              onChanged: (v) => notifier.updateSettings((x) => x.copyWith(seasonReminders: v)),
            ),
          ),
          const SectionTitle('Daten & Export'),
          SectionCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.picture_as_pdf_rounded),
                title: const Text('Fangmeldung als PDF'),
                subtitle: const Text('Jahresübersicht für Verein oder Behörde'),
                trailing: ref.watch(isProProvider) ? null : const Icon(Icons.lock_rounded, size: 18),
                onTap: () => _exportPdf(context, ref),
              ),
              ListTile(
                leading: const Icon(Icons.table_chart_rounded),
                title: const Text('Fangbuch als CSV (Excel)'),
                trailing: ref.watch(isProProvider) ? null : const Icon(Icons.lock_rounded, size: 18),
                onTap: () => _exportCsv(context, ref),
              ),
              ListTile(
                leading: const Icon(Icons.sync_rounded),
                title: const Text('Sync & andere Geräte'),
                subtitle: Text(s.cloudSync ? 'Abgleich ist eingeschaltet' : 'iCloud/Google Drive oder per WLAN – kostenlos'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => SyncScreen.open(context),
              ),
              ListTile(
                leading: const Icon(Icons.backup_rounded),
                title: const Text('Datensicherung erstellen'),
                subtitle: const Text('Fänge, Gewässer, Dokumente und Fotos in einer Datei – kostenlos'),
                onTap: () => _backup(context, ref),
              ),
              ListTile(
                leading: const Icon(Icons.restore_rounded),
                title: const Text('Datensicherung wiederherstellen'),
                subtitle: const Text('Zum Beispiel auf einem neuen Gerät'),
                onTap: () => _restore(context, ref),
              ),
            ]),
          ),
          const SectionTitle('Rechtliches'),
          SectionCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.gavel_rounded),
                title: const Text('Haftungsausschluss'),
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Ohne Gewähr'),
                    content: const Text(
                      'Die Regeln wurden sorgfältig aus den Landesfischereigesetzen und -verordnungen zusammengestellt. '
                      'Gesetze ändern sich, und Gewässerordnungen bzw. Erlaubnisscheine können strengere Vorgaben machen. '
                      'Verbindlich sind allein die amtlichen Texte. Die App ersetzt keine Rechtsberatung.',
                    ),
                    actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.privacy_tip_rounded),
                title: const Text('Datenschutz'),
                subtitle: const Text('Deine Fänge und Spots bleiben auf deinem Gerät.'),
                onTap: () => launchUrl(Uri.parse(AppInfo.privacyUrl)),
              ),
              ListTile(
                leading: const Icon(Icons.mail_rounded),
                title: const Text('Fehler melden / Feedback'),
                subtitle: const Text(AppInfo.supportEmail),
                onTap: () => launchUrl(Uri(scheme: 'mailto', path: AppInfo.supportEmail, query: 'subject=${AppInfo.name} Feedback')),
              ),
              const ListTile(
                leading: Icon(Icons.info_outline_rounded),
                title: Text('Datenquellen'),
                subtitle: Text('Wetter: Deutscher Wetterdienst via Bright Sky · Karte: © OpenStreetMap-Mitwirkende'),
              ),
              if (ReviewAccess.offered && !ref.watch(isProProvider))
                ListTile(
                  leading: const Icon(Icons.vpn_key_rounded),
                  title: const Text('Zugangscode einlösen'),
                  subtitle: const Text('Für App-Prüfer und Tester'),
                  onTap: () => _redeemReviewCode(context, ref),
                ),
              ListTile(
                leading: const Icon(Icons.image_rounded),
                title: const Text('Bildnachweise'),
                subtitle: const Text('Herkunft und Lizenzen der Fischtafeln'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => ImageCreditsScreen.open(context),
              ),
            ]),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
            onPressed: () => _deleteAll(context, ref),
            icon: const Icon(Icons.delete_forever_rounded),
            label: const Text('Alle Daten löschen'),
          ),
          const SizedBox(height: 12),
          Center(child: Text('${AppInfo.name} · ${AppInfo.tagline}', style: theme.textTheme.bodySmall)),
        ],
      ),
    );
  }

  static Future<void> _redeemReviewCode(BuildContext context, WidgetRef ref) async {
    final code = await _textDialog(context, 'Zugangscode einlösen', '');
    if (code == null || code.trim().isEmpty || !context.mounted) return;
    final ok = await ref.read(premiumProvider.notifier).redeemReviewCode(code);
    if (!context.mounted) return;
    showSnack(context, ok ? 'Pro ist auf diesem Gerät freigeschaltet.' : 'Dieser Code ist nicht gültig.');
  }

  static Future<String?> _textDialog(BuildContext context, String title, String initial) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, autofocus: true, textCapitalization: TextCapitalization.words),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('OK')),
        ],
      ),
    );
  }

  static Future<void> _shareBytes(BuildContext context, List<int> bytes, String name, String mime) async {
    try {
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(Uint8List.fromList(bytes), mimeType: mime, name: name)],
        fileNameOverrides: [name],
        subject: name,
      ));
    } catch (e) {
      if (context.mounted) showSnack(context, 'Teilen nicht möglich: $e');
    }
  }

  static Future<void> _exportPdf(BuildContext context, WidgetRef ref) async {
    if (!ref.read(isProProvider)) {
      await PaywallScreen.open(context, highlight: ProFeature.export);
      return;
    }
    final catches = ref.read(catchesProvider);
    final years = {for (final c in catches) c.time.year, ref.read(clockProvider)().year}.toList()..sort((a, b) => b.compareTo(a));
    final year = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Fangmeldung für'),
        children: [for (final y in years) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, y), child: Text('$y'))],
      ),
    );
    if (year == null) return;
    final settings = ref.read(settingsProvider);
    final license = ref.read(documentsProvider).where((d) => d.type.name == 'fishingLicense').firstOrNull;
    final bytes = await const ExportService().fangmeldungPdf(
      catches: catches,
      spots: ref.read(spotMapProvider),
      year: year,
      anglerName: settings.anglerName,
      licenseNumber: license?.number,
    );
    if (context.mounted) await _shareBytes(context, bytes, 'Fangmeldung_$year.pdf', 'application/pdf');
  }

  static Future<void> _exportCsv(BuildContext context, WidgetRef ref) async {
    if (!ref.read(isProProvider)) {
      await PaywallScreen.open(context, highlight: ProFeature.export);
      return;
    }
    final csv = const ExportService().toCsv(ref.read(catchesProvider), ref.read(spotMapProvider));
    await _shareBytes(context, utf8.encode(csv), 'Fangbuch.csv', 'text/csv');
  }

  static Future<void> _backup(BuildContext context, WidgetRef ref) async {
    final data = ref.read(appDataProvider).value;
    if (data == null) return;
    final json = ref.read(appRepositoryProvider).exportJson(data);
    final d = ref.read(clockProvider)();
    final base = '${AppInfo.name}_Backup_${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    if (kIsWeb) {
      // Web-Vorschau: kein Dateisystem, deshalb nur die Daten ohne Fotos.
      await _shareBytes(context, utf8.encode(json), '$base.json', 'application/json');
      return;
    }
    try {
      final name = '$base.zip';
      final result = await files.createBackupFile(name, json, [
        for (final c in data.catches) ...c.photos,
        for (final doc in data.documents) ?doc.photoPath,
      ]);
      await SharePlus.instance.share(ShareParams(
        files: [XFile(result.path, mimeType: 'application/zip', name: name)],
        fileNameOverrides: [name],
        subject: name,
      ));
      if (!context.mounted) return;
      showSnack(
        context,
        result.missing > 0
            ? 'Sicherung mit ${result.photos} Fotos erstellt. ${result.missing} Fotos fehlten auf dem Gerät.'
            : 'Sicherung mit ${result.photos} ${result.photos == 1 ? 'Foto' : 'Fotos'} erstellt.',
      );
    } catch (e) {
      if (context.mounted) showSnack(context, 'Sicherung nicht möglich: $e');
    }
  }

  static Future<void> _restore(BuildContext context, WidgetRef ref) async {
    try {
      final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['zip', 'json']);
      if (file == null) return;
      // Neue Sicherungen sind ZIP-Dateien mit Fotos, ältere reine JSON-Dateien.
      String? zipPath;
      final String text;
      if (file.name.toLowerCase().endsWith('.zip')) {
        zipPath = file.path ?? await files.writeExportFile('restore.zip', await file.readAsBytes());
        text = await files.readBackupJson(zipPath);
      } else {
        text = utf8.decode(await file.readAsBytes());
      }
      final data = ref.read(appRepositoryProvider).importJson(text);
      if (!context.mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Sicherung wiederherstellen?'),
          content: Text('${data.catches.length} Fänge, ${data.spots.length} Gewässer und ${data.documents.length} Dokumente. '
              'Deine aktuellen Daten werden ersetzt.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Wiederherstellen')),
          ],
        ),
      );
      if (ok == true) {
        final photos = zipPath == null ? null : await files.restoreBackupPhotos(zipPath);
        // Mit eingeschaltetem Abgleich: zusammenführen statt in der Cloud zu löschen, was in der Sicherung fehlt.
        await ref.read(syncControllerProvider.notifier).forgetLastSync();
        final keep = ref.read(settingsProvider);
        await ref.read(appDataProvider.notifier).replaceAll(
            data.copyWith(settings: data.settings.copyWith(cloudSync: keep.cloudSync, syncHintShown: keep.syncHintShown)));
        if (context.mounted) {
          showSnack(
            context,
            photos == null
                ? 'Sicherung wiederhergestellt. Diese ältere Sicherung enthält keine Fotos.'
                : 'Sicherung mit $photos ${photos == 1 ? 'Foto' : 'Fotos'} wiederhergestellt.',
          );
        }
      }
    } catch (e) {
      if (context.mounted) showSnack(context, 'Die Datei ist keine gültige ${AppInfo.name}-Sicherung.');
    }
  }

  static Future<void> _deleteAll(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Wirklich alles löschen?'),
        content: const Text('Alle Fänge, Gewässer, Dokumente und Einstellungen werden unwiderruflich gelöscht. '
            'Erstelle vorher eine Datensicherung.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Alles löschen'),
          ),
        ],
      ),
    );
    if (ok == true) {
      // Sonst würde der Abgleich die Löschung auf alle Geräte übertragen oder die Daten zurückholen.
      // Darum wird er ausgeschaltet; die Kopie in der Cloud löscht die App nur auf Wunsch mit.
      final backend = ref.read(syncBackendProvider);
      if (ref.read(settingsProvider).cloudSync && backend != null) {
        if (!context.mounted) return;
        final label = backend.label;
        final cloud = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('Auch die Kopie in $label löschen?'),
            content: Text('Der Abgleich wird ausgeschaltet. Soll auch die Kopie deines Fangbuchs in $label gelöscht werden? '
                'Deine anderen Geräte behalten ihre eigenen Daten.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen')),
              TextButton(onPressed: () => Navigator.pop(ctx, 'keep'), child: const Text('Nur auf diesem Gerät')),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
                onPressed: () => Navigator.pop(ctx, 'delete'),
                child: Text('Auch in $label löschen'),
              ),
            ],
          ),
        );
        if (cloud == null) return;
        final error = await ref.read(syncControllerProvider.notifier).disable(deleteCloudCopy: cloud == 'delete');
        if (error != null && context.mounted) showSnack(context, 'Kopie in $label nicht gelöscht: $error');
      }
      await ref.read(appDataProvider.notifier).replaceAll(const AppData());
      if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    }
  }
}
