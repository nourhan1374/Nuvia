import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/models/sleep_mode.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../logic/mode_insights.dart';
import '../../state/mode_insight_providers.dart';
import '../../state/mode_programs.dart';
import '../../state/personalization_providers.dart';
import 'program_common.dart';

/// Student mode: today's caffeine and water with quick +/− buttons, and a
/// table of the last days. Every value comes from the student's own log
/// (saved per account), so the table changes as soon as a number does.
class IntakeTrackerCard extends ConsumerStatefulWidget {
  const IntakeTrackerCard({super.key, required this.mode});
  final SleepMode mode;

  static const caffeineColor = Color(0xFFD9A066); // coffee
  static const waterColor = AppColors.sky;

  @override
  ConsumerState<IntakeTrackerCard> createState() => _IntakeTrackerCardState();
}

class _IntakeTrackerCardState extends ConsumerState<IntakeTrackerCard> {
  int _days = 7;

  @override
  Widget build(BuildContext context) {
    final today = dayOnly(ref.watch(clockProvider)());
    final intake = ref.watch(modeProgramsProvider).intake;
    final rows = intakeRows(intake, today, days: _days);
    final todayEntry = rows.first.entry ?? IntakeDay(date: today);
    final logged = [for (final r in rows) if (r.entry != null) r.entry!];
    final notifier = ref.read(modeProgramsProvider.notifier);

    String avg(int Function(IntakeDay) f) =>
        (logged.fold<int>(0, (a, d) => a + f(d)) / logged.length).toStringAsFixed(1);

    return ProgramCard(
      icon: Icons.local_cafe_rounded,
      title: 'Caffeine & water',
      subtitle: 'Today, and the last $_days days',
      color: IntakeTrackerCard.caffeineColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CountStepper(
            keyPrefix: 'caffeine',
            icon: Icons.coffee_rounded,
            label: 'Caffeine today',
            unit: todayEntry.caffeineCups == 1 ? 'cup' : 'cups',
            value: todayEntry.caffeineCups,
            color: IntakeTrackerCard.caffeineColor,
            warn: todayEntry.caffeineCups >= IntakeDay.highCaffeine,
            onChanged: (d) => notifier.adjustIntake(today, caffeine: d),
          ),
          const SizedBox(height: 8),
          CountStepper(
            keyPrefix: 'water',
            icon: Icons.water_drop_rounded,
            label: 'Water today',
            unit: 'of ${IntakeDay.waterTarget} glasses',
            value: todayEntry.waterGlasses,
            color: IntakeTrackerCard.waterColor,
            progress: todayEntry.waterGlasses / IntakeDay.waterTarget,
            onChanged: (d) => notifier.adjustIntake(today, water: d),
          ),
          const SizedBox(height: 14),
          _tableHeader(),
          for (final r in rows) _tableRow(r, today),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  logged.isEmpty
                      ? 'Nothing logged in these days yet. Use + above, or tap a day to fill it in.'
                      : 'Average on ${logged.length} logged ${logged.length == 1 ? 'day' : 'days'}: '
                          '${avg((d) => d.caffeineCups)} cups · ${avg((d) => d.waterGlasses)} glasses',
                  style: AppText.body(11.5, color: AppColors.textLow, height: 1.4),
                ),
              ),
              TextButton(
                key: const ValueKey('intake-range'),
                onPressed: () => setState(() => _days = _days == 7 ? 14 : 7),
                child: Text(_days == 7 ? 'Show 14 days' : 'Show 7 days',
                    style: AppText.body(12, color: IntakeTrackerCard.waterColor, weight: FontWeight.w700)),
              ),
            ],
          ),
          const Hint('Caffeine logged here is also used in "Screens, caffeine & sleep" below.'),
        ],
      ),
    );
  }

  Widget _tableHeader() => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          children: [
            Expanded(flex: 4, child: Text('DAY', style: AppText.label)),
            Expanded(flex: 3, child: _headerCell(Icons.coffee_rounded, 'CUPS', IntakeTrackerCard.caffeineColor)),
            Expanded(flex: 3, child: _headerCell(Icons.water_drop_rounded, 'GLASSES', IntakeTrackerCard.waterColor)),
            const SizedBox(width: 18),
          ],
        ),
      );

  Widget _headerCell(IconData icon, String text, Color color) => Row(
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.label)),
        ],
      );

  Widget _tableRow(IntakeRow r, DateTime today) {
    final e = r.entry;
    final ago = today.difference(r.date).inDays;
    final day = ago == 0
        ? 'Today'
        : ago == 1
            ? 'Yesterday'
            : shortDate(r.date);
    Widget cell(String text, {Color? color}) => Text(text,
        style: AppText.body(13,
            color: color ?? (e == null ? AppColors.textLow : AppColors.textHi),
            weight: e == null ? FontWeight.w400 : FontWeight.w700));
    return InkWell(
      key: ValueKey('intake-row-${isoDay(r.date)}'),
      borderRadius: BorderRadius.circular(10),
      onTap: () => _editDay(r.date, e),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.06)))),
        child: Row(
          children: [
            Expanded(
                flex: 4,
                child: Text(day,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(12.5,
                        color: ago == 0 ? AppColors.textHi : AppColors.textMid,
                        weight: ago == 0 ? FontWeight.w700 : FontWeight.w500))),
            Expanded(
              flex: 3,
              child: cell(e == null ? '—' : '${e.caffeineCups}',
                  color: e != null && e.caffeineCups >= IntakeDay.highCaffeine ? AppColors.amber : null),
            ),
            Expanded(
              flex: 3,
              child: cell(e == null ? '—' : '${e.waterGlasses}',
                  color: e != null && e.waterGlasses >= IntakeDay.waterTarget ? AppColors.mint : null),
            ),
            Icon(e == null ? Icons.add_rounded : Icons.edit_rounded, size: 15, color: AppColors.textLow),
          ],
        ),
      ),
    );
  }

  Future<void> _editDay(DateTime day, IntakeDay? current) async {
    var caffeine = current?.caffeineCups ?? 0;
    var water = current?.waterGlasses ?? 0;
    final gradient = widget.mode.gradient;
    final result = await showNuviaSheet<String>(
      context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SheetHandle(),
              const SizedBox(height: 16),
              Text(shortDate(day), style: AppText.display(20)),
              Text('Caffeine and water for this day', style: AppText.body(12.5)),
              const SizedBox(height: 14),
              CountStepper(
                keyPrefix: 'edit-caffeine',
                icon: Icons.coffee_rounded,
                label: 'Caffeine',
                unit: caffeine == 1 ? 'cup' : 'cups',
                value: caffeine,
                color: IntakeTrackerCard.caffeineColor,
                warn: caffeine >= IntakeDay.highCaffeine,
                onChanged: (d) => setSheet(() => caffeine = (caffeine + d).clamp(0, IntakeDay.maxPerDay).toInt()),
              ),
              const SizedBox(height: 8),
              CountStepper(
                keyPrefix: 'edit-water',
                icon: Icons.water_drop_rounded,
                label: 'Water',
                unit: 'glasses',
                value: water,
                color: IntakeTrackerCard.waterColor,
                onChanged: (d) => setSheet(() => water = (water + d).clamp(0, IntakeDay.maxPerDay).toInt()),
              ),
              const SizedBox(height: 18),
              GradientButton(
                key: const ValueKey('intake-save'),
                label: 'Save',
                icon: Icons.check_rounded,
                gradient: gradient,
                onPressed: () => Navigator.pop(ctx, 'save'),
              ),
              if (current != null)
                Center(
                  child: TextButton(
                    key: const ValueKey('intake-clear'),
                    onPressed: () => Navigator.pop(ctx, 'clear'),
                    child: Text('Clear this day',
                        style: AppText.body(13, color: AppColors.coral, weight: FontWeight.w700)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || result == null) return;
    final notifier = ref.read(modeProgramsProvider.notifier);
    if (result == 'clear') {
      notifier.clearIntake(day);
      showNuviaSnack(context, '${shortDate(day)} cleared', icon: Icons.delete_outline_rounded);
    } else {
      notifier.setIntake(day, caffeineCups: caffeine, waterGlasses: water);
      showNuviaSnack(context, '${shortDate(day)} saved');
    }
  }
}

/// A count with − and + buttons. − is disabled at zero.
class CountStepper extends StatelessWidget {
  const CountStepper({
    super.key,
    required this.keyPrefix,
    required this.icon,
    required this.label,
    required this.unit,
    required this.value,
    required this.color,
    required this.onChanged,
    this.warn = false,
    this.progress,
  });

  final String keyPrefix;
  final IconData icon;
  final String label;
  final String unit;
  final int value;
  final Color color;

  /// Called with −1 or +1.
  final ValueChanged<int> onChanged;
  final bool warn;

  /// 0–1 towards a target, drawn as a thin bar. Null = no bar.
  final double? progress;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: (warn ? AppColors.amber : color).withValues(alpha: warn ? 0.6 : 0.25)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body(12, color: AppColors.textMid, weight: FontWeight.w700)),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text('$value', key: ValueKey('$keyPrefix-value'), style: AppText.display(20)),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(unit, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body(11.5)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              _RoundButton(
                key: ValueKey('$keyPrefix-minus'),
                icon: Icons.remove_rounded,
                tooltip: 'Less ${label.toLowerCase()}',
                color: color,
                onTap: value > 0 ? () => onChanged(-1) : null,
              ),
              const SizedBox(width: 8),
              _RoundButton(
                key: ValueKey('$keyPrefix-plus'),
                icon: Icons.add_rounded,
                tooltip: 'More ${label.toLowerCase()}',
                color: color,
                onTap: value < IntakeDay.maxPerDay ? () => onChanged(1) : null,
              ),
            ],
          ),
          if (progress != null) ...[
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: progress!.clamp(0.0, 1.0).toDouble(),
                minHeight: 4,
                backgroundColor: Colors.white.withValues(alpha: 0.08),
                valueColor: AlwaysStoppedAnimation(progress! >= 1 ? AppColors.mint : color),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({super.key, required this.icon, required this.tooltip, required this.color, this.onTap});
  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: tooltip,
      child: InkResponse(
        onTap: onTap,
        radius: 20,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: enabled ? color.withValues(alpha: 0.22) : Colors.white.withValues(alpha: 0.05),
          ),
          child: Icon(icon, size: 17, color: enabled ? Colors.white : AppColors.textLow.withValues(alpha: 0.5)),
        ),
      ),
    );
  }
}
