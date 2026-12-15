import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../data/knots.dart';
import '../data/rigs_catalog.dart';
import '../data/species_catalog.dart';
import '../widgets/common.dart';
import '../widgets/fish_icon.dart';
import '../widgets/rig_diagram.dart';
import 'species_detail_screen.dart';

/// Übersicht der gängigen Montagen, gruppiert nach Kategorie.
class RigsScreen extends StatefulWidget {
  const RigsScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RigsScreen()));

  @override
  State<RigsScreen> createState() => _RigsScreenState();
}

class _RigsScreenState extends State<RigsScreen> {
  RigCategory? _filter;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final rigs = rigCatalog.where((r) {
      if (_filter != null && r.category != _filter) return false;
      if (q.isEmpty) return true;
      final fish = speciesForRig(r.id).map((id) => findSpecies(id)?.name ?? '').join(' ');
      return '${r.name} ${r.summary} $fish'.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Montagen')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search_rounded),
              hintText: 'Montage oder Fisch suchen, z. B. „Zander“',
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              ChoiceChip(label: const Text('Alle'), selected: _filter == null, onSelected: (_) => setState(() => _filter = null)),
              for (final c in RigCategory.values) ...[
                const SizedBox(width: 8),
                ChoiceChip(label: Text(c.label), selected: _filter == c, onSelected: (_) => setState(() => _filter = c)),
              ],
            ]),
          ),
          const SizedBox(height: 8),
          if (rigs.isEmpty)
            const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('Keine Montage gefunden.')))
          else
            for (final cat in RigCategory.values)
              if (rigs.any((r) => r.category == cat)) ...[
                SectionTitle(cat.label),
                for (final r in rigs.where((r) => r.category == cat)) RigCard(rig: r),
              ],
        ],
      ),
    );
  }
}

class RigCard extends StatelessWidget {
  const RigCard({super.key, required this.rig, this.reason, this.top = false});
  final Rig rig;

  /// Begründung für eine bestimmte Fischart (im Steckbrief).
  final String? reason;
  final bool top;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fish = speciesForRig(rig.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SectionCard(
        padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
        onTap: () => RigDetailScreen.open(context, rig.id),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 78, child: RigDiagram(rig: rig, compact: true, height: 96)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(child: Text(rig.name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
                    if (top) const Pill('Erste Wahl', color: AppColors.ok),
                  ]),
                  const SizedBox(height: 4),
                  Text(reason ?? rig.summary, style: theme.textTheme.bodyMedium),
                  if (reason == null && fish.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(spacing: 4, runSpacing: 2, children: [
                      for (final id in fish.take(6)) FishIcon(speciesId: id, size: 20),
                      if (fish.length > 6)
                        Text('+${fish.length - 6}', style: theme.textTheme.bodySmall),
                    ]),
                  ],
                  const SizedBox(height: 6),
                  Text('${rig.category.label} · ${rig.difficulty.label}', style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Detailseite einer Montage mit Skizze, Bauanleitung und passenden Fischen.
class RigDetailScreen extends StatelessWidget {
  const RigDetailScreen({super.key, required this.rigId});
  final String rigId;

  static Future<void> open(BuildContext context, String rigId) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => RigDetailScreen(rigId: rigId)));

  @override
  Widget build(BuildContext context) {
    final rig = findRig(rigId);
    if (rig == null) return Scaffold(appBar: AppBar(), body: const Center(child: Text('Unbekannte Montage')));
    final theme = Theme.of(context);
    final fish = speciesForRig(rig.id);
    return Scaffold(
      appBar: AppBar(title: Text(rig.name)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        children: [
          Wrap(spacing: 8, runSpacing: 6, children: [
            Pill(rig.category.label, color: theme.colorScheme.primary),
            Pill(rig.difficulty.label, color: switch (rig.difficulty) {
              RigDifficulty.easy => AppColors.ok,
              RigDifficulty.medium => AppColors.caution,
              RigDifficulty.hard => AppColors.coral,
            }),
          ]),
          const SizedBox(height: 12),
          Text(rig.howItWorks, style: theme.textTheme.bodyLarge),
          const SectionTitle('Aufbau'),
          RigDiagram(rig: rig),
          const SizedBox(height: 8),
          Text('Die Nummern findest du in der Teileliste und in der Anleitung wieder.', style: theme.textTheme.bodySmall),
          const SectionTitle('Das brauchst du'),
          SectionCard(
            child: Column(children: [
              for (var i = 0; i < rig.parts.length; i++) ...[
                if (i > 0) const Divider(height: 20),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  RigNumber(i + 1),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(rig.parts[i].label, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(rig.parts[i].explanation, style: theme.textTheme.bodyMedium),
                    ]),
                  ),
                ]),
              ],
            ]),
          ),
          if (rig.variants.isNotEmpty) ...[
            const SizedBox(height: 10),
            SectionCard(
              color: theme.colorScheme.primary.withValues(alpha: 0.08),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icons.swap_horiz_rounded, size: 20, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  Text('Je nach Gewässer anders', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                ]),
                for (final v in rig.variants) Padding(padding: const EdgeInsets.only(top: 8), child: Text(v)),
              ]),
            ),
          ],
          if (RigCloseUp.available(rig)) ...[
            const SectionTitle('So sitzt der Köder'),
            RigCloseUp(rig: rig),
            const SizedBox(height: 8),
            Text(rig.detail!, style: theme.textTheme.bodyMedium),
          ],
          const SectionTitle('So baust du sie'),
          SectionCard(
            child: Column(children: [
              for (var i = 0; i < rig.steps.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(
                      width: 26,
                      child: Text('${i + 1}.', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: theme.colorScheme.primary)),
                    ),
                    Expanded(child: RigStepText(rig.steps[i])),
                  ]),
                ),
            ]),
          ),
          if (rig.knots.isNotEmpty) ...[
            const SectionTitle('Knoten dafür'),
            SectionCard(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Column(children: [
                for (final id in rig.knots)
                  if (findKnot(id) case final k?)
                    ExpansionTile(
                      shape: const Border(),
                      collapsedShape: const Border(),
                      tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                      childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      leading: Icon(Icons.gesture_rounded, color: theme.colorScheme.primary),
                      title: Text(k.name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                      subtitle: Text(k.use),
                      children: [
                        for (var i = 0; i < k.steps.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              SizedBox(width: 22, child: Text('${i + 1}.', style: const TextStyle(fontWeight: FontWeight.w700))),
                              Expanded(child: Text(k.steps[i])),
                            ]),
                          ),
                        const SizedBox(height: 8),
                        Text('Vor dem Festziehen immer anfeuchten und langsam zuziehen.', style: theme.textTheme.bodySmall),
                      ],
                    ),
              ]),
            ),
          ],
          if (rig.mistakes.isNotEmpty) ...[
            const SectionTitle('Häufige Fehler'),
            for (final m in rig.mistakes)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.error_outline_rounded, size: 18, color: AppColors.coral),
                  const SizedBox(width: 8),
                  Expanded(child: Text(m)),
                ]),
              ),
          ],
          const SectionTitle('Wann sie fängt'),
          for (final w in rig.whenToUse)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.check_circle_rounded, size: 18, color: AppColors.ok),
                const SizedBox(width: 8),
                Expanded(child: Text(w)),
              ]),
            ),
          if (rig.tips.isNotEmpty) ...[
            const SectionTitle('Tipps'),
            for (final t in rig.tips)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.lightbulb_rounded, size: 18, color: AppColors.sun),
                  const SizedBox(width: 8),
                  Expanded(child: Text(t)),
                ]),
              ),
          ],
          if (rig.legalNote != null) ...[
            const SizedBox(height: 12),
            SectionCard(
              color: AppColors.caution.withValues(alpha: 0.12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.gavel_rounded, color: AppColors.caution),
                const SizedBox(width: 10),
                Expanded(child: Text(rig.legalNote!)),
              ]),
            ),
          ],
          if (fish.isNotEmpty) ...[
            const SectionTitle('Fängt vor allem'),
            for (final id in fish)
              if (findSpecies(id) case final s?)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: FishIcon(speciesId: id, size: 30),
                  title: Text(s.name),
                  subtitle: Text(rigsForSpecies(id).firstWhere((r) => r.rigId == rig.id).why),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => SpeciesDetailScreen.open(context, id),
                ),
          ],
        ],
      ),
    );
  }
}

/// Bauschritt, in dem `#3` als Nummer des Bauteils erscheint.
class RigStepText extends StatelessWidget {
  const RigStepText(this.text, {super.key});
  final String text;

  static final _ref = RegExp(r'#(\d+)');

  /// Reiner Text für Vorleser und Suche, z. B. „Wirbel (4)“.
  static String plain(String text) => text.replaceAllMapped(_ref, (m) => '(${m[1]})');

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium;
    final spans = <InlineSpan>[];
    var last = 0;
    for (final m in _ref.allMatches(text)) {
      if (m.start > last) spans.add(TextSpan(text: text.substring(last, m.start)));
      spans.add(WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 1), child: RigNumber(int.parse(m[1]!), size: 19)),
      ));
      last = m.end;
    }
    if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
    return Semantics(
      label: plain(text),
      excludeSemantics: true,
      child: Text.rich(TextSpan(style: style, children: spans)),
    );
  }
}
