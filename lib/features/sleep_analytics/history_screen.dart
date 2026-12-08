import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import 'views/day_view.dart';
import 'views/period_view.dart';
import 'widgets/export_sheet.dart';

/// History tab: one night (Day), the last 7 nights (Week) or 30 (Month).
/// The views live in `views/`; this screen is the header and the switch.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  int _view = 0; // 0 day, 1 week, 2 month

  /// From a Week bar, a Month calendar cell or a highlight: open that night.
  void _openNight(int i) {
    ref.read(selectedNightProvider.notifier).state = i;
    setState(() => _view = 0);
  }

  @override
  Widget build(BuildContext context) {
    final count = ref.watch(historyProvider).length;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Sleep history', style: AppText.display(26)),
                            Text(
                              count == 0 ? 'Nothing recorded yet' : '$count ${count == 1 ? 'night' : 'nights'} recorded',
                              style: AppText.body(12.5, color: AppColors.textLow),
                            ),
                          ],
                        ),
                      ),
                      CircleIconButton(
                        icon: Icons.ios_share_rounded,
                        tooltip: 'Export or share',
                        onTap: () => showExportSheet(
                          context,
                          range: _view,
                          night: ref.read(selectedNightProvider),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SegmentedPill(
                    options: const ['Day', 'Week', 'Month'],
                    index: _view,
                    onChanged: (i) => setState(() => _view = i),
                  ),
                ],
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 450),
                switchInCurve: Curves.easeOutCubic,
                transitionBuilder: (child, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(begin: const Offset(0, 0.03), end: Offset.zero).animate(a),
                    child: child,
                  ),
                ),
                child: switch (_view) {
                  0 => const DayView(key: ValueKey('day')),
                  1 => PeriodView(key: const ValueKey('week'), days: 7, onPickNight: _openNight),
                  _ => PeriodView(key: const ValueKey('month'), days: 30, onPickNight: _openNight),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
