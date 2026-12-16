import '../models/species.dart';
import '../services/bite_forecast.dart';
import 'species_catalog.dart';

/// Beißverhalten je Art für die Beißprognose. Erfahrungswerte aus der
/// Angelliteratur, bewusst grob: Saison je Monat (Jan–Dez), Wohlfühltemperatur
/// (Luft), Dämmerung, Nacht, Lichtscheu und Luftdruck-Empfindlichkeit.
/// Arten ohne eigenen Eintrag erben das Profil ihrer Gruppe; geschützte Arten,
/// Neunaugen und Krebse bekommen keine Prognose.
const Map<String, SpeciesBiteProfile> speciesBiteProfiles = {
  'hecht': SpeciesBiteProfile(
      season: [0.6, 0.5, 0.4, 0.4, 0.6, 0.6, 0.5, 0.6, 0.8, 1.0, 1.0, 0.8],
      minTempC: 3, maxTempC: 20, twilight: 1.0, pressure: 1.3),
  'zander': SpeciesBiteProfile(
      season: [0.5, 0.4, 0.4, 0.4, 0.5, 0.7, 0.8, 0.9, 1.0, 1.0, 0.8, 0.6],
      minTempC: 6, maxTempC: 24, twilight: 1.4, night: 8, lightShy: true, pressure: 1.2),
  'barsch': SpeciesBiteProfile(
      season: [0.5, 0.4, 0.5, 0.5, 0.7, 0.9, 1.0, 1.0, 1.0, 0.9, 0.7, 0.5],
      minTempC: 8, maxTempC: 25, twilight: 0.8, night: -6),
  'wels': SpeciesBiteProfile(
      season: [0.1, 0.1, 0.2, 0.4, 0.7, 0.9, 1.0, 1.0, 0.8, 0.5, 0.2, 0.1],
      minTempC: 15, maxTempC: 30, night: 14, lightShy: true, pressure: 0.8),
  'rapfen': SpeciesBiteProfile(
      season: [0.2, 0.2, 0.4, 0.6, 0.8, 1.0, 1.0, 1.0, 0.9, 0.7, 0.4, 0.2],
      minTempC: 12, maxTempC: 26, twilight: 1.2, night: -6, pressure: 0.8),
  'quappe': SpeciesBiteProfile(
      season: [1.0, 1.0, 0.8, 0.5, 0.3, 0.2, 0.1, 0.1, 0.3, 0.6, 0.9, 1.0],
      minTempC: -5, maxTempC: 10, twilight: 0.6, night: 14, lightShy: true, pressure: 0.6),
  'aal': SpeciesBiteProfile(
      season: [0.0, 0.0, 0.1, 0.3, 0.7, 0.9, 1.0, 1.0, 0.9, 0.6, 0.2, 0.0],
      minTempC: 14, maxTempC: 28, twilight: 0.8, night: 16, lightShy: true),
  'bachforelle': SpeciesBiteProfile(
      season: [0.2, 0.2, 0.5, 0.9, 1.0, 0.9, 0.7, 0.6, 0.8, 0.6, 0.3, 0.2],
      minTempC: 5, maxTempC: 18, night: -4, lightShy: true),
  'regenbogenforelle': SpeciesBiteProfile(
      season: [0.7, 0.7, 0.8, 0.9, 0.9, 0.7, 0.5, 0.5, 0.7, 0.9, 0.9, 0.8],
      minTempC: 3, maxTempC: 19, twilight: 0.8, night: -6, lightShy: true),
  'aesche': SpeciesBiteProfile(
      season: [0.5, 0.4, 0.3, 0.3, 0.6, 0.8, 0.9, 0.9, 1.0, 1.0, 0.8, 0.6],
      minTempC: 3, maxTempC: 17, twilight: 0.6, night: -6),
  'meerforelle': SpeciesBiteProfile(
      season: [0.8, 0.8, 1.0, 1.0, 0.8, 0.5, 0.4, 0.4, 0.6, 0.8, 0.8, 0.8],
      minTempC: 0, maxTempC: 15, twilight: 1.2, night: 6, lightShy: true),
  'karpfen': SpeciesBiteProfile(
      season: [0.2, 0.2, 0.4, 0.6, 0.8, 0.9, 1.0, 1.0, 0.9, 0.7, 0.4, 0.2],
      minTempC: 13, maxTempC: 28, night: 8, pressure: 0.6),
  'schleie': SpeciesBiteProfile(
      season: [0.1, 0.1, 0.2, 0.5, 0.9, 1.0, 1.0, 0.9, 0.6, 0.3, 0.1, 0.1],
      minTempC: 15, maxTempC: 28, twilight: 1.3, night: 4, lightShy: true, pressure: 0.7),
  'blei': SpeciesBiteProfile(
      season: [0.3, 0.3, 0.4, 0.6, 0.8, 0.9, 1.0, 1.0, 0.9, 0.7, 0.5, 0.3],
      minTempC: 10, maxTempC: 26, night: 8, lightShy: true, pressure: 0.8),
  'rotauge': SpeciesBiteProfile(
      season: [0.6, 0.6, 0.7, 0.8, 0.8, 0.8, 0.8, 0.8, 0.9, 0.9, 0.8, 0.7],
      minTempC: 4, maxTempC: 24, twilight: 0.8, night: -4, pressure: 0.8),
  'doebel': SpeciesBiteProfile(
      season: [0.4, 0.4, 0.5, 0.6, 0.8, 1.0, 1.0, 1.0, 0.9, 0.8, 0.6, 0.4],
      minTempC: 6, maxTempC: 26),
  'barbe': SpeciesBiteProfile(
      season: [0.2, 0.2, 0.3, 0.4, 0.6, 0.9, 1.0, 1.0, 0.9, 0.7, 0.4, 0.2],
      minTempC: 12, maxTempC: 26, twilight: 1.2, night: 8, lightShy: true),
  'dorsch': SpeciesBiteProfile(
      season: [1.0, 1.0, 0.9, 0.7, 0.5, 0.4, 0.4, 0.5, 0.7, 0.9, 1.0, 1.0],
      minTempC: -2, maxTempC: 15, twilight: 0.8),
  'hornhecht': SpeciesBiteProfile(
      season: [0.0, 0.0, 0.1, 0.6, 1.0, 0.8, 0.4, 0.2, 0.1, 0.0, 0.0, 0.0],
      minTempC: 8, maxTempC: 22, twilight: 0.6, night: -8),
  'makrele': SpeciesBiteProfile(
      season: [0.0, 0.0, 0.0, 0.0, 0.2, 0.6, 1.0, 1.0, 0.8, 0.3, 0.0, 0.0],
      minTempC: 12, maxTempC: 25, night: -8),
  'scholle': _flatfish,
  'flunder': _flatfish,
  'kliesche': _flatfish,
};

const _flatfish = SpeciesBiteProfile(
    season: [0.6, 0.6, 0.7, 0.8, 0.9, 0.9, 0.8, 0.8, 0.9, 1.0, 0.9, 0.7],
    minTempC: 2, maxTempC: 20, twilight: 0.6, night: 6);

const Map<SpeciesGroup, SpeciesBiteProfile> _groupProfiles = {
  SpeciesGroup.predator: SpeciesBiteProfile(
      season: [0.5, 0.4, 0.5, 0.5, 0.7, 0.9, 1.0, 1.0, 1.0, 0.9, 0.7, 0.5],
      minTempC: 6, maxTempC: 24, pressure: 1.1),
  SpeciesGroup.salmonid: SpeciesBiteProfile(
      season: [0.4, 0.4, 0.6, 0.9, 1.0, 0.9, 0.7, 0.6, 0.8, 0.8, 0.5, 0.4],
      minTempC: 3, maxTempC: 18, night: -4, lightShy: true),
  SpeciesGroup.peaceful: SpeciesBiteProfile(
      season: [0.3, 0.3, 0.4, 0.6, 0.8, 0.9, 1.0, 1.0, 0.9, 0.7, 0.5, 0.3],
      minTempC: 8, maxTempC: 26, pressure: 0.8),
  SpeciesGroup.marine: _flatfish,
};

/// Profil für eine Art oder `null`, wenn es keine Prognose für sie gibt.
SpeciesBiteProfile? biteProfileFor(String speciesId) {
  final direct = speciesBiteProfiles[speciesId];
  if (direct != null) return direct;
  final s = findSpecies(speciesId);
  return s == null ? null : _groupProfiles[s.group];
}
