import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/providers.dart';
import '../../../core/api/shared_reports.dart';
import '../../../core/export/csv_export.dart';
import '../../../core/export/deliver_file.dart';
import '../../../core/export/pdf_reports.dart';
import '../../../core/export/sleep_csv.dart';
import '../../../core/models/sleep_night.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass_card.dart';

/// Export / share sheet, all from the recorded nights: a PDF report, CSV data
/// and "Send to doctor" (appears on the doctor dashboard).
/// Files download on the web and open the share sheet on phones.
///
/// [range] starts on the History view the user came from:
/// 0 one night, 1 seven days, 2 thirty days.
/// [night] is the night the Day view shows (0 = last night); "one night"
/// exports that night, not always the latest.
Future<void> showExportSheet(BuildContext context, {int range = 1, int night = 0}) =>
    showNuviaSheet<void>(context, builder: (_) => _ExportSheet(host: context, initialRange: range, night: night));

class _ExportSheet extends ConsumerStatefulWidget {
  const _ExportSheet({required this.host, required this.initialRange, required this.night});

  /// The screen that opened the sheet: the CSV preview opens from it.
  final BuildContext host;
  final int initialRange;
  final int night;

  @override
  ConsumerState<_ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends ConsumerState<_ExportSheet> {
  int _format = 1; // CSV: the one most people come here for
  late int _range = widget.initialRange;
  int _csvDetail = 0; // 0 one row per night · 1 every 10 minutes (raw sensor values)
  bool _loading = false;
  String? _error;
  bool _done = false;
  String? _doneNote; // where the file went, e.g. "Saved to your Downloads as ..."

  static const _formats = [
    (Icons.picture_as_pdf_rounded, 'PDF report', 'Charts and summary', AppColors.coral),
    (Icons.table_chart_rounded, 'CSV data', 'Every night, every sensor', AppColors.teal),
    (Icons.medical_services_rounded, 'Send to doctor', 'Appears on their NUVIA dashboard', AppColors.sky),
  ];
  static const _actions = ['Create PDF', 'Create CSV', 'Send to doctor'];

  /// The night shown in the Day view, kept inside the recorded range.
  int get _night {
    final count = ref.read(historyProvider).length;
    return count == 0 ? 0 : widget.night.clamp(0, count - 1);
  }

  bool get _olderNight => _night > 0;

  List<SleepNight> get _nights {
    final all = ref.read(historyProvider);
    if (_range == 0) return all.isEmpty ? const [] : [all[_night]];
    return all.take(const [1, 7, 30][_range]).toList();
  }

  /// "Last night", or the date when an older night is open: "Night of Tue 3 Dec".
  String get _rangeLabel {
    if (_range == 0 && _olderNight) {
      final d = ref.read(historyProvider)[_night].date;
      return 'Night of ${weekdayShort[d.weekday - 1]} ${d.day} ${monthShort[d.month - 1]}';
    }
    return const ['Last night', 'Last 7 days', 'Last 30 days'][_range];
  }

  String get _rangeFile {
    if (_range == 0 && _olderNight) return 'sleep-night-${isoDate(ref.read(historyProvider)[_night].date)}';
    return const ['sleep-last-night', 'sleep-7-days', 'sleep-30-days'][_range];
  }

  Future<void> _go() async {
    setState(() => _error = null);
    switch (_format) {
      case 1:
        return _exportCsv();
      case 2:
        return _sendToDoctor();
      case 0:
        final user = ref.read(userProvider);
        return _deliver(
          () => sleepReportPdf(
            name: '${user.firstName} ${user.lastName}'.trim(),
            rangeLabel: _rangeLabel,
            nights: _nights,
          ),
          fileName: datedFileName(_rangeFile, 'pdf'),
          mimeType: 'application/pdf',
        );
    }
  }

  /// Builds a file (the PDF) and hands it over: a download on the web,
  /// the share sheet on phones.
  Future<void> _deliver(Future<Uint8List> Function() build, {required String fileName, required String mimeType}) async {
    setState(() => _loading = true);
    try {
      final bytes = await build();
      if (!mounted) return;
      final note = await deliverFile(context, fileName: fileName, bytes: bytes, mimeType: mimeType);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _doneNote = note;
        _done = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = "The file couldn't be created. Try again.";
      });
    }
  }

  /// Builds the CSV for the chosen range and opens it in the preview sheet.
  Future<void> _exportCsv() async {
    final raw = _csvDetail == 1;
    final csv = raw ? SleepCsv.raw(_nights) : SleepCsv.summary(_nights);
    final name = csvFileName('$_rangeFile${raw ? '-raw' : ''}');
    final host = widget.host;
    Navigator.pop(context); // close this sheet, then show the file
    if (host.mounted) await showCsvSheet(host, fileName: name, csv: csv);
  }

  /// Sends the summary and every night to the doctor. Asks for permission
  /// first if "Share with my doctor" is off in Settings → Privacy.
  Future<void> _sendToDoctor() async {
    if (!(ref.read(settingsProvider)['share_doctor'] ?? false)) {
      final allow = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          backgroundColor: AppColors.surfaceHi,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text('Share with your doctor?', style: AppText.display(18)),
          content: Text(
            'Your doctor will see the reports you send from NUVIA. '
            'You can turn this off any time in Profile → Settings → Privacy.',
            style: AppText.body(14),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Not now')),
            TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Allow and send')),
          ],
        ),
      );
      if (allow != true || !mounted) return;
      ref.read(settingsProvider.notifier).toggle('share_doctor');
    }

    setState(() => _loading = true);
    final user = ref.read(userProvider);
    final name = '${user.firstName} ${user.lastName}'.trim();
    try {
      await ref.read(sharedReportsProvider.notifier).send(
            patientName: name.isEmpty ? 'NUVIA user' : name,
            patientEmail: user.email,
            rangeLabel: _rangeLabel,
            nights: _nights,
            fileName: csvFileName(_rangeFile),
          );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = "The report didn't reach your doctor. Check your internet connection and try again.";
      });
      return;
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _done = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        child: _done ? _success() : _options(),
      ),
    );
  }

  Widget _options() {
    final summary = ReportSummary.of(_nights);
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetHandle(),
          const SizedBox(height: 16),
          Text('Export your sleep', style: AppText.display(20)),
          const SizedBox(height: 14),
          SegmentedPill(
            options: [_olderNight ? 'This night' : 'Last night', '7 days', '30 days'],
            index: _range,
            onChanged: (i) => setState(() => _range = i),
          ),
          const SizedBox(height: 10),
          // What the file or report will contain, from the recorded nights.
          _ReportPreview(summary),
          const SizedBox(height: 14),
          for (var i = 0; i < _formats.length; i++) _formatTile(i),
          if (_format == 1) ...[
            const SizedBox(height: 2),
            SegmentedPill(
              height: 40,
              options: const ['One row per night', 'Every 10 minutes'],
              index: _csvDetail,
              onChanged: (i) => setState(() => _csvDetail = i),
            ),
            const SizedBox(height: 8),
          ],
          if (_error != null) ...[
            const SizedBox(height: 4),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.error_outline_rounded, color: AppColors.coral, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text(_error!, style: AppText.body(12.5, color: AppColors.textHi))),
            ]),
          ],
          const SizedBox(height: 10),
          GradientButton(
            label: _actions[_format],
            icon: _formats[_format].$1,
            loading: _loading,
            onPressed: summary.nights == 0 ? null : _go,
          ),
        ],
      ),
    );
  }

  Widget _formatTile(int i) {
    final (icon, title, subtitle, color) = _formats[i];
    final selected = i == _format;
    return Semantics(
      selected: selected,
      child: Pressable(
        onTap: () => setState(() {
          _format = i;
          _error = null;
        }),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: selected ? color.withValues(alpha: 0.12) : Colors.white.withValues(alpha: 0.04),
            border: Border.all(color: selected ? color.withValues(alpha: 0.55) : Colors.white.withValues(alpha: 0.07)),
          ),
          child: Row(
            children: [
              IconBubble(icon, color: color, size: 38),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.body(14.5, color: AppColors.textHi, weight: FontWeight.w700)),
                    Text(subtitle, style: AppText.body(12)),
                  ],
                ),
              ),
              AnimatedScale(
                scale: selected ? 1 : 0,
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutBack,
                child: Icon(Icons.check_circle_rounded, color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _success() {
    final toDoctor = _format == 2;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 10),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeOutBack,
          builder: (context, v, child) => Transform.scale(scale: v, child: child),
          child: Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.aurora,
              boxShadow: [BoxShadow(color: AppColors.violet.withValues(alpha: 0.5), blurRadius: 30)],
            ),
            child: Icon(toDoctor ? Icons.send_rounded : Icons.check_rounded, color: Colors.white, size: 40),
          ),
        ),
        const SizedBox(height: 16),
        Text(toDoctor ? 'Sent to your doctor' : 'PDF ready', style: AppText.display(22)),
        const SizedBox(height: 6),
        Text(
          toDoctor
              ? '$_rangeLabel is now on their NUVIA dashboard.'
              : _doneNote ?? '${_formats[_format].$2}, ${_rangeLabel.toLowerCase()}',
          textAlign: TextAlign.center,
          style: AppText.body(14),
        ),
        const SizedBox(height: 22),
        GradientButton(label: 'Done', onPressed: () => Navigator.pop(context)),
      ],
    );
  }
}

/// What's inside, from the recorded nights: count, score, sleep, heart rate.
class _ReportPreview extends StatelessWidget {
  const _ReportPreview(this.s);
  final ReportSummary s;

  @override
  Widget build(BuildContext context) {
    if (s.nights == 0) {
      return Text('No nights recorded in this range yet.', style: AppText.body(12.5));
    }
    Widget stat(String value, String label) => Expanded(
          child: Column(children: [
            Text(value, style: AppText.display(16)),
            Text(label, style: AppText.body(11.5, color: AppColors.textLow)),
          ]),
        );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.bgDeep.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(children: [
        stat('${s.nights}', s.nights == 1 ? 'night' : 'nights'),
        stat('${s.avgScore}', 'avg score'),
        stat(s.sleepLabel, 'avg sleep'),
        stat('${s.avgHeartRate}', 'avg bpm'),
      ]),
    );
  }
}
