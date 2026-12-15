import '../data/species_catalog.dart';
import '../models/regulation.dart';

enum FindingLevel {
  /// Verstoß gegen eine Regel: Fisch muss zurückgesetzt werden.
  violation,

  /// Gilt nur unter einer Bedingung oder ist unsicher: bitte selbst prüfen.
  caution,

  /// Reine Information.
  info,
}

class RuleFinding {
  const RuleFinding(this.level, this.title, [this.detail]);
  final FindingLevel level;
  final String title;
  final String? detail;

  @override
  String toString() => '[$level] $title${detail != null ? ' – $detail' : ''}';
}

enum CheckStatus {
  /// Entnahme nach den hinterlegten Regeln erlaubt.
  allowed,

  /// Mindestens eine bedingte oder unsichere Regel – Hinweis anzeigen.
  caution,

  /// Schonzeit, Untermaß, Übermaß, ganzjährig geschont oder Tageslimit erreicht.
  mustRelease,

  /// Keine Regeln für diese Art hinterlegt.
  noRules,
}

class RuleCheckResult {
  const RuleCheckResult({
    required this.status,
    required this.findings,
    required this.rules,
  });

  final CheckStatus status;
  final List<RuleFinding> findings;

  /// Alle berücksichtigten Regeln (Landes- und Gewässerregeln).
  final List<SpeciesRule> rules;

  List<RuleFinding> get violations => findings.where((f) => f.level == FindingLevel.violation).toList();

  String get headline => switch (status) {
        CheckStatus.allowed => 'Entnahme erlaubt',
        CheckStatus.caution => 'Bitte prüfen',
        CheckStatus.mustRelease => 'Zurücksetzen!',
        CheckStatus.noRules => 'Keine Regel hinterlegt',
      };
}

/// Prüft einen Fang gegen Landes- und eigene Gewässerregeln.
///
/// Die Funktion ist rein (ohne Seiteneffekte) und damit gut testbar.
class RuleChecker {
  const RuleChecker();

  RuleCheckResult check({
    required String speciesId,
    required DateTime date,
    double? lengthCm,
    StateRegulation? regulation,
    WaterType water = WaterType.all,
    List<SpeciesRule> waterRules = const [],
    String? waterName,
    int keptTodaySameSpecies = 0,

    /// Bei `false` gibt es ohne Länge keinen Hinweis „bitte messen“. Für
    /// Übersichten ohne konkreten Fang (z. B. den Steckbrief im Lexikon).
    bool askForLength = true,
  }) {
    final findings = <RuleFinding>[];
    final stateRules = regulation?.rulesFor(speciesId, water: water) ?? const <SpeciesRule>[];
    final ownRules = waterRules.where((r) => r.speciesId == speciesId).toList();
    final all = [...stateRules, ...ownRules];
    final speciesName = findSpecies(speciesId)?.name ?? speciesId;

    if (all.isEmpty) {
      final where = regulation == null ? 'ohne gewähltes Bundesland' : 'in ${regulation.state.label}';
      return RuleCheckResult(
        status: CheckStatus.noRules,
        rules: const [],
        findings: [
          RuleFinding(
            FindingLevel.info,
            'Für $speciesName ist $where keine Schonzeit und kein Mindestmaß hinterlegt.',
            'Gewässer- und Vereinsordnungen können trotzdem Regeln vorgeben.',
          ),
        ],
      );
    }

    for (final rule in all) {
      final isOwn = ownRules.contains(rule);
      final source = isOwn ? (waterName != null ? 'Gewässerregel $waterName' : 'Gewässerregel') : _refText(rule, regulation);
      if (rule.isConditional) {
        _checkConditional(rule, date, lengthCm, findings, source);
      } else {
        _checkHard(rule, date, lengthCm, keptTodaySameSpecies, findings, source, askForLength);
      }
      if (rule.uncertain && !isOwn) {
        findings.add(RuleFinding(
          FindingLevel.caution,
          'Regel noch nicht amtlich bestätigt',
          '${rule.summary()} – bitte mit der aktuellen Verordnung abgleichen.',
        ));
      }
      if (rule.note != null && rule.note!.isNotEmpty) {
        findings.add(RuleFinding(FindingLevel.info, rule.note!, source));
      }
    }

    _upcomingSeasonHint(all.where((r) => !r.isConditional), date, findings);

    if (findings.isEmpty) {
      findings.add(RuleFinding(
        FindingLevel.info,
        'Heute keine Schonzeit',
        all.map((r) => r.summary()).toSet().join(' · '),
      ));
    }

    final status = findings.any((f) => f.level == FindingLevel.violation)
        ? CheckStatus.mustRelease
        : findings.any((f) => f.level == FindingLevel.caution)
            ? CheckStatus.caution
            : CheckStatus.allowed;

    findings.sort((a, b) => a.level.index.compareTo(b.level.index));
    return RuleCheckResult(status: status, findings: _dedupe(findings), rules: all);
  }

  void _checkHard(SpeciesRule rule, DateTime date, double? lengthCm, int keptToday,
      List<RuleFinding> out, String source, bool askForLength) {
    if (rule.protectedYearRound) {
      out.add(RuleFinding(FindingLevel.violation, 'Ganzjährig geschont', source));
    }
    for (final season in rule.closedSeasons) {
      if (season.contains(date)) {
        final end = season.endsAfter(date);
        out.add(RuleFinding(
          FindingLevel.violation,
          'Schonzeit bis ${_date(end)}',
          'Schonzeit ${season.format()} · $source',
        ));
      }
    }
    if (rule.minCm != null) {
      if (lengthCm == null) {
        if (askForLength) {
          out.add(RuleFinding(FindingLevel.caution, 'Mindestmaß ${_cm(rule.minCm!)} cm – bitte messen',
              'Länge eintragen, um zu prüfen · $source'));
        }
      } else if (lengthCm < rule.minCm!) {
        out.add(RuleFinding(
          FindingLevel.violation,
          'Untermaßig: ${_cm(lengthCm)} cm < ${_cm(rule.minCm!)} cm',
          'Mindestmaß ${_cm(rule.minCm!)} cm · $source',
        ));
      }
    }
    if (rule.maxCm != null && lengthCm != null && lengthCm > rule.maxCm!) {
      out.add(RuleFinding(
        FindingLevel.violation,
        'Über dem Entnahmefenster: ${_cm(lengthCm)} cm > ${_cm(rule.maxCm!)} cm',
        'Große Laichfische bitte zurücksetzen · $source',
      ));
    }
    if (rule.dailyLimit != null) {
      if (keptToday >= rule.dailyLimit!) {
        out.add(RuleFinding(
          FindingLevel.violation,
          'Tageslimit erreicht (${rule.dailyLimit} Stück)',
          'Heute schon $keptToday entnommen · $source',
        ));
      } else {
        out.add(RuleFinding(
          FindingLevel.info,
          'Tageslimit: ${rule.dailyLimit} Stück',
          'Heute entnommen: $keptToday · $source',
        ));
      }
    }
  }

  void _checkConditional(SpeciesRule rule, DateTime date, double? lengthCm, List<RuleFinding> out, String source) {
    final problems = <String>[];
    if (rule.protectedYearRound) problems.add('ganzjährig geschont');
    if (rule.isClosedOn(date)) problems.add('heute Schonzeit');
    if (rule.minCm != null && lengthCm != null && lengthCm < rule.minCm!) {
      problems.add('untermaßig (${_cm(rule.minCm!)} cm)');
    }
    if (rule.maxCm != null && lengthCm != null && lengthCm > rule.maxCm!) {
      problems.add('über ${_cm(rule.maxCm!)} cm');
    }
    if (problems.isNotEmpty) {
      out.add(RuleFinding(
        FindingLevel.caution,
        'Gilt ${rule.condition}: ${problems.join(', ')}',
        '${rule.summary()} · $source',
      ));
    } else {
      out.add(RuleFinding(FindingLevel.info, 'Sonderregel ${rule.condition}', '${rule.summary()} · $source'));
    }
  }

  void _upcomingSeasonHint(Iterable<SpeciesRule> rules, DateTime date, List<RuleFinding> out) {
    for (final rule in rules) {
      for (final season in rule.closedSeasons) {
        if (season.contains(date)) continue;
        final start = season.nextStart(date);
        final days = DateTime(start.year, start.month, start.day)
            .difference(DateTime(date.year, date.month, date.day))
            .inDays;
        if (days > 0 && days <= 14) {
          out.add(RuleFinding(
            FindingLevel.info,
            days == 1 ? 'Schonzeit beginnt morgen' : 'Schonzeit beginnt in $days Tagen',
            'ab ${_date(start)}',
          ));
        }
      }
    }
  }

  static List<RuleFinding> _dedupe(List<RuleFinding> list) {
    final seen = <String>{};
    return [
      for (final f in list)
        if (seen.add('${f.level}|${f.title}')) f,
    ];
  }

  static String _refText(SpeciesRule rule, StateRegulation? reg) {
    final state = reg?.state.code ?? '';
    return rule.ref != null ? '$state ${rule.ref}'.trim() : state;
  }

  static String _cm(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  static String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
}

/// Status einer Art an einem Tag für Übersichten ("Was ist heute offen?").
enum SeasonStatus { open, closed, protectedYearRound, conditional }

class SpeciesDayStatus {
  const SpeciesDayStatus(this.speciesId, this.status, this.rules, {this.closedUntil, this.nextClosedStart});
  final String speciesId;
  final SeasonStatus status;
  final List<SpeciesRule> rules;
  final DateTime? closedUntil;
  final DateTime? nextClosedStart;

  double? get minCm {
    final values = rules.where((r) => !r.isConditional && r.minCm != null).map((r) => r.minCm!);
    return values.isEmpty ? null : values.reduce((a, b) => a > b ? a : b);
  }
}

class SeasonOverview {
  const SeasonOverview();

  List<SpeciesDayStatus> forDay(StateRegulation reg, DateTime date, {WaterType water = WaterType.all}) {
    final result = <SpeciesDayStatus>[];
    for (final id in reg.speciesIds) {
      final rules = reg.rulesFor(id, water: water);
      if (rules.isEmpty) continue;
      final hard = rules.where((r) => !r.isConditional).toList();
      if (hard.any((r) => r.protectedYearRound)) {
        result.add(SpeciesDayStatus(id, SeasonStatus.protectedYearRound, rules));
        continue;
      }
      DateTime? closedUntil;
      DateTime? nextStart;
      for (final r in hard) {
        for (final s in r.closedSeasons) {
          if (s.contains(date)) {
            final end = s.endsAfter(date);
            if (closedUntil == null || end.isAfter(closedUntil)) closedUntil = end;
          } else {
            final start = s.nextStart(date);
            if (nextStart == null || start.isBefore(nextStart)) nextStart = start;
          }
        }
      }
      final status = closedUntil != null
          ? SeasonStatus.closed
          : hard.isEmpty
              ? SeasonStatus.conditional
              : SeasonStatus.open;
      result.add(SpeciesDayStatus(id, status, rules, closedUntil: closedUntil, nextClosedStart: nextStart));
    }
    result.sort((a, b) {
      final sa = findSpecies(a.speciesId);
      final sb = findSpecies(b.speciesId);
      return (sa?.name ?? a.speciesId).compareTo(sb?.name ?? b.speciesId);
    });
    return result;
  }
}
