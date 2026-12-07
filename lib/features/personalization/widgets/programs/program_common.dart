import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/glass_card.dart';
import '../../state/mode_insight_providers.dart';

/// Card used by every mode program panel: icon + title row, optional badge
/// and action, then the content.
class ProgramCard extends StatelessWidget {
  const ProgramCard({
    super.key,
    required this.icon,
    required this.title,
    required this.color,
    required this.child,
    this.subtitle,
    this.badge,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color color;
  final Widget child;
  final Widget? badge;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconBubble(icon, color: color, size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: AppText.body(14.5, color: AppColors.textHi, weight: FontWeight.w700)),
                      if (subtitle != null) Text(subtitle!, style: AppText.body(12)),
                    ],
                  ),
                ),
                if (badge != null) ...[const SizedBox(width: 8), badge!],
                if (action != null)
                  TextButton(
                    onPressed: onAction,
                    child: Text(action!, style: AppText.body(13, color: color, weight: FontWeight.w700)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

/// Marks values worked out by NUVIA as estimates (SR10).
class EstimateBadge extends StatelessWidget {
  const EstimateBadge({super.key});
  @override
  Widget build(BuildContext context) =>
      const ChipTag('Estimate', color: AppColors.sky, icon: Icons.info_outline_rounded);
}

/// Marks content made from demo data, so it is never mistaken for real data.
class DemoBadge extends StatelessWidget {
  const DemoBadge({super.key, this.text = 'Demo data'});
  final String text;
  @override
  Widget build(BuildContext context) => ChipTag(text, color: AppColors.amber, icon: Icons.science_rounded);
}

/// A label on the left, a value on the right.
class InfoLine extends StatelessWidget {
  const InfoLine(this.label, this.value, {super.key, this.color});
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: AppText.body(13))),
          const SizedBox(width: 8),
          Flexible(
            child: Text(value,
                textAlign: TextAlign.right,
                style: AppText.body(13, color: color ?? AppColors.textHi, weight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

/// Small grey explanation text.
class Hint extends StatelessWidget {
  const Hint(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(text, style: AppText.body(11.5, color: AppColors.textLow, height: 1.45)),
      );
}

/// An empty state with an icon and a short line.
class EmptyLine extends StatelessWidget {
  const EmptyLine(this.text, {super.key, this.icon = Icons.inbox_rounded});
  final String text;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(icon, size: 18, color: AppColors.textLow),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: AppText.body(13))),
        ],
      );
}

/// A notification the mode created, with who would get it or why it was held.
class NoticeTile extends StatelessWidget {
  const NoticeTile(this.notice, {super.key});
  final ModeNotice notice;

  @override
  Widget build(BuildContext context) {
    final ok = notice.wouldSend;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ok ? Icons.notifications_active_rounded : Icons.notifications_paused_rounded,
              size: 18, color: ok ? AppColors.amber : AppColors.textLow),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${hhmm(notice.at)} · ${notice.title}',
                    style: AppText.body(13, color: AppColors.textHi, weight: FontWeight.w700)),
                Text(notice.body, style: AppText.body(12)),
                Text(
                  ok ? 'Would notify: ${notice.recipients.join(', ')}' : 'Held: ${notice.heldReason}',
                  style: AppText.body(11.5, color: ok ? AppColors.mint : AppColors.textLow),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A row of selectable chips (single choice).
class ChoiceChips<T> extends StatelessWidget {
  const ChoiceChips(
      {super.key,
      required this.values,
      required this.selected,
      required this.label,
      required this.onSelected,
      required this.color});
  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onSelected;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final v in values)
          Pressable(
            onTap: () => onSelected(v),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: v == selected ? color.withValues(alpha: 0.85) : Colors.white.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white.withValues(alpha: v == selected ? 0 : 0.1)),
              ),
              child: Text(label(v),
                  style: AppText.body(12.5,
                      color: v == selected ? Colors.white : AppColors.textMid, weight: FontWeight.w700)),
            ),
          ),
      ],
    );
  }
}

/// Date picker in the app's colours.
Future<DateTime?> pickDate(BuildContext context,
        {required DateTime initial,
        required DateTime first,
        required DateTime last,
        String? help,
        Color accent = AppColors.violet}) =>
    showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      helpText: help,
      builder: (context, child) => _themed(context, child!, accent),
    );

/// Time picker in the app's colours.
Future<TimeOfDay?> pickTime(BuildContext context,
        {required TimeOfDay initial, String? help, Color accent = AppColors.violet}) =>
    showTimePicker(
      context: context,
      initialTime: initial,
      helpText: help,
      builder: (context, child) => _themed(context, child!, accent),
    );

Widget _themed(BuildContext context, Widget child, Color accent) => Theme(
      data: Theme.of(context).copyWith(
        colorScheme: ColorScheme.dark(primary: accent, surface: AppColors.surfaceHi, onSurface: AppColors.textHi),
      ),
      child: child,
    );

/// "Mon 12 Jan".
String shortDate(DateTime d) => '${weekdayShort[d.weekday - 1]} ${d.day} ${monthShort[d.month - 1]}';
