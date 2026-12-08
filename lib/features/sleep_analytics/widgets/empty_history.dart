import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/motion.dart';

/// Shown by Day, Week and Month when no night has been recorded yet.
class EmptyHistory extends StatelessWidget {
  const EmptyHistory({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 130),
      children: [
        FadeSlideIn(
          child: GlassCard(
            child: Column(
              children: [
                const IconBubble(Icons.nights_stay_rounded, color: AppColors.lavender, size: 56),
                const SizedBox(height: 14),
                Text('No nights recorded yet', textAlign: TextAlign.center, style: AppText.display(18)),
                const SizedBox(height: 6),
                Text(
                  'Sleep on your NUVIA mattress and your first report will appear here in the morning.',
                  textAlign: TextAlign.center,
                  style: AppText.body(12.5),
                ),
                const SizedBox(height: 16),
                for (final (icon, text) in const [
                  (Icons.insights_rounded, 'A score and sleep timeline for every night'),
                  (Icons.compare_arrows_rounded, 'After 7 nights: how each night compares with your usual'),
                  (Icons.calendar_month_rounded, 'Week and month trends for every sensor'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      children: [
                        Icon(icon, size: 16, color: AppColors.lavender),
                        const SizedBox(width: 10),
                        Expanded(child: Text(text, style: AppText.body(12, color: AppColors.textMid))),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
