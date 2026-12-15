import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/federal_state.dart';
import '../models/regulation.dart';

/// Lädt die Regeldaten der Bundesländer aus `assets/regulations/<CODE>.json`.
///
/// Später kann hier zusätzlich eine neuere Version von einem Server geladen
/// werden, ohne dass die App aktualisiert werden muss.
class RegulationRepository {
  RegulationRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  final Map<FederalState, StateRegulation> _cache = {};

  static String assetPath(FederalState s) => 'assets/regulations/${s.code}.json';

  Future<StateRegulation> load(FederalState state) async {
    final cached = _cache[state];
    if (cached != null) return cached;
    final raw = await _bundle.loadString(assetPath(state));
    final reg = StateRegulation.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    _cache[state] = reg;
    return reg;
  }

  Future<Map<FederalState, StateRegulation>> loadAll() async {
    final result = <FederalState, StateRegulation>{};
    for (final s in FederalState.values) {
      result[s] = await load(s);
    }
    return result;
  }
}
