import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../core/app_info.dart';
import '../data/species_catalog.dart';
import '../models/catch_entry.dart';
import '../models/spot.dart';

/// Export des Fangbuchs: CSV (Tabellenkalkulation) und PDF-Fangmeldung für den Verein.
class ExportService {
  const ExportService();

  static final _date = DateFormat('dd.MM.yyyy', 'de_DE');
  static final _time = DateFormat('HH:mm', 'de_DE');

  String toCsv(List<CatchEntry> catches, Map<String, Spot> spots) {
    final rows = <List<String>>[
      [
        'Datum', 'Uhrzeit', 'Art', 'Anzahl', 'Länge (cm)', 'Gewicht (g)', 'Gewicht geschätzt', 'Entnommen',
        'Gewässer', 'Bundesland', 'Breitengrad', 'Längengrad', 'Köder', 'Methode', 'Temperatur (°C)',
        'Luftdruck (hPa)', 'Luftdrucktrend 3h (hPa)', 'Wind (km/h)', 'Notizen',
      ],
    ];
    final sorted = [...catches]..sort((a, b) => a.time.compareTo(b.time));
    for (final c in sorted) {
      rows.add([
        _date.format(c.time),
        _time.format(c.time),
        findSpecies(c.speciesId)?.name ?? c.speciesId,
        '${c.count}',
        _num(c.lengthCm),
        _num(c.weightG),
        c.weightEstimated ? 'ja' : 'nein',
        c.released ? 'nein' : 'ja',
        spots[c.spotId]?.name ?? '',
        c.stateCode ?? '',
        c.latitude?.toStringAsFixed(5) ?? '',
        c.longitude?.toStringAsFixed(5) ?? '',
        c.bait ?? '',
        c.method ?? '',
        _num(c.weather?.temperatureC),
        _num(c.weather?.pressureHpa),
        _num(c.weather?.pressureTrend3h),
        _num(c.weather?.windKmh),
        c.notes ?? '',
      ]);
    }
    // Semikolon, damit Excel in Deutschland die Spalten direkt erkennt.
    return '﻿${rows.map((r) => r.map(_escape).join(';')).join('\r\n')}';
  }

  static String _num(double? v) {
    if (v == null) return '';
    final s = v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
    return s.replaceAll('.', ',');
  }

  static String _escape(String s) {
    // Freitext wie „=SUMME(…)“ darf in Excel nicht als Formel ausgeführt werden.
    // Zahlen wie „-2,5“ bleiben unverändert.
    if (RegExp(r'^[=+\-@\t\r]').hasMatch(s) && !RegExp(r'^-?\d+(,\d+)?$').hasMatch(s)) s = "'$s";
    if (s.contains(';') || s.contains('"') || s.contains('\n') || s.contains('\r')) {
      return '"${s.replaceAll('"', '""')}"';
    }
    return s;
  }

  /// Jahres-Fangmeldung als PDF: Zusammenfassung je Gewässer und Art plus Einzelliste.
  Future<Uint8List> fangmeldungPdf({
    required List<CatchEntry> catches,
    required Map<String, Spot> spots,
    required int year,
    String? anglerName,
    String? licenseNumber,
  }) async {
    final list = catches.where((c) => c.time.year == year).toList()..sort((a, b) => a.time.compareTo(b.time));
    final doc = pw.Document(title: 'Fangmeldung $year', author: anglerName ?? AppInfo.name);

    // Zusammenfassung: Gewässer -> Art -> (Anzahl entnommen, Gewicht)
    final summary = <String, Map<String, _Agg>>{};
    for (final c in list.where((c) => c.kept)) {
      final water = spots[c.spotId]?.name ?? 'Ohne Gewässer';
      final species = findSpecies(c.speciesId)?.name ?? c.speciesId;
      final agg = summary.putIfAbsent(water, () => {}).putIfAbsent(species, () => _Agg());
      agg.count += c.count;
      agg.weightG += (c.weightG ?? 0) * c.count;
    }

    final accent = PdfColor.fromInt(0xFF0E6E6E);
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      header: (ctx) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text('Fangmeldung $year', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: accent)),
          pw.Text(AppInfo.name, style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600)),
        ],
      ),
      footer: (ctx) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text('Seite ${ctx.pageNumber} von ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
      ),
      build: (ctx) => [
        pw.SizedBox(height: 8),
        pw.Text('Angler/in: ${anglerName ?? '________________________'}'),
        pw.Text('Fischereischein-Nr.: ${licenseNumber ?? '________________________'}'),
        pw.Text('Erstellt am ${_date.format(DateTime.now())}'),
        pw.SizedBox(height: 16),
        pw.Text('Entnommene Fische je Gewässer', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 6),
        if (summary.isEmpty) pw.Text('Keine entnommenen Fische in $year.'),
        for (final water in summary.keys) ...[
          pw.SizedBox(height: 8),
          pw.Text(water, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: accent)),
          pw.TableHelper.fromTextArray(
            headers: ['Art', 'Anzahl', 'Gesamtgewicht (kg)'],
            data: [
              for (final e in summary[water]!.entries)
                [e.key, '${e.value.count}', (e.value.weightG / 1000).toStringAsFixed(2).replaceAll('.', ',')],
            ],
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white),
            headerDecoration: pw.BoxDecoration(color: accent),
            cellAlignment: pw.Alignment.centerLeft,
          ),
        ],
        pw.SizedBox(height: 20),
        pw.Text('Alle Fänge $year (${list.length})', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 6),
        pw.TableHelper.fromTextArray(
          headers: ['Datum', 'Art', 'Länge', 'Gewicht', 'Gewässer', 'Verbleib'],
          data: [
            for (final c in list)
              [
                '${_date.format(c.time)} ${_time.format(c.time)}',
                '${findSpecies(c.speciesId)?.name ?? c.speciesId}${c.count > 1 ? ' × ${c.count}' : ''}',
                c.lengthCm == null ? '' : '${_num(c.lengthCm)} cm',
                c.weightG == null ? '' : '${_num(c.weightG)} g${c.weightEstimated ? ' (geschätzt)' : ''}',
                spots[c.spotId]?.name ?? '',
                c.released ? 'zurückgesetzt' : 'entnommen',
              ],
          ],
          headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white),
          headerDecoration: pw.BoxDecoration(color: accent),
          cellStyle: const pw.TextStyle(fontSize: 9),
        ),
        pw.SizedBox(height: 24),
        pw.Text('Ort, Datum, Unterschrift: ______________________________________'),
      ],
    ));
    return doc.save();
  }
}

class _Agg {
  int count = 0;
  double weightG = 0;
}
