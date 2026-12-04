import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../models/sleep_night.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'file_download.dart';

/// Builds CSV text (RFC 4180): fields holding a comma, quote or line break are
/// quoted, and quotes inside them are doubled. Lines end with CRLF so Excel
/// and Google Sheets open the file cleanly.
String toCsv(List<String> header, Iterable<List<Object?>> rows) {
  String cell(Object? v) {
    final s = switch (v) {
      null => '',
      double d => d == d.roundToDouble() ? d.toStringAsFixed(0) : d.toString(),
      DateTime t => _date(t),
      _ => v.toString(),
    };
    return s.contains(RegExp(r'[",\r\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
  }

  final out = StringBuffer()..write(header.map(cell).join(','));
  for (final r in rows) {
    out
      ..write('\r\n')
      ..write(r.map(cell).join(','));
  }
  return out.toString();
}

String _two(int n) => n.toString().padLeft(2, '0');
String _date(DateTime t) => '${t.year}-${_two(t.month)}-${_two(t.day)}';
String isoDate(DateTime t) => _date(t);
String _clock(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}';

double _mean(List<double> l) => l.isEmpty ? 0 : l.reduce((a, b) => a + b) / l.length;
double _r1(double v) => (v * 10).round() / 10;

/// The columns of a night, used by both the CSV file and the report sent to
/// the doctor, so the two always carry the same numbers.
final List<(String, Object? Function(SleepNight))> nightColumns = [
  ('date', (n) => _date(n.date)),
  ('score', (n) => n.score),
  ('quality', (n) => n.qualityLabel),
  ('bedtime', (n) => _clock(n.bedtime)),
  ('wake_time', (n) => _clock(n.wakeTime)),
  ('time_in_bed_min', (n) => n.timeInBedMin),
  ('asleep_min', (n) => n.durationMin),
  ('efficiency_pct', (n) => (n.efficiency * 100).round()),
  ('deep_min', (n) => n.stageMinutes(SleepStage.deep).round()),
  ('rem_min', (n) => n.stageMinutes(SleepStage.rem).round()),
  ('light_min', (n) => n.stageMinutes(SleepStage.light).round()),
  ('awake_min', (n) => n.awakeMin),
  ('hr_avg_bpm', (n) => _r1(n.hrAvg)),
  ('hr_min_bpm', (n) => _r1(n.hrMin)),
  ('hr_max_bpm', (n) => _r1(n.hrMax)),
  ('breathing_avg_rpm', (n) => _r1(n.respAvg)),
  ('restless_moments', (n) => n.restlessMoments),
  ('sound_avg_db', (n) => _r1(n.soundAvg)),
  ('snore_events', (n) => n.snoreEvents),
  ('cough_events', (n) => n.coughEvents),
  ('temp_avg_c', (n) => _r1(n.tempAvg)),
  ('humidity_avg_pct', (n) => _r1(n.humidityAvg)),
  ('tvoc_avg_ppb', (n) => n.tvocAvg.round()),
  ('eco2_avg_ppm', (n) => _mean(n.eco2).round()),
  ('bed_exits', (n) => n.bedExits),
  ('avg_load_kg', (n) => _r1(n.avgLoadKg)),
];

/// One row per night with every sensor summary, newest first.
String sleepNightsCsv(List<SleepNight> nights) => toCsv(
      [for (final c in nightColumns) c.$1],
      nights.map((n) => [for (final c in nightColumns) c.$2(n)]),
    );

/// The same nights as JSON rows (column name → value), for the API.
List<Map<String, Object?>> sleepNightsJson(List<SleepNight> nights) => [
      for (final n in nights) {for (final c in nightColumns) c.$1: c.$2(n)},
    ];

/// A file name like `nuvia-sleep-7-days-2026-12-04.csv`.
String csvFileName(String what) => 'nuvia-$what-${_date(DateTime.now())}.csv';

/// Shows the CSV in a sheet: a table preview, the row count, and buttons to
/// copy it or save/share it as a `.csv` file (on the web this downloads it).
Future<void> showCsvSheet(BuildContext context, {required String fileName, required String csv}) =>
    showNuviaSheet<void>(context, builder: (_) => _CsvSheet(fileName: fileName, csv: csv));

class _CsvSheet extends StatefulWidget {
  const _CsvSheet({required this.fileName, required this.csv});
  final String fileName;
  final String csv;

  @override
  State<_CsvSheet> createState() => _CsvSheetState();
}

class _CsvSheetState extends State<_CsvSheet> {
  bool _sharing = false;
  String? _copyNote; // inline feedback: a snackbar would sit behind this sheet
  late final List<List<String>> _rows = const LineSplitter().convert(widget.csv).map(_splitLine).toList();

  /// Splits one CSV line back into cells, only for the preview.
  static List<String> _splitLine(String line) {
    final cells = <String>[];
    final cur = StringBuffer();
    var quoted = false;
    for (var i = 0; i < line.length; i++) {
      final c = line[i];
      if (quoted) {
        if (c == '"' && i + 1 < line.length && line[i + 1] == '"') {
          cur.write('"');
          i++;
        } else if (c == '"') {
          quoted = false;
        } else {
          cur.write(c);
        }
      } else if (c == '"') {
        quoted = true;
      } else if (c == ',') {
        cells.add(cur.toString());
        cur.clear();
      } else {
        cur.write(c);
      }
    }
    return cells..add(cur.toString());
  }

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: widget.csv));
      if (mounted) setState(() => _copyNote = 'Copied. Paste it into Excel or Google Sheets.');
    } catch (_) {
      // The browser refused clipboard access.
      if (mounted) setState(() => _copyNote = "Couldn't copy here. Use Save / Share instead.");
    }
  }

  Future<void> _share() async {
    setState(() => _sharing = true);
    final box = context.findRenderObject() as RenderBox?;
    try {
      if (kIsWeb) {
        // Web: a straight download into the browser's Downloads folder.
        await saveTextFile(widget.fileName, widget.csv);
        if (mounted) setState(() => _copyNote = 'Saved to your Downloads as ${widget.fileName}');
        return;
      }
      // Phones and desktop: the system share sheet (Files, Drive, email...).
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(utf8.encode(widget.csv), mimeType: 'text/csv', name: widget.fileName)],
        fileNameOverrides: [widget.fileName],
        subject: widget.fileName,
        sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      ));
    } catch (_) {
      // No share target on this device: fall back to the clipboard.
      await _copy();
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final header = _rows.first;
    final body = _rows.skip(1).take(50).toList();
    final total = _rows.length - 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetHandle(),
          const SizedBox(height: 16),
          Row(children: [
            const IconBubble(Icons.table_chart_rounded, color: AppColors.teal, size: 38),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(widget.fileName, style: AppText.body(14.5, color: AppColors.textHi, weight: FontWeight.w700)),
                Text('$total ${total == 1 ? 'row' : 'rows'} · ${header.length} columns', style: AppText.body(12)),
              ]),
            ),
          ]),
          const SizedBox(height: 14),
          Flexible(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
              ),
              clipBehavior: Clip.antiAlias,
              child: total == 0
                  ? Padding(
                      padding: const EdgeInsets.all(20),
                      child: Center(child: Text('No nights recorded in this range yet', style: AppText.body(13))),
                    )
                  : Scrollbar(
                      child: SingleChildScrollView(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            headingRowHeight: 36,
                            dataRowMinHeight: 30,
                            dataRowMaxHeight: 34,
                            columnSpacing: 18,
                            horizontalMargin: 12,
                            headingTextStyle: AppText.body(11.5, color: AppColors.textHi, weight: FontWeight.w700),
                            dataTextStyle: AppText.body(12, color: AppColors.textMid),
                            columns: [for (final h in header) DataColumn(label: Text(h))],
                            rows: [
                              for (final r in body)
                                DataRow(cells: [
                                  for (var i = 0; i < header.length; i++) DataCell(Text(i < r.length ? r[i] : ''))
                                ]),
                            ],
                          ),
                        ),
                      ),
                    ),
            ),
          ),
          if (total > body.length) ...[
            const SizedBox(height: 6),
            Text('Showing the first ${body.length} rows. The file has all $total.', style: AppText.body(11.5)),
          ],
          if (_copyNote != null) ...[
            const SizedBox(height: 8),
            Text(_copyNote!, style: AppText.body(12.5, color: AppColors.textHi)),
          ],
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
                child:
                    OutlineButtonX(label: 'Copy', icon: Icons.copy_rounded, color: AppColors.teal, onPressed: _copy)),
            const SizedBox(width: 10),
            Expanded(
              child: GradientButton(
                label: 'Save / Share',
                icon: Icons.ios_share_rounded,
                loading: _sharing,
                onPressed: total == 0 ? null : _share,
              ),
            ),
          ]),
        ],
      ),
    );
  }
}
