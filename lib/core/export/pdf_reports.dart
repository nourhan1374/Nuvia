import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../features/doctor/doctor_data.dart';
import '../api/shared_reports.dart';
import '../models/sleep_night.dart';

// Real PDF files built from the recorded nights: the sleeper's report (export
// sheet) and the doctor's clinical summary (patient dashboard). Everything in
// them comes from the same data the screens show.

const _violet = PdfColor.fromInt(0xFF5B6CFF);
const _navy = PdfColor.fromInt(0xFF151C6E);
const _ink = PdfColor.fromInt(0xFF1F2340);
const _muted = PdfColor.fromInt(0xFF6B7194);
const _line = PdfColor.fromInt(0xFFE3E6F5);
const _soft = PdfColor.fromInt(0xFFF3F4FC);
const _coral = PdfColor.fromInt(0xFFE5577A);
const _amber = PdfColor.fromInt(0xFFE59A2E);
const _mint = PdfColor.fromInt(0xFF2FB37C);

/// The built-in PDF fonts only cover Western characters: swap the common
/// typographic ones and replace anything else they can't draw.
String _t(Object? v) {
  final s = (v ?? '').toString();
  const swaps = {'—': '-', '–': '-', '’': "'", '‘': "'", '“': '"', '”': '"', '→': '->', '₂': '2', '…': '...', '•': '-'};
  final b = StringBuffer();
  for (final r in s.runes) {
    final c = String.fromCharCode(r);
    b.write(swaps[c] ?? (r <= 0xFF ? c : '?'));
  }
  return b.toString();
}

String _date(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';
String _niceDate(DateTime d) => '${d.day} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.month - 1]} ${d.year}';
String _two(int v) => v.toString().padLeft(2, '0');
String _clock(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';
String _hm(int minutes) => '${minutes ~/ 60}h ${_two(minutes % 60)}m';

pw.ThemeData _theme() => pw.ThemeData.withFont(
      base: pw.Font.helvetica(),
      bold: pw.Font.helveticaBold(),
    ).copyWith(defaultTextStyle: const pw.TextStyle(fontSize: 9.5, color: _ink));

pw.Widget _header(String title, String subtitle, String right) => pw.Container(
      padding: const pw.EdgeInsets.fromLTRB(20, 16, 20, 16),
      decoration: const pw.BoxDecoration(color: _navy, borderRadius: pw.BorderRadius.all(pw.Radius.circular(10))),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text('NUVIA', style: const pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 11, letterSpacing: 2)),
              pw.SizedBox(height: 6),
              pw.Text(_t(title), style: const pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 20)),
              pw.SizedBox(height: 3),
              pw.Text(_t(subtitle), style: const pw.TextStyle(color: PdfColor.fromInt(0xFFC9D0FF), fontSize: 10)),
            ]),
          ),
          pw.Text(_t(right), textAlign: pw.TextAlign.right, style: const pw.TextStyle(color: PdfColor.fromInt(0xFFC9D0FF), fontSize: 9)),
        ],
      ),
    );

pw.Widget _footer(pw.Context c) => pw.Container(
      margin: const pw.EdgeInsets.only(top: 10),
      child: pw.Row(children: [
        pw.Expanded(
          child: pw.Text('Estimated from NUVIA mattress sensors. General wellbeing information, not a medical device.',
              style: const pw.TextStyle(color: _muted, fontSize: 8)),
        ),
        pw.Text('Page ${c.pageNumber} of ${c.pagesCount}', style: const pw.TextStyle(color: _muted, fontSize: 8)),
      ]),
    );

pw.Widget _section(String title) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 16, bottom: 8),
      child: pw.Text(_t(title), style: const pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12.5, color: _navy)),
    );

/// A grid of value/label tiles, [perRow] to a row.
pw.Widget _tiles(List<(String, String)> items, {int perRow = 4}) {
  final rows = <pw.Widget>[];
  for (var i = 0; i < items.length; i += perRow) {
    final chunk = items.sublist(i, (i + perRow).clamp(0, items.length));
    rows.add(pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Row(children: [
        for (var k = 0; k < perRow; k++) ...[
          if (k > 0) pw.SizedBox(width: 6),
          pw.Expanded(
            child: k >= chunk.length
                ? pw.SizedBox()
                : pw.Container(
                    padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                    decoration: const pw.BoxDecoration(color: _soft, borderRadius: pw.BorderRadius.all(pw.Radius.circular(6))),
                    child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                      pw.Text(_t(chunk[k].$1), style: const pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14, color: _ink)),
                      pw.SizedBox(height: 2),
                      pw.Text(_t(chunk[k].$2), style: const pw.TextStyle(fontSize: 8.5, color: _muted)),
                    ]),
                  ),
          ),
        ],
      ]),
    ));
  }
  return pw.Column(children: rows);
}

/// Bars for scores 0..100, oldest on the left, with a label under some of them.
pw.Widget _scoreBars(List<(String, int)> points, {double height = 110}) {
  final every = points.length <= 14 ? 1 : 5;
  PdfColor colorFor(int s) => s >= 85 ? _mint : (s >= 70 ? _violet : (s >= 55 ? _amber : _coral));
  return pw.Container(
    height: height + 30,
    padding: const pw.EdgeInsets.fromLTRB(10, 10, 10, 4),
    decoration: pw.BoxDecoration(border: pw.Border.all(color: _line), borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6))),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < points.length; i++)
          pw.Expanded(
            child: pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 1.5),
              child: pw.Column(mainAxisAlignment: pw.MainAxisAlignment.end, children: [
                pw.Text('${points[i].$2}', style: const pw.TextStyle(fontSize: 6, color: _muted)),
                pw.SizedBox(height: 2),
                pw.Container(
                  height: (height - 14) * points[i].$2.clamp(0, 100) / 100,
                  decoration: pw.BoxDecoration(
                    color: colorFor(points[i].$2),
                    borderRadius: const pw.BorderRadius.vertical(top: pw.Radius.circular(2)),
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  // Thin bars on long ranges: the day number only, so labels stay on one line.
                  i % every == 0 || i == points.length - 1 ? _t(every > 1 ? points[i].$1.split('/').first : points[i].$1) : '',
                  style: const pw.TextStyle(fontSize: 6.5, color: _muted),
                ),
              ]),
            ),
          ),
      ],
    ),
  );
}

pw.Widget _table(List<String> header, List<List<Object?>> rows) => pw.TableHelper.fromTextArray(
      headers: [for (final h in header) _t(h)],
      data: [for (final r in rows) [for (final c in r) _t(c)]],
      headerStyle: const pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8, color: PdfColors.white),
      headerDecoration: const pw.BoxDecoration(color: _violet),
      cellStyle: const pw.TextStyle(fontSize: 8, color: _ink),
      cellAlignment: pw.Alignment.center,
      headerAlignment: pw.Alignment.center,
      oddRowDecoration: const pw.BoxDecoration(color: _soft),
      border: null,
      cellPadding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 3),
    );

/// The sleeper's report for [nights] (newest first, as the history gives
/// them): summary, score chart and one table row per night.
Future<Uint8List> sleepReportPdf({
  required String name,
  required String rangeLabel,
  required List<SleepNight> nights,
}) async {
  final s = ReportSummary.of(nights);
  final oldestFirst = nights.reversed.toList();
  final doc = pw.Document(title: 'NUVIA sleep report', author: 'NUVIA', theme: _theme());
  final span = s.from == null ? '' : '${_niceDate(s.from!)} - ${_niceDate(s.to!)}';
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(32, 32, 32, 28),
    footer: _footer,
    build: (c) => [
      _header('Sleep report', '${name.isEmpty ? 'NUVIA user' : name} · $rangeLabel', '$span\nCreated ${_niceDate(DateTime.now())}'),
      _section('Summary'),
      _tiles([
        ('${s.nights}', s.nights == 1 ? 'night recorded' : 'nights recorded'),
        ('${s.avgScore}', 'average sleep score'),
        (s.sleepLabel, 'average time asleep'),
        ('${s.avgEfficiencyPct}%', 'average efficiency'),
        ('${s.avgHeartRate} bpm', 'average heart rate'),
        ('${s.avgBreathing}/min', 'average breathing'),
        ('${s.snores}', 'snoring events'),
        ('${s.coughs}', 'cough events'),
      ]),
      _section('Sleep score by night'),
      _scoreBars([for (final n in oldestFirst) ('${n.date.day}/${n.date.month}', n.score)]),
      _section('Every night'),
      _table(
        ['Date', 'Score', 'Quality', 'Bed', 'Wake', 'Asleep', 'Efficiency', 'Heart', 'Breathing', 'Snores', 'Coughs', 'Out of bed'],
        [
          for (final n in nights)
            [
              _date(n.date), n.score, n.qualityLabel, _clock(n.bedtime), _clock(n.wakeTime), _hm(n.durationMin),
              '${(n.efficiency * 100).round()}%', '${n.hrAvg.round()} bpm', '${n.respAvg.toStringAsFixed(1)}/min',
              n.snoreEvents, n.coughEvents, n.bedExits,
            ],
        ],
      ),
    ],
  ));
  return doc.save();
}

/// The doctor's clinical summary for one patient: profile, 14-night
/// averages, automated findings, score chart and the last 14 nights.
Future<Uint8List> patientSummaryPdf(DoctorPatient p) async {
  final doc = pw.Document(title: 'NUVIA clinical summary - ${_t(p.name)}', author: 'NUVIA', theme: _theme());
  final recent = p.withinDays(14);
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(32, 32, 32, 28),
    footer: _footer,
    build: (c) => [
      _header(
        'Clinical summary',
        '${p.name} · ${p.age} y · ${p.sex} · MRN ${p.mrn}',
        'Last 14 nights\nCreated ${_niceDate(DateTime.now())}',
      ),
      pw.SizedBox(height: 10),
      pw.Text(
        _t('${p.condition} · Height ${p.heightCm} cm · Weight ${p.weightKg} kg · BMI ${p.bmi.toStringAsFixed(1)}'
            '${p.sharedSince == null ? '' : ' · Sharing since ${_niceDate(p.sharedSince!)}'}'),
        style: const pw.TextStyle(color: _muted),
      ),
      if (!p.consented || recent.isEmpty) ...[
        _section('No shared data'),
        pw.Text(_t(p.consented
            ? 'No nights were recorded in the last 14 days. Ask the patient to check the mattress connection.'
            : 'This patient has not agreed to share their sleep data yet.')),
      ] else ...[
        _section('14-night averages'),
        _tiles([
          (p.avgScore.round().toString(), 'sleep score'),
          ('${p.avgHours.toStringAsFixed(1)} h', 'time asleep (goal ${p.goalHours.toStringAsFixed(1)} h)'),
          ('${p.avgEfficiency.round()}%', 'sleep efficiency'),
          ('${p.avgRdi.toStringAsFixed(1)}/h', 'breathing disturbances (RDI)'),
          ('${p.avgHeart.round()} bpm', 'heart rate'),
          ('${p.avgResp.toStringAsFixed(1)}/min', 'breathing rate'),
          ('${p.avgDeep.round()}% / ${p.avgRem.round()}%', 'deep / REM sleep'),
          (p.avgAwakenings.toStringAsFixed(1), 'awakenings per night'),
          ('${p.avgSnore.round()} min', 'snoring per night'),
          ('${p.sleepDebt().toStringAsFixed(1)} h', 'sleep debt'),
          ('${(p.adherence * 100).round()}%', 'nights recorded'),
          ('${p.riskScore}', 'risk score'),
        ]),
        _section('Automated findings'),
        for (final f in p.findings)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 6),
            child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Container(width: 5, height: 5, margin: const pw.EdgeInsets.only(top: 4, right: 8), decoration: const pw.BoxDecoration(color: _violet, shape: pw.BoxShape.circle)),
              pw.Expanded(
                child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                  pw.Text(_t(f.title), style: const pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                  pw.Text(_t(f.detail), style: const pw.TextStyle(color: _muted)),
                ]),
              ),
            ]),
          ),
        pw.Text('Generated from shared sensor data. Always verify before acting.', style: const pw.TextStyle(color: _muted, fontSize: 8)),
        _section('Sleep score, last 14 nights'),
        _scoreBars([for (final n in recent.reversed) ('${n.date.day}/${n.date.month}', n.score)], height: 90),
        _section('Last 14 nights'),
        _table(
          ['Date', 'Score', 'Bed - wake', 'Asleep', 'Eff.', 'RDI', 'Heart', 'Breath', 'Snore', 'Coughs', 'Note'],
          [
            for (final n in recent)
              [
                _date(n.date), n.score, '${n.bedtime} - ${n.wake}', '${n.hours.toStringAsFixed(1)} h', '${n.efficiency}%',
                n.rdi.toStringAsFixed(1), n.heartRate, n.respiration, '${n.snoreMin} min', n.coughEvents, n.note ?? '',
              ],
          ],
        ),
      ],
      if (p.diagnoses.isNotEmpty || p.medications.isNotEmpty || p.allergies.isNotEmpty) ...[
        _section('Medical record'),
        if (p.diagnoses.isNotEmpty) pw.Text(_t('Diagnoses: ${p.diagnoses.join(', ')}')),
        if (p.medications.isNotEmpty) pw.Text(_t('Medications: ${p.medications.join(', ')}')),
        if (p.allergies.isNotEmpty) pw.Text(_t('Allergies: ${p.allergies.join(', ')}')),
      ],
    ],
  ));
  return doc.save();
}
