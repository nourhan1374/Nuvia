import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass_card.dart';
import '../data/night_analytics.dart';

/// "Compared with your usual": each reading of this night against the
/// median and usual range of the nights before it.
class UsualRangeCard extends StatelessWidget {
  const UsualRangeCard({super.key, required this.baseline});
  final NightBaseline baseline;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Compared with your usual', style: AppText.display(16))),
              if (baseline.ready)
                ChipTag(
                  baseline.unusual == 0 ? 'All typical' : '${baseline.unusual} unusual',
                  color: baseline.unusual == 0 ? AppColors.mint : AppColors.amber,
                ),
            ],
          ),
          Text(
            baseline.ready
                ? 'Your usual range from the ${baseline.nightsUsed} nights before this one'
                : 'Your personal baseline',
            style: AppText.body(11, color: AppColors.textLow),
          ),
          const SizedBox(height: 14),
          if (!baseline.ready) _Building(baseline) else ...[
            for (final r in baseline.rows) _Row(r),
            const SizedBox(height: 4),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 18,
                    height: 8,
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(4)),
                  ),
                  const SizedBox(width: 6),
                  Flexible(child: Text('Your usual range', style: AppText.body(11, color: AppColors.textLow))),
                ]),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 8, height: 8, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                  Flexible(child: Text('This night', style: AppText.body(11, color: AppColors.textLow))),
                ]),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Building extends StatelessWidget {
  const _Building(this.b);
  final NightBaseline b;

  @override
  Widget build(BuildContext context) {
    final done = b.nightsUsed / kMinBaselineNights;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'NUVIA learns what is normal for you from your first $kMinBaselineNights nights. '
          '${b.nightsToGo} more ${b.nightsToGo == 1 ? 'night' : 'nights'} to go.',
          style: AppText.body(12.5, height: 1.4),
        ),
        const SizedBox(height: 12),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: done),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: v,
              minHeight: 8,
              backgroundColor: Colors.white.withValues(alpha: 0.08),
              valueColor: const AlwaysStoppedAnimation(AppColors.lavender),
            ),
          ),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.c);
  final MetricComparison c;

  @override
  Widget build(BuildContext context) {
    final good = c.isGood;
    final color = c.trend == Trend.typical
        ? AppColors.textLow
        : good == null
            ? AppColors.lavender
            : good
                ? AppColors.mint
                : AppColors.coral;
    final m = c.metric;
    return Semantics(
      label: '${m.label}: ${m.format(c.value)}. ${c.trendLabel}. '
          'Usual ${m.format(c.range.low)} to ${m.format(c.range.high)}.',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(child: Text(m.label, style: AppText.body(12.5, color: AppColors.textHi, weight: FontWeight.w600))),
                Text(m.format(c.value), style: AppText.display(13.5)),
              ],
            ),
            const SizedBox(height: 6),
            _RangeBar(c: c, color: color),
            const SizedBox(height: 4),
            Row(
              children: [
                if (c.trend != Trend.typical) ...[
                  Icon(c.trend == Trend.higher ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded, size: 12, color: color),
                  const SizedBox(width: 3),
                ],
                Flexible(
                  child: Text(
                    c.trendLabel,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(11, color: color, weight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: Text(
                    'usual ${m.format(c.range.low)}–${m.format(c.range.high)}',
                    textAlign: TextAlign.end,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(11, color: AppColors.textLow),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A track with the usual range shaded and a dot for this night.
class _RangeBar extends StatelessWidget {
  const _RangeBar({required this.c, required this.color});
  final MetricComparison c;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final r = c.range;
    final pad = r.spread * 2;
    final lo = math.min(r.low - pad, c.value - pad * 0.5);
    final hi = math.max(r.high + pad, c.value + pad * 0.5);
    double f(double v) => ((v - lo) / (hi - lo)).clamp(0.0, 1.0);
    return SizedBox(
      height: 14,
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          return TweenAnimationBuilder<double>(
            tween: Tween(begin: f(r.median), end: f(c.value)),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (context, dot, _) => Stack(
              alignment: Alignment.centerLeft,
              children: [
                Container(
                  height: 4,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(2)),
                ),
                Positioned(
                  left: w * f(r.low),
                  width: math.max(4, w * (f(r.high) - f(r.low))),
                  child: Container(
                    height: 8,
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(4)),
                  ),
                ),
                Positioned(
                  left: w * f(r.median) - 1,
                  child: Container(width: 2, height: 8, color: Colors.white38),
                ),
                Positioned(
                  left: (w * dot - 7).clamp(0.0, w - 14),
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: c.trend == Trend.typical ? Colors.white : color,
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 8)],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
