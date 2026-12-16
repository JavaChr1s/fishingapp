import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_info.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../models/license_document.dart';
import '../services/storage_file_stub.dart' if (dart.library.io) '../services/storage_file_io.dart' as files;
import '../state/providers.dart';
import '../widgets/common.dart';
import '../widgets/photo_image.dart';

/// Fischereischein, Abgabemarke, Angelkarten – digital dabei, mit Ablauf-Erinnerung.
class DocumentsScreen extends ConsumerWidget {
  const DocumentsScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DocumentsScreen()));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final docs = [...ref.watch(documentsProvider)]
      ..sort((a, b) => (a.validUntil ?? DateTime(9999)).compareTo(b.validUntil ?? DateTime(9999)));
    final now = ref.watch(clockProvider)();
    final isPro = ref.watch(isProProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Dokumente')),
      floatingActionButton: isPro
          ? FloatingActionButton.extended(
              heroTag: 'doc-add',
              onPressed: () => _edit(context),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Dokument'),
            )
          : null,
      body: !isPro
          ? const Padding(
              padding: EdgeInsets.all(16),
              child: Align(
                alignment: Alignment.topCenter,
                child: ProLockedCard(feature: ProFeature.documents),
              ),
            )
          : docs.isEmpty
              ? EmptyState(
                  icon: Icons.badge_rounded,
                  title: 'Alles griffbereit',
                  text: 'Leg Fischereischein, Fischereiabgabe und Angelkarten ab. '
                      'Wir erinnern dich rechtzeitig, bevor etwas abläuft.',
                  action: FilledButton.icon(
                    onPressed: () => _edit(context),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Erstes Dokument'),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                  itemCount: docs.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) => _DocCard(doc: docs[i], now: now, onTap: () => _edit(context, docs[i])),
                ),
    );
  }

  Future<void> _edit(BuildContext context, [LicenseDocument? doc]) => Navigator.of(context).push(
        MaterialPageRoute(fullscreenDialog: doc == null, builder: (_) => DocumentEditScreen(existing: doc)),
      );
}

class _DocCard extends StatelessWidget {
  const _DocCard({required this.doc, required this.now, required this.onTap});
  final LicenseDocument doc;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final days = doc.daysLeft(now);
    final (color, label) = doc.isExpired(now)
        ? (AppColors.danger, 'abgelaufen')
        : doc.expiresSoon(now)
            ? (AppColors.caution, 'läuft ${Fmt.relativeDays(days!)} ab')
            : days == null
                ? (Colors.blueGrey, 'unbefristet')
                : (AppColors.ok, 'gültig bis ${Fmt.date(doc.validUntil!)}');
    return SectionCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: Container(
        decoration: BoxDecoration(border: Border(left: BorderSide(color: color, width: 6))),
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            if (doc.photoPath != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: PhotoImage(doc.photoPath!, width: 64, height: 44),
              )
            else
              Icon(Icons.badge_rounded, size: 36, color: theme.colorScheme.primary),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(doc.title, style: theme.textTheme.titleMedium),
                  Text([doc.type.label, if (doc.number != null) 'Nr. ${doc.number}'].join(' · '), style: theme.textTheme.bodySmall),
                  const SizedBox(height: 6),
                  Pill(label, color: color),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DocumentEditScreen extends ConsumerStatefulWidget {
  const DocumentEditScreen({super.key, this.existing});
  final LicenseDocument? existing;

  @override
  ConsumerState<DocumentEditScreen> createState() => _DocumentEditScreenState();
}

class _DocumentEditScreenState extends ConsumerState<DocumentEditScreen> {
  late DocumentType _type = widget.existing?.type ?? DocumentType.fishingLicense;
  late final _title = TextEditingController(text: widget.existing?.title ?? '');
  late final _number = TextEditingController(text: widget.existing?.number ?? '');
  late final _issuer = TextEditingController(text: widget.existing?.issuer ?? '');
  late final _notes = TextEditingController(text: widget.existing?.notes ?? '');
  late DateTime? _validUntil = widget.existing?.validUntil;
  late String? _photo = widget.existing?.photoPath;
  late int _remind = widget.existing?.remindDaysBefore ?? 14;

  @override
  void dispose() {
    _title.dispose();
    _number.dispose();
    _issuer.dispose();
    _notes.dispose();
    super.dispose();
  }

  String? _clean(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    final title = _clean(_title) ?? _type.label;
    final doc = LicenseDocument(
      id: widget.existing?.id ?? newId(),
      type: _type,
      title: title,
      number: _clean(_number),
      issuer: _clean(_issuer),
      validFrom: widget.existing?.validFrom,
      validUntil: _validUntil,
      photoPath: _photo,
      notes: _clean(_notes),
      remindDaysBefore: _remind,
    );
    await ref.read(appDataProvider.notifier).upsertDocument(doc);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _pickPhoto() async {
    final img = await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 2000, imageQuality: 85);
    if (img == null) return;
    final path = await files.persistPhoto(img.path);
    setState(() => _photo = path);
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Neues Dokument' : 'Dokument'),
        actions: [
          if (widget.existing != null)
            IconButton(
              tooltip: 'Löschen',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () async {
                await ref.read(appDataProvider.notifier).deleteDocument(widget.existing!.id);
                if (context.mounted) Navigator.of(context).pop();
              },
            ),
          TextButton(onPressed: _save, child: const Text('Speichern')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final t in DocumentType.values)
              ChoiceChip(label: Text(t.label), selected: _type == t, onSelected: (_) => setState(() => _type = t)),
          ]),
          const SizedBox(height: 16),
          TextField(controller: _title, decoration: InputDecoration(labelText: 'Bezeichnung', hintText: _type.label)),
          const SizedBox(height: 12),
          TextField(controller: _number, decoration: const InputDecoration(labelText: 'Nummer')),
          const SizedBox(height: 12),
          TextField(controller: _issuer, decoration: const InputDecoration(labelText: 'Ausgestellt von', hintText: 'Gemeinde, Verein …')),
          const SizedBox(height: 12),
          SectionCard(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.event_rounded),
                title: Text(_validUntil == null ? 'Gültig bis: unbefristet' : 'Gültig bis ${Fmt.date(_validUntil!)}'),
                trailing: _validUntil == null
                    ? const Icon(Icons.chevron_right_rounded)
                    : IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => setState(() => _validUntil = null)),
                onTap: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _validUntil ?? DateTime(now.year, 12, 31),
                    firstDate: DateTime(now.year - 5),
                    lastDate: DateTime(now.year + 30),
                  );
                  if (d != null) setState(() => _validUntil = d);
                },
              ),
              ListTile(
                leading: const Icon(Icons.notifications_active_rounded),
                title: const Text('Erinnern'),
                trailing: DropdownButton<int>(
                  value: _remind,
                  underline: const SizedBox.shrink(),
                  items: [
                    for (final d in [3, 7, 14, 30, 60]) DropdownMenuItem(value: d, child: Text('$d Tage vorher')),
                  ],
                  onChanged: (v) => setState(() => _remind = v ?? 14),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          if (_photo != null)
            ClipRRect(borderRadius: BorderRadius.circular(18), child: PhotoImage(_photo!, height: 200)),
          TextButton.icon(
            onPressed: _pickPhoto,
            icon: const Icon(Icons.photo_camera_rounded),
            label: Text(_photo == null ? 'Foto aufnehmen' : 'Foto ersetzen'),
          ),
          const SizedBox(height: 8),
          TextField(controller: _notes, maxLines: 3, decoration: const InputDecoration(labelText: 'Notizen')),
          const SizedBox(height: 12),
          Text(
            'Hinweis: Das Foto ersetzt bei einer Kontrolle nicht unbedingt das Original. '
            'Die Daten bleiben nur auf deinem Gerät.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
