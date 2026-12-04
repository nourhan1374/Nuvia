import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/providers.dart';
import '../../../core/export/file_download.dart';
import '../../../core/export/sleep_csv.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass_card.dart';

/// Export / share sheet. "CSV data" makes a real file from the recorded
/// nights (a download on web). The other formats are still simulated — plug in
/// the `pdf` and `share_plus` packages for real files.
Future<void> showExportSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _ExportSheet(),
    );

class _ExportSheet extends ConsumerStatefulWidget {
  const _ExportSheet();

  @override
  ConsumerState<_ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends ConsumerState<_ExportSheet> {
  int _format = 0;
  int _range = 1;
  bool _loading = false;
  bool _done = false;
  String? _savedNote; // where the CSV went, shown on the success screen

  static const _csvFormat = 1;
  static const _rangeNights = [1, 7, 30];
  static const _rangeFile = ['last-night', '7-days', '30-days'];

  static const _formats = [
    (Icons.picture_as_pdf_rounded, 'PDF report', 'Charts and summary', AppColors.coral),
    (Icons.table_chart_rounded, 'CSV data', 'Raw nightly values', AppColors.teal),
    (Icons.medical_services_rounded, 'Send to doctor', 'Via the doctor dashboard', AppColors.sky),
    (Icons.image_rounded, 'Share image', 'A pretty summary card', AppColors.lavender),
  ];

  Future<void> _generate() async {
    setState(() => _loading = true);
    String? note;
    if (_format == _csvFormat) {
      final all = ref.read(historyProvider); // index 0 = last night
      final nights = all.take(_rangeNights[_range]).toList();
      final name = 'nuvia-sleep-${_rangeFile[_range]}-${SleepCsv.today()}.csv';
      final saved = await saveTextFile(name, SleepCsv.raw(nights));
      note = saved ? 'Saved to your Downloads as $name' : 'CSV copied to the clipboard. Paste it into a spreadsheet.';
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 1500));
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _done = true;
      _savedNote = note;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(10),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: SafeArea(
        top: false,
        child: AnimatedSize(
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeOutCubic,
          child: _done ? _success() : _options(),
        ),
      ),
    );
  }

  Widget _options() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4))),
        ),
        const SizedBox(height: 16),
        Text('Export report', style: AppText.display(20)),
        const SizedBox(height: 14),
        SegmentedPill(options: const ['Last night', '7 days', '30 days'], index: _range, onChanged: (i) => setState(() => _range = i)),
        const SizedBox(height: 14),
        for (var i = 0; i < _formats.length; i++)
          Pressable(
            onTap: () => setState(() => _format = i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                color: i == _format ? _formats[i].$4.withValues(alpha: 0.12) : Colors.white.withValues(alpha: 0.03),
                border: Border.all(color: i == _format ? _formats[i].$4.withValues(alpha: 0.5) : Colors.white.withValues(alpha: 0.06)),
              ),
              child: Row(
                children: [
                  IconBubble(_formats[i].$1, color: _formats[i].$4, size: 38),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_formats[i].$2, style: AppText.body(14.5, color: AppColors.textHi, weight: FontWeight.w700)),
                        Text(_formats[i].$3, style: AppText.body(12)),
                      ],
                    ),
                  ),
                  AnimatedScale(
                    scale: i == _format ? 1 : 0,
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOutBack,
                    child: Icon(Icons.check_circle_rounded, color: _formats[i].$4),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 10),
        GradientButton(label: 'Generate', icon: Icons.auto_awesome_rounded, loading: _loading, onPressed: _generate),
      ],
    );
  }

  Widget _success() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 10),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 900),
          curve: Curves.elasticOut,
          builder: (context, v, child) => Transform.scale(scale: v, child: child),
          child: Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.aurora,
              boxShadow: [BoxShadow(color: AppColors.teal.withValues(alpha: 0.5), blurRadius: 30)],
            ),
            child: const Icon(Icons.check_rounded, color: Colors.white, size: 44),
          ),
        ),
        const SizedBox(height: 16),
        Text('Report ready', style: AppText.display(22)),
        const SizedBox(height: 6),
        Text(
          '${_formats[_format].$2} · ${const ['Last night', 'Last 7 days', 'Last 30 days'][_range]}',
          style: AppText.body(14),
        ),
        if (_savedNote != null) ...[
          const SizedBox(height: 8),
          Text(_savedNote!, textAlign: TextAlign.center, style: AppText.body(13, color: AppColors.textMid)),
        ],
        const SizedBox(height: 22),
        GradientButton(label: 'Done', onPressed: () => Navigator.pop(context)),
      ],
    );
  }
}
