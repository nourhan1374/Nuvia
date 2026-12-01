import 'package:material_ui/material_ui.dart';

import '../../../../core/models/sleep_mode.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../mode_content.dart';

/// Story reader / game guide / how-to, in the mode's own colours.
Future<void> showHubItemSheet(BuildContext context, HubItem item, SleepMode mode) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      final maxH = MediaQuery.sizeOf(sheetContext).height * 0.86;
      return Container(
        constraints: BoxConstraints(maxHeight: maxH),
        margin: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(width: 44, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4))),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(shape: BoxShape.circle, gradient: mode.gradient),
                            child: Icon(item.icon, color: Colors.white, size: 26),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                ChipTag(item.tag, color: mode.colors.first),
                                if (item.meta.isNotEmpty) ChipTag(item.meta, color: AppColors.lavender, icon: Icons.schedule_rounded),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(item.title, style: AppText.display(23, height: 1.25)),
                      const SizedBox(height: 4),
                      Text(item.subtitle, style: AppText.body(13.5)),
                      if (item.intro.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Text(item.intro, style: AppText.body(14, color: AppColors.textHi, height: 1.5)),
                      ],
                      if (item.isStory) ...[
                        const SizedBox(height: 18),
                        for (final p in item.paragraphs)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: Text(p, style: AppText.body(16, color: AppColors.textHi, height: 1.7)),
                          ),
                      ],
                      if (item.steps.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        for (var i = 0; i < item.steps.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 26,
                                  height: 26,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(shape: BoxShape.circle, gradient: mode.gradient),
                                  child: Text('${i + 1}', style: AppText.display(12.5)),
                                ),
                                const SizedBox(width: 12),
                                Expanded(child: Text(item.steps[i], style: AppText.body(14.5, color: AppColors.textHi, height: 1.45))),
                              ],
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 18),
                child: GradientButton(
                  label: item.cta,
                  icon: Icons.check_rounded,
                  gradient: mode.gradient,
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    showNuviaSnack(context, item.isStory ? 'Sweet dreams!' : 'Nice one, well done!');
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
