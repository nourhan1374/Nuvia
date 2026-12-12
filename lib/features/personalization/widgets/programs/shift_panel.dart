import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/api/api_client.dart';
import '../../../../core/models/sleep_mode.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../logic/mode_insights.dart';
import '../../logic/schedule_math.dart';
import '../../state/mode_insight_providers.dart';
import '../../state/mode_programs.dart';
import '../../state/personalization_providers.dart';
import 'program_common.dart';

/// Shift Worker mode (MR11–MR14), laid out like a shift board: the rota as a
/// two-week calendar, the next sleep windows on a 24-hour timeline, then the
/// sleep log and the baselines kept per kind of sleep.
class ShiftPanel extends StatelessWidget {
  const ShiftPanel({super.key, required this.mode});
  final SleepMode mode;

  /// One colour per shift, used on the rota, the timeline and the legend.
  static Color shiftColor(ShiftType t) => switch (t) {
        ShiftType.day => AppColors.amber,
        ShiftType.evening => AppColors.coral,
        ShiftType.night => const Color(0xFF8B8FFF),
        ShiftType.off => AppColors.textLow,
      };

  static const sleepColor = AppColors.teal;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _RotaCard(mode: mode), // MR11
        _WindowsCard(mode: mode), // MR14
        _SleepLogCard(mode: mode), // MR12
        _BaselinesCard(mode: mode), // MR13
      ],
    );
  }
}

String _hhmm(TimeOfDay t) => tod(t);

// ───────────────────────── Rota (MR11) ─────────────────────────

class _RotaCard extends ConsumerStatefulWidget {
  const _RotaCard({required this.mode});
  final SleepMode mode;

  @override
  ConsumerState<_RotaCard> createState() => _RotaCardState();
}

class _RotaCardState extends ConsumerState<_RotaCard> {
  int _page = 0; // 0 = the two weeks starting this Monday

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
  Widget build(BuildContext context) {
    final today = dayOnly(ref.watch(clockProvider)());
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final start = monday.add(Duration(days: 14 * _page));
    final end = start.add(const Duration(days: 13));
    final shifts = ref.watch(modeProgramsProvider).shifts;
    final s = ref.watch(shiftInsightProvider);
    final byDay = {for (final e in shifts) dayOnly(e.date): e.type};
    final counts = rotaCounts(shifts, start, 14);
    final ctrl = ref.read(modeProgramsProvider.notifier);
    final accent = widget.mode.colors.first;
    // Patterns fill from today when today is on show, otherwise from the first day shown.
    final fillFrom = today.isAfter(start) && !today.isAfter(end) ? today : start;
    final fillDays = end.difference(fillFrom).inDays + 1;

    return ProgramCard(
      icon: Icons.calendar_month_rounded,
      title: 'Your rota',
      subtitle: 'Tap a day to set its shift',
      color: accent,
      badge: ChipTag(s.pattern, color: accent),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                key: const ValueKey('rota-prev'),
                tooltip: 'Earlier',
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() => _page--),
                icon: const Icon(Icons.chevron_left_rounded, color: AppColors.textMid),
              ),
              Expanded(
                child: Text('${shortDate(start)} – ${shortDate(end)}',
                    key: const ValueKey('rota-range'),
                    textAlign: TextAlign.center,
                    style: AppText.body(13, color: AppColors.textHi, weight: FontWeight.w700)),
              ),
              IconButton(
                key: const ValueKey('rota-next'),
                tooltip: 'Later',
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() => _page++),
                icon: const Icon(Icons.chevron_right_rounded, color: AppColors.textMid),
              ),
            ],
          ),
          Row(
            children: [
              for (final w in weekdayShort)
                Expanded(
                  child: Text(w[0],
                      textAlign: TextAlign.center,
                      style: AppText.body(11, color: AppColors.textLow, weight: FontWeight.w700)),
                ),
            ],
          ),
          const SizedBox(height: 4),
          for (var week = 0; week < 2; week++)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: () {
                        final d = start.add(Duration(days: week * 7 + i));
                        return _RotaCell(
                          day: d,
                          type: byDay[d],
                          isToday: d == today,
                          isPast: d.isBefore(today),
                          onTap: () => _pick(d, byDay[d]),
                        );
                      }(),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Text(
            counts.isEmpty
                ? 'No shifts in these two weeks yet.'
                : [
                    for (final t in ShiftType.values)
                      if ((counts[t] ?? 0) > 0) '${counts[t]} ${t.label.toLowerCase()}',
                  ].join(' · '),
            key: const ValueKey('rota-counts'),
            style: AppText.body(12, color: AppColors.textMid, weight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Fill:', style: AppText.body(12, color: AppColors.textLow)),
              for (final (name, pattern) in _patterns)
                _SmallButton(
                  key: ValueKey('pattern-$name'),
                  label: name,
                  onTap: () {
                    ctrl.applyPattern(fillFrom, pattern, days: fillDays);
                    showNuviaSnack(context, '$name filled from ${shortDate(fillFrom)} to ${shortDate(end)}');
                  },
                ),
              if (counts.isNotEmpty)
                _SmallButton(
                  key: const ValueKey('rota-clear'),
                  label: 'Clear',
                  color: AppColors.coral,
                  onTap: () {
                    final before = [...shifts];
                    ctrl.clearShifts(start, 14);
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(SnackBar(
                        content: const Text('These two weeks were cleared'),
                        action: SnackBarAction(
                          label: 'Undo',
                          onPressed: () {
                            for (final e in before) {
                              if (!e.date.isBefore(start) && e.date.isBefore(start.add(const Duration(days: 14)))) {
                                ctrl.setShift(e.date, e.type);
                              }
                            }
                          },
                        ),
                      ));
                  },
                ),
            ],
          ),
          const SizedBox(height: 10),
          _legend(),
        ],
      ),
    );
  }

  Widget _legend() => Wrap(
        spacing: 12,
        runSpacing: 4,
        children: [
          for (final t in ShiftType.values)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: ShiftPanel.shiftColor(t), borderRadius: BorderRadius.circular(2))),
              const SizedBox(width: 4),
              Text(t.isWork ? '${t.label} ${_hhmm(t.start)}–${_hhmm(t.end)}' : 'Off',
                  style: AppText.body(10.5, color: AppColors.textLow)),
            ]),
        ],
      );

  Future<void> _pick(DateTime day, ShiftType? current) async {
    final picked = await showNuviaSheet<String>(
      context,
      // ListTiles need a Material of their own inside the sheet's card.
      builder: (ctx) => Material(
        type: MaterialType.transparency,
        child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetHandle(),
            const SizedBox(height: 16),
            Text(shortDate(day), style: AppText.display(19)),
            const SizedBox(height: 10),
            for (final t in ShiftType.values)
              ListTile(
                key: ValueKey('shift-option-${t.name}'),
                contentPadding: EdgeInsets.zero,
                leading: Icon(t.icon, color: ShiftPanel.shiftColor(t)),
                title: Text(t.isWork ? '${t.label} shift' : 'Day off',
                    style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w600)),
                subtitle: t.isWork ? Text('${_hhmm(t.start)}–${_hhmm(t.end)}', style: AppText.body(12)) : null,
                trailing: t == current ? Icon(Icons.check_rounded, color: ShiftPanel.shiftColor(t)) : null,
                onTap: () => Navigator.pop(ctx, t.name),
              ),
            if (current != null)
              ListTile(
                key: const ValueKey('shift-option-clear'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.backspace_outlined, color: AppColors.textLow),
                title: Text('No shift', style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w600)),
                onTap: () => Navigator.pop(ctx, 'clear'),
              ),
          ],
        ),
      ),
      ),
    );
    if (picked == null || !mounted) return;
    final ctrl = ref.read(modeProgramsProvider.notifier);
    if (picked == 'clear') {
      ctrl.clearShift(day);
    } else {
      ctrl.setShift(day, ShiftType.values.byName(picked));
    }
  }
}

class _RotaCell extends StatelessWidget {
  const _RotaCell({required this.day, required this.type, required this.isToday, required this.isPast, required this.onTap});
  final DateTime day;
  final ShiftType? type;
  final bool isToday;
  final bool isPast;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = type == null ? null : ShiftPanel.shiftColor(type!);
    final work = type != null && type!.isWork;
    return Semantics(
      button: true,
      label: '${shortDate(day)}: ${type == null ? 'no shift' : work ? '${type!.label} shift' : 'day off'}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: InkWell(
          key: ValueKey('rota-day-${isoDay(day)}'),
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Opacity(
            opacity: isPast ? 0.55 : 1,
            child: Container(
              height: 46,
              decoration: BoxDecoration(
                color: c == null ? Colors.white.withValues(alpha: 0.04) : c.withValues(alpha: work ? 0.28 : 0.10),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: isToday ? Colors.white70 : (c ?? Colors.white).withValues(alpha: 0.18),
                    width: isToday ? 1.5 : 1),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('${day.day}',
                      style: AppText.body(12, color: AppColors.textHi, weight: isToday ? FontWeight.w800 : FontWeight.w600)),
                  const SizedBox(height: 2),
                  Icon(type?.icon ?? Icons.add_rounded, size: 14, color: c ?? AppColors.textLow.withValues(alpha: 0.6)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SmallButton extends StatelessWidget {
  const _SmallButton({super.key, required this.label, required this.onTap, this.color});
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: (color ?? Colors.white).withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: (color ?? Colors.white).withValues(alpha: 0.15)),
          ),
          child: Text(label, style: AppText.body(12, color: color ?? AppColors.textHi, weight: FontWeight.w600)),
        ),
      );
}

// ───────────────────────── Sleep windows timeline (MR14) ─────────────────────────

class _WindowsCard extends ConsumerStatefulWidget {
  const _WindowsCard({required this.mode});
  final SleepMode mode;

  @override
  ConsumerState<_WindowsCard> createState() => _WindowsCardState();
}

class _WindowsCardState extends ConsumerState<_WindowsCard> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(shiftInsightProvider);
    final blackout = ref.watch(modePrefsProvider('shift')).isOn('Blackout reminder');
    final windows = s.windows;
    final i = windows.isEmpty ? 0 : _selected.clamp(0, windows.length - 1).toInt();

    return ProgramCard(
      icon: Icons.bedtime_rounded,
      title: 'Sleep windows',
      subtitle: 'Your next shifts on a 24-hour line',
      color: ShiftPanel.sleepColor,
      child: windows.isEmpty
          ? const EmptyLine('Add working shifts to the rota to get sleep windows.', icon: Icons.event_busy_rounded)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (k, w) in windows.indexed)
                  _WindowRow(window: w, selected: k == i, onTap: () => setState(() => _selected = k), index: k),
                const _HourAxis(),
                const SizedBox(height: 10),
                Container(
                  key: const ValueKey('window-detail'),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sleep ${_hhmm(windows[i].sleepStart)}–${_hhmm(windows[i].sleepEnd)}'
                        '${windows[i].napStart == null ? '' : ' · nap at ${_hhmm(windows[i].napStart!)}'}',
                        style: AppText.body(13, color: ShiftPanel.sleepColor, weight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(windows[i].note, style: AppText.body(12, height: 1.4)),
                      if (blackout && windows[i].shift == ShiftType.night)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text('Blackout reminder: dark room, earplugs, phone on silent.',
                              style: AppText.body(11.5, color: AppColors.textLow)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(spacing: 12, runSpacing: 4, children: [
                  _key(ShiftPanel.sleepColor, 'Sleep'),
                  _key(AppColors.textMid, 'Shift'),
                  _key(AppColors.amber, 'Nap'),
                ]),
              ],
            ),
    );
  }

  Widget _key(Color c, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 4, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 4),
        Text(t, style: AppText.body(10.5, color: AppColors.textLow)),
      ]);
}

class _WindowRow extends StatelessWidget {
  const _WindowRow({required this.window, required this.selected, required this.onTap, required this.index});
  final ShiftWindow window;
  final bool selected;
  final VoidCallback onTap;
  final int index;

  @override
  Widget build(BuildContext context) {
    final w = window;
    final shiftC = ShiftPanel.shiftColor(w.shift);
    return InkWell(
      key: ValueKey('window-$index'),
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        decoration: BoxDecoration(
          color: selected ? Colors.white.withValues(alpha: 0.05) : null,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 74,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${weekdayShort[w.date.weekday - 1]} ${w.date.day}',
                      style: AppText.body(12, color: AppColors.textHi, weight: FontWeight.w700)),
                  Text(w.shift.label, style: AppText.body(11, color: shiftC, weight: FontWeight.w600)),
                ],
              ),
            ),
            Expanded(
              child: SizedBox(
                height: 22,
                child: LayoutBuilder(builder: (context, c) {
                  final width = c.maxWidth;
                  Widget bar((double, double) span, Color color, double h, double top) => Positioned(
                        left: span.$1 * width,
                        width: (span.$2 - span.$1) * width < 2 ? 2 : (span.$2 - span.$1) * width,
                        top: top,
                        height: h,
                        child: Container(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
                      );
                  return Stack(
                    children: [
                      Positioned.fill(
                          top: 10,
                          bottom: 10,
                          child: Container(color: Colors.white.withValues(alpha: 0.06))),
                      for (final sp in daySpans(w.shift.start, w.shift.end)) bar(sp, shiftC.withValues(alpha: 0.45), 6, 2),
                      for (final sp in daySpans(w.sleepStart, w.sleepEnd)) bar(sp, ShiftPanel.sleepColor, 8, 12),
                      if (w.napStart != null)
                        for (final sp in daySpans(w.napStart!, shiftTime(w.napStart!, 30)))
                          bar(sp, AppColors.amber, 8, 12),
                    ],
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HourAxis extends StatelessWidget {
  const _HourAxis();
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 78),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final h in const ['00', '06', '12', '18', '24'])
              Text(h, style: AppText.body(10, color: AppColors.textLow)),
          ],
        ),
      );
}

// ───────────────────────── Sleep log (MR12) ─────────────────────────

class _SleepLogCard extends ConsumerWidget {
  const _SleepLogCard({required this.mode});
  final SleepMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(recentSessionsProvider);
    return ProgramCard(
      icon: Icons.edit_calendar_rounded,
      title: 'Sleep log',
      subtitle: 'Any time of day · tap a type to correct it',
      color: AppColors.lilac,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (useMockData)
            const Padding(padding: EdgeInsets.only(bottom: 8), child: DemoBadge(text: 'Demo nights')),
          if (sessions.isEmpty)
            const EmptyLine('Sleeps appear here as the mattress records them.', icon: Icons.bedtime_off_rounded)
          else ...[
            Row(
              children: [
                Expanded(flex: 3, child: Text('DATE', style: AppText.label)),
                Expanded(flex: 4, child: Text('IN BED', style: AppText.label)),
                Expanded(flex: 2, child: Text('SLEPT', style: AppText.label)),
                Expanded(flex: 4, child: Text('TYPE', textAlign: TextAlign.right, style: AppText.label)),
              ],
            ),
            const SizedBox(height: 4),
            for (final (night, ctx, corrected) in sessions)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.06)))),
                child: Row(
                  children: [
                    Expanded(
                        flex: 3,
                        child: Text('${weekdayShort[night.bedtime.weekday - 1]} ${night.bedtime.day}',
                            style: AppText.body(12, color: AppColors.textMid))),
                    Expanded(
                        flex: 4,
                        child: Text('${hhmm(night.bedtime)}–${hhmm(night.wakeTime)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.body(12, color: AppColors.textHi))),
                    Expanded(
                        flex: 2,
                        child: Text('${(night.durationMin / 60).toStringAsFixed(1)}h',
                            style: AppText.body(12, color: AppColors.textHi, weight: FontWeight.w700))),
                    Expanded(
                      flex: 4,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: InkWell(
                          key: ValueKey('sleep-type-${sleepKey(night.bedtime)}'),
                          borderRadius: BorderRadius.circular(12),
                          onTap: () =>
                              _relabel(context, ref, night.bedtime, ctx, SleepContext.detected(night), corrected),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: (corrected ? AppColors.lilac : AppColors.sky).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              corrected ? '${_short(ctx)} ✎' : _short(ctx),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.body(11.5,
                                  color: corrected ? AppColors.lilac : AppColors.sky, weight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const Hint('✎ = corrected by you. Corrections are saved with your account and decide which baseline a '
                'sleep counts towards.'),
          ],
        ],
      ),
    );
  }

  static String _short(SleepContext c) => switch (c) {
        SleepContext.night => 'Night',
        SleepContext.day => 'Day sleep',
        SleepContext.nap => 'Nap',
      };
}

Future<void> _relabel(BuildContext context, WidgetRef ref, DateTime bedtime, SleepContext current,
    SleepContext detected, bool corrected) async {
  final picked = await showNuviaSheet<SleepContext>(
    context,
    builder: (ctx) => Material(
      type: MaterialType.transparency,
      child: Padding(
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
              key: ValueKey('relabel-${c.name}'),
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

// ───────────────────────── Baselines per kind of sleep (MR13) ─────────────────────────

class _BaselinesCard extends ConsumerWidget {
  const _BaselinesCard({required this.mode});
  final SleepMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(shiftInsightProvider);
    final accent = mode.colors.first;
    final longest = s.baselines.fold<double>(1, (a, b) => b.durationMin.median > a ? b.durationMin.median : a);

    return ProgramCard(
      icon: Icons.stacked_bar_chart_rounded,
      title: 'Baselines by shift',
      subtitle: 'Each kind of sleep is compared only with itself',
      color: AppColors.sky,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (s.baselines.isEmpty)
            const EmptyLine('Baselines appear after a few recorded sleeps.', icon: Icons.hourglass_empty_rounded)
          else ...[
            Row(
              children: [
                Expanded(flex: 5, child: Text('SLEEP', style: AppText.label)),
                Expanded(flex: 2, child: Text('N', textAlign: TextAlign.right, style: AppText.label)),
                Expanded(flex: 5, child: Text('USUAL', textAlign: TextAlign.right, style: AppText.label)),
                Expanded(flex: 3, child: Text('EFF.', textAlign: TextAlign.right, style: AppText.label)),
              ],
            ),
            const SizedBox(height: 4),
            for (final b in s.baselines)
              Container(
                key: ValueKey('baseline-${b.group.name}'),
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.06)))),
                child: Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: Text(b.group.label,
                          maxLines: 2,
                          style: AppText.body(12,
                              color: b.group == s.lastGroup ? accent : AppColors.textHi, weight: FontWeight.w700)),
                    ),
                    Expanded(
                        flex: 2,
                        child: Text('${b.nights}', textAlign: TextAlign.right, style: AppText.body(12))),
                    Expanded(
                      flex: 5,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Flexible(
                            child: FractionallySizedBox(
                              widthFactor: (b.durationMin.median / longest).clamp(0.05, 1.0).toDouble(),
                              alignment: Alignment.centerRight,
                              child: Container(
                                  height: 6,
                                  margin: const EdgeInsets.only(left: 6, right: 6),
                                  decoration: BoxDecoration(
                                      color: AppColors.sky.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(3))),
                            ),
                          ),
                          Text('${(b.durationMin.median / 60).toStringAsFixed(1)}h',
                              style: AppText.body(12, color: AppColors.textHi, weight: FontWeight.w700)),
                        ],
                      ),
                    ),
                    Expanded(
                        flex: 3,
                        child: Text('${(b.efficiency * 100).round()}%',
                            textAlign: TextAlign.right, style: AppText.body(12, color: AppColors.textMid))),
                  ],
                ),
              ),
            const SizedBox(height: 6),
            if (s.lastGroup != null && s.lastVsOwnBaselineMin != null)
              Text(
                'Last sleep (${s.lastGroup!.label.toLowerCase()}) was ${s.lastVsOwnBaselineMin!.abs()} min '
                '${s.lastVsOwnBaselineMin! >= 0 ? 'longer' : 'shorter'} than usual for that kind of sleep.',
                key: const ValueKey('baseline-last'),
                style: AppText.body(12, color: AppColors.textHi, height: 1.4),
              ),
            Hint('Last 4 weeks: ${s.daySessions} daytime sleeps and ${s.naps} naps. '
                'Shift type comes from your rota, so changing it regroups these.'),
          ],
        ],
      ),
    );
  }
}
