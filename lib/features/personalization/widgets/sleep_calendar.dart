import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/providers.dart';
import '../../../core/models/sleep_night.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass_card.dart';

/// "Your sleep calendar": the last 7 mornings, today highlighted, each night's
/// score shown as a coloured dot. Tap a day to see that night in one line.
class SleepCalendar extends ConsumerStatefulWidget {
  const SleepCalendar({super.key});

  @override
  ConsumerState<SleepCalendar> createState() => _SleepCalendarState();
}

class _SleepCalendarState extends ConsumerState<SleepCalendar> {
  static const _days = 7;

  /// Column index, 0 = six days ago … 6 = today.
  int _selected = _days - 1;

  @override
  Widget build(BuildContext context) {
    final nights = ref.watch(historyProvider); // index 0 = last night
    final today = DateTime.now();
    final shown = math.min(_days, nights.length);

    return GlassCard(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Your sleep calendar',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.display(15.5)),
              ),
              const SizedBox(width: 8),
              Text('${monthShort[today.month - 1]} ${today.year}', style: AppText.body(12)),
            ],
          ),
          const SizedBox(height: 14),
          if (shown == 0)
            Text('Your first night will appear here tomorrow morning.', style: AppText.body(12.5))
          else ...[
            Row(
              children: [
                for (var i = 0; i < _days; i++)
                  Expanded(child: _dayCell(i, today, nights)),
              ],
            ),
            const SizedBox(height: 12),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: Builder(
                key: ValueKey(_selected),
                builder: (context) {
                  final index = _days - 1 - _selected;
                  if (index >= nights.length) {
                    return Text('No night recorded for this day.', style: AppText.body(12));
                  }
                  final n = nights[index];
                  return Row(
                    children: [
                      Icon(Icons.nights_stay_rounded, size: 16, color: AppColors.score(n.score)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Score ${n.score} · ${n.durationLabel} · ${hhmm(n.bedtime)} → ${hhmm(n.wakeTime)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.body(12, color: Colors.white),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _dayCell(int i, DateTime today, List<SleepNight> nights) {
    final day = today.subtract(Duration(days: _days - 1 - i));
    final index = _days - 1 - i;
    final night = index < nights.length ? nights[index] : null;
    final on = i == _selected;

    return Semantics(
      button: true,
      selected: on,
      label: '${weekdayShort[day.weekday - 1]} ${day.day}${night == null ? ', no data' : ', score ${night.score}'}',
      child: Pressable(
        onTap: () => setState(() => _selected = i),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutBack,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: on ? Colors.white : Colors.white.withValues(alpha: 0.06),
          ),
          child: Column(
            children: [
              Text(
                weekdayShort[day.weekday - 1].substring(0, 2),
                style: AppText.body(11, color: on ? AppColors.bg : AppColors.textLow, weight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text('${day.day}', style: AppText.display(16, color: on ? AppColors.bg : Colors.white)),
              const SizedBox(height: 4),
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: night == null ? Colors.white24 : AppColors.score(night.score),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
