import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/models/sleep_mode.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/glass_card.dart';
import '../../logic/mode_insights.dart';
import '../../state/mode_insight_providers.dart';
import '../../state/mode_programs.dart';
import '../../state/personalization_providers.dart';
import 'program_common.dart';

/// Shift Worker mode (MR11–MR14): the rota, sleep at any time of day,
/// separate baselines per shift type and sleep windows around shifts.
class ShiftPanel extends ConsumerWidget {
  const ShiftPanel({super.key, required this.mode});
  final SleepMode mode;

  static const _patterns = <(String, List<ShiftType>)>[
    (
      'Fixed day',
      [ShiftType.day, ShiftType.day, ShiftType.day, ShiftType.day, ShiftType.day, ShiftType.off, ShiftType.off]
    ),
    (
      'Fixed night',
      [ShiftType.night, ShiftType.night, ShiftType.night, ShiftType.night, ShiftType.off, ShiftType.off, ShiftType.off]
    ),
    (
      'Rotating 2-2-2',
      [
        ShiftType.day,
        ShiftType.day,
        ShiftType.evening,
        ShiftType.evening,
        ShiftType.night,
        ShiftType.night,
        ShiftType.off,
        ShiftType.off
      ]
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shifts = ref.watch(modeProgramsProvider).shifts;
    final s = ref.watch(shiftInsightProvider);
    final accent = mode.colors.first;
    final today = dayOnly(DateTime.now());
    final ctrl = ref.read(modeProgramsProvider.notifier);

    ShiftType? on(DateTime d) {
      for (final e in shifts) {
        if (dayOnly(e.date) == d) return e.type;
      }
      return null;
    }

    return Column(
      children: [
        // MR11
        ProgramCard(
          icon: Icons.calendar_month_rounded,
          title: 'Your rota',
          subtitle: 'Tap a day to change its shift',
          color: accent,
          badge: ChipTag(s.pattern, color: accent),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 78,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: 14,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    final d = today.add(Duration(days: i));
                    final type = on(d);
                    return Pressable(
                      onTap: () {
                        // none → day → evening → night → off → none
                        const order = [ShiftType.day, ShiftType.evening, ShiftType.night, ShiftType.off];
                        final idx = type == null ? -1 : order.indexOf(type);
                        if (idx == order.length - 1) {
                          ctrl.clearShift(d);
                        } else {
                          ctrl.setShift(d, order[idx + 1]);
                        }
                      },
                      child: Container(
                        width: 54,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: type == null || type == ShiftType.off
                              ? Colors.white.withValues(alpha: 0.06)
                              : accent.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: i == 0 ? Colors.white54 : Colors.white12),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(weekdayShort[d.weekday - 1], style: AppText.body(11)),
                            Text('${d.day}', style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w700)),
                            Icon(type?.icon ?? Icons.add_rounded,
                                size: 16, color: type == null ? AppColors.textLow : Colors.white),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (name, pattern) in _patterns)
                    ActionChip(
                      label: Text(name, style: AppText.body(12, color: AppColors.textHi, weight: FontWeight.w600)),
                      backgroundColor: Colors.white.withValues(alpha: 0.07),
                      side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                      onPressed: () {
                        ctrl.applyPattern(today, pattern);
                        showNuviaSnack(context, '$name rota applied for the next 2 weeks');
                      },
                    ),
                ],
              ),
              const Hint('Day 07–15 · Evening 15–23 · Night 23–07.'),
            ],
          ),
        ),

        // MR14
        ProgramCard(
          icon: Icons.bedtime_rounded,
          title: 'Sleep windows',
          subtitle: 'Fitted to your next shifts',
          color: AppColors.lavender,
          child: s.windows.isEmpty
              ? const EmptyLine('Add working shifts to get sleep windows.', icon: Icons.event_busy_rounded)
              : Column(
                  children: [
                    for (final w in s.windows)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(w.shift.icon, size: 18, color: accent),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${shortDate(w.date)} · ${w.shift.label} shift',
                                      style: AppText.body(13.5, color: AppColors.textHi, weight: FontWeight.w700)),
                                  Text(
                                      'Sleep ${tod(w.sleepStart)}–${tod(w.sleepEnd)}'
                                      '${w.napStart == null ? '' : ' · nap ${tod(w.napStart!)}'}',
                                      style: AppText.body(12.5, color: AppColors.lavender)),
                                  Text(w.note, style: AppText.body(12)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (ref.watch(modePrefsProvider('shift')).isOn('Blackout reminder'))
                      const Hint(
                          'Daytime sleep: blackout curtains or an eye mask, earplugs or white noise, phone on silent, cool room.'),
                  ],
                ),
        ),

        // Correct how a sleep was classified (feeds the baselines below).
        ProgramCard(
          icon: Icons.edit_calendar_rounded,
          title: 'Recent sleeps',
          subtitle: 'Wrong label? Tap to correct it',
          color: AppColors.lilac,
          child: Column(
            children: [
              for (final (night, ctx, corrected) in ref.watch(recentSessionsProvider))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${shortDate(night.bedtime)} · ${hhmm(night.bedtime)}–${hhmm(night.wakeTime)}',
                                style: AppText.body(13, color: AppColors.textHi, weight: FontWeight.w700)),
                            Text(night.durationLabel, style: AppText.body(11.5)),
                          ],
                        ),
                      ),
                      Pressable(
                        onTap: () =>
                            _relabel(context, ref, night.bedtime, ctx, SleepContext.detected(night), corrected),
                        child: ChipTag(
                          corrected ? '${ctx.label} · corrected' : ctx.label,
                          color: corrected ? AppColors.lilac : AppColors.sky,
                          icon: Icons.edit_rounded,
                        ),
                      ),
                    ],
                  ),
                ),
              const Hint('Corrections are saved with your account and change which baseline each sleep counts towards. '
                  'The sleep itself is not duplicated.'),
            ],
          ),
        ),

        // MR13 + MR12
        ProgramCard(
          icon: Icons.stacked_bar_chart_rounded,
          title: 'Baselines by shift',
          subtitle: 'Each kind of sleep is compared only with itself',
          color: AppColors.sky,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final b in s.baselines)
                InfoLine(
                  '${b.group.label} · ${b.nights} nights',
                  '${(b.durationMin.median / 60).toStringAsFixed(1)}h · ${(b.efficiency * 100).round()}%',
                  color: b.group == s.lastGroup ? accent : null,
                ),
              if (s.lastGroup != null && s.lastVsOwnBaselineMin != null)
                Hint('Last sleep (${s.lastGroup!.label.toLowerCase()}) was '
                    '${s.lastVsOwnBaselineMin!.abs()} min ${s.lastVsOwnBaselineMin! >= 0 ? 'longer' : 'shorter'} than usual for that kind of sleep.'),
              const SizedBox(height: 6),
              GlassCard(
                padding: const EdgeInsets.all(12),
                radius: 16,
                child: Row(
                  children: [
                    const Icon(Icons.sensors_rounded, size: 18, color: AppColors.mint),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Sessions start whenever you lie down, day or night. '
                        'Recorded: ${s.daySessions} daytime sleeps, ${s.naps} naps in the last 4 weeks.',
                        style: AppText.body(12, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

Future<void> _relabel(BuildContext context, WidgetRef ref, DateTime bedtime, SleepContext current,
    SleepContext detected, bool corrected) async {
  final picked = await showNuviaSheet<SleepContext>(
    context,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SheetHandle(),
          const SizedBox(height: 16),
          Text('What kind of sleep was this?', style: AppText.display(19)),
          const SizedBox(height: 4),
          Text('${shortDate(bedtime)} at ${hhmm(bedtime)} · NUVIA detected: ${detected.label}',
              style: AppText.body(12.5)),
          const SizedBox(height: 12),
          for (final c in SleepContext.values)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(c == current ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  color: c == current ? AppColors.lilac : AppColors.textLow),
              title: Text(c.label, style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w600)),
              subtitle: c == detected ? Text('As detected', style: AppText.body(11.5)) : null,
              onTap: () => Navigator.pop(ctx, c),
            ),
        ],
      ),
    ),
  );
  if (picked == null || picked == current) return;
  // Choosing the detected label removes the correction instead of storing a copy of it.
  ref.read(modeProgramsProvider.notifier).setSleepLabel(bedtime, picked == detected ? null : picked.name);
  if (context.mounted) {
    showNuviaSnack(
        context, picked == detected ? 'Back to the detected label' : 'Saved as ${picked.label.toLowerCase()}');
  }
}
