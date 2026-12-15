enum FederalState {
  bw('BW', 'Baden-Württemberg', false),
  by('BY', 'Bayern', false),
  be('BE', 'Berlin', false),
  bb('BB', 'Brandenburg', false),
  hb('HB', 'Bremen', false),
  hh('HH', 'Hamburg', false),
  he('HE', 'Hessen', false),
  mv('MV', 'Mecklenburg-Vorpommern', true),
  ni('NI', 'Niedersachsen', true),
  nw('NW', 'Nordrhein-Westfalen', false),
  rp('RP', 'Rheinland-Pfalz', false),
  sl('SL', 'Saarland', false),
  sn('SN', 'Sachsen', false),
  st('ST', 'Sachsen-Anhalt', false),
  sh('SH', 'Schleswig-Holstein', true),
  th('TH', 'Thüringen', false);

  const FederalState(this.code, this.label, this.hasCoast);

  final String code;
  final String label;

  /// Länder mit eigenen Regeln für Küstengewässer.
  final bool hasCoast;

  static FederalState? fromCode(String? code) {
    if (code == null) return null;
    for (final s in values) {
      if (s.code == code.toUpperCase()) return s;
    }
    return null;
  }

  /// Ordnet einen Namen aus der Rückwärts-Geokodierung (z. B. "Nordrhein-Westfalen",
  /// "North Rhine-Westphalia", "Bavaria") einem Bundesland zu.
  static FederalState? fromAdminArea(String? area) {
    if (area == null) return null;
    final a = area.toLowerCase().trim();
    const english = {
      'baden-württemberg': bw, 'baden-wurttemberg': bw, 'bavaria': by, 'bayern': by,
      'berlin': be, 'brandenburg': bb, 'bremen': hb, 'free hanseatic city of bremen': hb,
      'hamburg': hh, 'hesse': he, 'hessen': he, 'mecklenburg-vorpommern': mv,
      'mecklenburg-western pomerania': mv, 'lower saxony': ni, 'niedersachsen': ni,
      'north rhine-westphalia': nw, 'nordrhein-westfalen': nw, 'rhineland-palatinate': rp,
      'rheinland-pfalz': rp, 'saarland': sl, 'saxony': sn, 'sachsen': sn,
      'saxony-anhalt': st, 'sachsen-anhalt': st, 'schleswig-holstein': sh,
      'thuringia': th, 'thüringen': th, 'thueringen': th,
    };
    final direct = english[a];
    if (direct != null) return direct;
    for (final s in values) {
      if (s.code.toLowerCase() == a || s.label.toLowerCase() == a) return s;
    }
    return null;
  }
}
