import 'package:material_ui/material_ui.dart';

import '../../../../core/models/sleep_mode.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/glass_card.dart';
import '../../../../core/widgets/motion.dart';
import '../mode_content.dart';
import 'hub_item_sheet.dart';

// Building blocks of a mode space (see ModeHubScreen).

class HubStatTile extends StatelessWidget {
  const HubStatTile(this.icon, this.label, this.value, this.color, {super.key});
  final IconData icon;
  final String label, value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(14),
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 10),
          Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.display(19)),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.body(11.5)),
        ],
      ),
    );
  }
}

class HubCarouselCard extends StatelessWidget {
  const HubCarouselCard({super.key, required this.item, required this.mode});
  final HubItem item;
  final SleepMode mode;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: () => showHubItemSheet(context, item, mode),
      child: Container(
        width: 188,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            colors: [mode.colors.first.withValues(alpha: 0.32), mode.colors.last.withValues(alpha: 0.1)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: mode.colors.first.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: mode.gradient),
              child: Icon(item.icon, color: Colors.white, size: 24),
            ),
            const Spacer(),
            Text(item.tag.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.label.copyWith(color: Colors.white70)),
            const SizedBox(height: 4),
            Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.display(15.5, height: 1.25)),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.schedule_rounded, size: 13, color: Colors.white60),
                const SizedBox(width: 4),
                Text(item.meta, style: AppText.body(11.5, color: Colors.white70)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class HubListTile extends StatelessWidget {
  const HubListTile({super.key, required this.item, required this.mode});
  final HubItem item;
  final SleepMode mode;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(14),
      radius: 20,
      onTap: () => showHubItemSheet(context, item, mode),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(shape: BoxShape.circle, gradient: mode.gradient),
            child: Icon(item.icon, color: Colors.white, size: 23),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title, style: AppText.body(14.5, color: AppColors.textHi, weight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(item.subtitle, style: AppText.body(12)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    ChipTag(item.tag, color: mode.colors.first),
                    const SizedBox(width: 8),
                    Text(item.meta, style: AppText.body(11.5, color: AppColors.textLow)),
                  ],
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textLow),
        ],
      ),
    );
  }
}

class HubPickCard extends StatelessWidget {
  const HubPickCard({super.key, required this.item, required this.mode});
  final HubItem item;
  final SleepMode mode;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: () => showHubItemSheet(context, item, mode),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: LinearGradient(
            colors: [mode.colors.first.withValues(alpha: 0.5), mode.colors.last.withValues(alpha: 0.25)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        ),
        child: Row(
          children: [
            Floating(
              amplitude: 3,
              period: const Duration(seconds: 5),
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.2)),
                child: Icon(item.icon, color: Colors.white, size: 28),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("TONIGHT'S PICK", style: AppText.label.copyWith(color: Colors.white70)),
                  const SizedBox(height: 3),
                  Text(item.title, style: AppText.display(17, height: 1.25)),
                  const SizedBox(height: 3),
                  Text('${item.subtitle} · ${item.meta}', style: AppText.body(12, color: Colors.white70)),
                ],
              ),
            ),
            const Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 34),
          ],
        ),
      ),
    );
  }
}
