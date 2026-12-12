import 'package:material_ui/material_ui.dart';

import '../../../../core/models/sleep_mode.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/glass_card.dart';
import '../mode_content.dart';
import 'hub_item_sheet.dart';

/// A mode's tips, how-tos and stories as one compact, collapsible card.
///
/// Replaces the large carousel cards and full-height pop-ups: the section is a
/// single line until opened, a tip opens in place to show its steps, and only
/// stories (which have a read-aloud player) still open in a sheet.
class CompactTipsSection extends StatefulWidget {
  const CompactTipsSection({
    super.key,
    required this.section,
    required this.items,
    required this.mode,
    this.initiallyOpen = false,
  });

  final HubSection section;

  /// The section's items after any filter (Baby & Parent: age and challenge).
  final List<HubItem> items;
  final SleepMode mode;
  final bool initiallyOpen;

  @override
  State<CompactTipsSection> createState() => _CompactTipsSectionState();
}

class _CompactTipsSectionState extends State<CompactTipsSection> {
  late bool _open = widget.initiallyOpen;
  String? _expanded; // title of the tip showing its steps

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    if (items.isEmpty) return const SizedBox.shrink();
    final accent = widget.mode.colors.first;
    final stories = items.where((i) => i.isStory).length;
    final count = stories == items.length
        ? '${items.length} ${items.length == 1 ? 'story' : 'stories'}'
        : '${items.length} ${items.length == 1 ? 'idea' : 'ideas'}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        padding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
        radius: 20,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              label: '${widget.section.title}, $count',
              child: InkWell(
                key: ValueKey('tips-header-${widget.section.title}'),
                borderRadius: BorderRadius.circular(14),
                onTap: () => setState(() => _open = !_open),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Icon(stories == items.length ? Icons.auto_stories_rounded : Icons.tips_and_updates_rounded,
                          size: 18, color: accent),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(widget.section.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.body(13.5, color: AppColors.textHi, weight: FontWeight.w700)),
                            Text(_open ? widget.section.subtitle : count,
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body(11.5)),
                          ],
                        ),
                      ),
                      AnimatedRotation(
                        turns: _open ? 0.5 : 0,
                        duration: const Duration(milliseconds: 220),
                        child: const Icon(Icons.expand_more_rounded, color: AppColors.textLow),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: _open
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [for (final item in items) _row(item, accent)],
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(HubItem item, Color accent) {
    final open = _expanded == item.title;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(height: 1, color: Colors.white.withValues(alpha: 0.06)),
        InkWell(
          key: ValueKey('tip-${item.title}'),
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            if (item.isStory) {
              showHubItemSheet(context, item, widget.mode); // the read-aloud player
            } else {
              setState(() => _expanded = open ? null : item.title);
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(shape: BoxShape.circle, gradient: widget.mode.gradient),
                  child: Icon(item.icon, color: Colors.white, size: 16),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.body(13, color: AppColors.textHi, weight: FontWeight.w700)),
                      Text(item.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body(11.5)),
                    ],
                  ),
                ),
                if (item.meta.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Text(item.meta, style: AppText.body(11, color: AppColors.textLow)),
                ],
                const SizedBox(width: 4),
                Icon(
                  item.isStory
                      ? Icons.play_circle_outline_rounded
                      : open
                          ? Icons.remove_rounded
                          : Icons.add_rounded,
                  size: 18,
                  color: accent,
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: open ? _steps(item, accent) : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }

  Widget _steps(HubItem item, Color accent) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 0, 8, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (item.intro.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(item.intro, style: AppText.body(12, color: AppColors.textMid, height: 1.4)),
            ),
          for (var i = 0; i < item.steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 18,
                    child: Text('${i + 1}.', style: AppText.body(12, color: accent, weight: FontWeight.w800)),
                  ),
                  Expanded(child: Text(item.steps[i], style: AppText.body(12.5, color: AppColors.textHi, height: 1.4))),
                ],
              ),
            ),
          if (item.tag.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: ChipTag(item.tag, color: accent)),
        ],
      ),
    );
  }
}
