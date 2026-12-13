import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/starfield_background.dart';
import '../audio/sound_player.dart';

/// Page frame shared by every Settings screen: the night sky without clouds,
/// a back button and title, then the content in one scrolling column.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key, required this.title, required this.children, this.stopSoundsOnExit = false});
  final String title;
  final List<Widget> children;

  /// Stops a preview or test alarm when the user leaves the page.
  final bool stopSoundsOnExit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void back() {
      if (stopSoundsOnExit) ref.read(playbackProvider.notifier).stop();
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/home'); // opened directly (e.g. a web link): nothing below to return to
      }
    }

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && stopSoundsOnExit) ref.read(playbackProvider.notifier).stop();
      },
      child: Scaffold(
        body: StarfieldBackground(
          showClouds: false,
          child: SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
              children: [
                FadeSlideIn(
                  child: Row(
                    children: [
                      CircleIconButton(icon: Icons.arrow_back_rounded, onTap: back),
                      const SizedBox(width: 14),
                      Expanded(child: Text(title, style: AppText.display(22, weight: FontWeight.w700))),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                ...children,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Small uppercase heading above a group of rows.
class SettingsSectionLabel extends StatelessWidget {
  const SettingsSectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(6, 24, 6, 8),
        child: Text(text.toUpperCase(), style: AppText.label),
      );
}

/// Rows in one card, separated by thin dividers.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(Divider(height: 1, thickness: 1, indent: 62, endIndent: 16, color: Colors.white.withValues(alpha: 0.07)));
      }
      rows.add(children[i]);
    }
    return GlassCard(padding: const EdgeInsets.symmetric(vertical: 4), radius: 20, child: Column(children: rows));
  }
}

/// A short explanation under a group.
class SettingsNote extends StatelessWidget {
  const SettingsNote(this.text, {super.key, this.icon});
  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (icon != null) ...[
              Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icon, size: 14, color: AppColors.textLow)),
              const SizedBox(width: 6),
            ],
            Expanded(child: Text(text, style: AppText.body(12, color: AppColors.textLow, height: 1.45))),
          ],
        ),
      );
}

/// One settings row: icon, title, optional subtitle, and a trailing control.
/// [enabled] false greys the row out and ignores taps.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.color = AppColors.lavender,
    this.trailing,
    this.onTap,
    this.enabled = true,
    this.tag,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color color;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool enabled;

  /// Small label after the title (e.g. "Phone" for a real phone reminder).
  final String? tag;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          IconBubble(icon, color: color, size: 34),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(title, style: AppText.body(14.5, color: AppColors.textHi, weight: FontWeight.w700)),
                    if (tag != null) _Tag(tag!),
                  ],
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: AppText.body(12.5, height: 1.35)),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 10), trailing!],
        ],
      ),
    );
    final content = Opacity(opacity: enabled ? 1 : 0.45, child: row);
    if (onTap == null || !enabled) return content;
    return Pressable(onTap: onTap, scale: 0.98, child: content);
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          color: Colors.white.withValues(alpha: 0.08),
        ),
        child: Text(text, style: AppText.body(10.5, weight: FontWeight.w700, color: AppColors.textMid)),
      );
}

/// A row with a switch. Tapping anywhere on the row flips it.
class SettingsSwitchRow extends StatelessWidget {
  const SettingsSwitchRow({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.color = AppColors.lavender,
    this.enabled = true,
    this.tag,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Color color;
  final bool enabled;
  final String? tag;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: SettingsRow(
          icon: icon,
          title: title,
          subtitle: subtitle,
          color: color,
          enabled: enabled,
          tag: tag,
          onTap: () => onChanged(!value),
          trailing: Switch(value: value, onChanged: enabled ? onChanged : null),
        ),
      );
}

/// A row that opens another page; shows the current value before the chevron.
class SettingsNavRow extends StatelessWidget {
  const SettingsNavRow({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.value,
    this.color = AppColors.lavender,
    this.enabled = true,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? value;
  final VoidCallback onTap;
  final Color color;
  final bool enabled;

  @override
  Widget build(BuildContext context) => SettingsRow(
        icon: icon,
        title: title,
        subtitle: subtitle,
        color: color,
        enabled: enabled,
        onTap: onTap,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (value != null)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Text(value!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(13, color: AppColors.textMid, weight: FontWeight.w600)),
              ),
            const SizedBox(width: 2),
            const Icon(Icons.chevron_right_rounded, color: AppColors.textLow),
          ],
        ),
      );
}
