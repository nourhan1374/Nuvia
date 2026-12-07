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
import 'weekly_chart.dart';

/// Travel / Jet Lag mode (MR15–MR18): the trip, a gradual plan before and
/// after it, adjustment progress after return, and travel nights kept out of
/// the baseline.
class TravelPanel extends ConsumerWidget {
  const TravelPanel({super.key, required this.mode});
  final SleepMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = ref.watch(modeProgramsProvider).trip;
    final plan = ref.watch(jetLagPlanProvider);
    final progress = ref.watch(returnProgressProvider);
    final excluded = ref.watch(excludedTravelNightsProvider);
    final accent = mode.colors.first;
    final today = dayOnly(DateTime.now());

    return Column(
      children: [
        // MR15
        ProgramCard(
          icon: Icons.flight_takeoff_rounded,
          title: trip == null ? 'Plan a trip' : 'Trip to ${trip.destination}',
          subtitle: trip == null
              ? 'Dates and destination time zone'
              : '${shortDate(trip.departure)} → ${shortDate(trip.returnDate)}',
          color: accent,
          action: trip == null ? 'Add' : 'Edit',
          onAction: () => _editTrip(context, ref, trip),
          child: trip == null
              ? const EmptyLine('Add a trip to get a gradual bedtime plan.', icon: Icons.public_rounded)
              : Column(
                  children: [
                    InfoLine('Time difference', _diffLabel(wrappedDifference(trip.differenceMin))),
                    InfoLine('Direction',
                        wrappedDifference(trip.differenceMin) > 0 ? 'East: shift earlier' : 'West: shift later'),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () {
                          ref.read(modeProgramsProvider.notifier).clearTrip();
                          showNuviaSnack(context, 'Trip removed', icon: Icons.delete_outline_rounded);
                        },
                        icon: const Icon(Icons.delete_outline_rounded, size: 16, color: AppColors.textLow),
                        label: Text('Remove trip', style: AppText.body(12.5)),
                      ),
                    ),
                  ],
                ),
        ),

        // MR16
        if (trip != null)
          ProgramCard(
            icon: Icons.route_rounded,
            title: 'Gradual shift plan',
            subtitle: 'Up to one hour a day',
            color: AppColors.teal,
            child: plan.isEmpty
                ? const EmptyLine('Less than an hour of difference — keep your usual schedule.',
                    icon: Icons.check_circle_outline_rounded)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (i, d) in plan.indexed) ...[
                        if (i == 0 || plan[i - 1].beforeTrip != d.beforeTrip)
                          Padding(
                            padding: const EdgeInsets.only(top: 6, bottom: 4),
                            child: Text(d.beforeTrip ? 'BEFORE DEPARTURE' : 'AFTER RETURN', style: AppText.label),
                          ),
                        InfoLine(
                          '${d.date == today ? 'Today · ' : ''}${shortDate(d.date)}',
                          '${tod(d.bedtime)} → ${tod(d.wake)}  (${d.shiftMin == 0 ? 'usual' : '${d.shiftMin > 0 ? '+' : '−'}${(d.shiftMin.abs() / 60).toStringAsFixed(d.shiftMin.abs() % 60 == 0 ? 0 : 1)}h'})',
                          color: d.date == today ? AppColors.teal : null,
                        ),
                      ],
                      Hint(plan.first.tip),
                    ],
                  ),
          ),

        // MR17
        if (progress != null)
          ProgramCard(
            icon: Icons.home_rounded,
            title: 'Back to your baseline',
            color: AppColors.mint,
            badge: progress.started ? const EstimateBadge() : null,
            child: !progress.started
                ? const EmptyLine('Progress starts after you return home.', icon: Icons.hourglass_empty_rounded)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LinearProgressIndicator(
                          value: progress.percent / 100,
                          color: AppColors.mint,
                          backgroundColor: Colors.white12,
                          minHeight: 8),
                      const SizedBox(height: 8),
                      InfoLine('Adjusted', '${progress.percent}%'),
                      InfoLine('Nights back home', '${progress.nightsBack}'),
                      if (progress.bedtimeOffMin != null)
                        InfoLine('Bedtime vs usual',
                            '${progress.bedtimeOffMin! >= 0 ? '+' : '−'}${progress.bedtimeOffMin!.abs()} min'),
                    ],
                  ),
          ),

        // Weekly chart: adjustment per day after the trip.
        WeeklyChartCard(
          title: 'Adjustment this week',
          subtitle: 'How close each night is to your usual sleep',
          icon: Icons.show_chart_rounded,
          days: ref.watch(weeklyAdjustmentProvider),
          color: accent,
          unit: '%',
          maxY: 100,
          isGood: (v) => v >= 70,
          badge: const EstimateBadge(),
          emptyText: trip == null
              ? 'Add a trip: after you come home, each night\'s progress back to normal shows here.'
              : 'Your daily progress shows here from the first night back home.',
          footnote: 'Compares bedtime and sleep length with your personal baseline. Amber: under 70%.',
        ),

        // MR18
        ProgramCard(
          icon: Icons.block_rounded,
          title: 'Baseline protection',
          color: AppColors.lavender,
          child: Text(
            excluded == 0
                ? 'Nights away are left out of your personal baseline, because the mattress cannot record them.'
                : '$excluded travel night${excluded == 1 ? ' is' : 's are'} left out of your personal baseline, '
                    'because the mattress cannot record them.',
            style: AppText.body(13, height: 1.4),
          ),
        ),
      ],
    );
  }

  static String _diffLabel(int min) {
    if (min == 0) return 'None';
    final h = min.abs() / 60;
    return '${min > 0 ? '+' : '−'}${h.toStringAsFixed(min.abs() % 60 == 0 ? 0 : 1)} h';
  }

  Future<void> _editTrip(BuildContext context, WidgetRef ref, TripPlan? current) async {
    final now = DateTime.now();
    final autoTz = ref.read(modePrefsProvider('travel')).isOn('Auto-detect time zone');
    final name = TextEditingController(text: current?.destination ?? '');
    var departure = current?.departure ?? now.add(const Duration(days: 5));
    var ret = current?.returnDate ?? now.add(const Duration(days: 12));
    final home = autoTz ? now.timeZoneOffset.inMinutes : (current?.homeOffsetMin ?? now.timeZoneOffset.inMinutes);
    var diffHalfHours = current == null ? 4 : (wrappedDifference(current.differenceMin) / 30).round();
    String? dateError;
    final accent = mode.colors.first;

    final saved = await showNuviaSheet<bool>(
      context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SheetHandle(),
              const SizedBox(height: 16),
              Text(current == null ? 'Plan a trip' : 'Edit trip', style: AppText.display(20)),
              const SizedBox(height: 14),
              NuviaTextField(
                  controller: name,
                  label: 'Destination',
                  icon: Icons.place_rounded,
                  textCapitalization: TextCapitalization.words),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlineButtonX(
                      label: 'Leave ${shortDate(departure)}',
                      icon: Icons.flight_takeoff_rounded,
                      color: accent,
                      onPressed: () async {
                        final d = await pickDate(ctx,
                            initial: departure,
                            first: now.subtract(const Duration(days: 60)),
                            last: now.add(const Duration(days: 365)),
                            accent: accent);
                        if (d != null) {
                          setState(() {
                            departure = d;
                            if (!ret.isAfter(departure)) ret = departure.add(const Duration(days: 1));
                            dateError = null;
                          });
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlineButtonX(
                      label: 'Back ${shortDate(ret)}',
                      icon: Icons.flight_land_rounded,
                      color: accent,
                      onPressed: () async {
                        // Any date may be picked first (a trip can already be over);
                        // the order of the two dates is checked on Save.
                        final d = await pickDate(ctx,
                            initial: ret,
                            first: now.subtract(const Duration(days: 60)),
                            last: now.add(const Duration(days: 400)),
                            accent: accent);
                        if (d != null) {
                          setState(() {
                            ret = d;
                            dateError = null;
                          });
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Destination time vs home: ${_diffLabel(diffHalfHours * 30)}',
                  style: AppText.body(13.5, color: AppColors.textHi, weight: FontWeight.w700)),
              Slider(
                value: diffHalfHours.toDouble(),
                min: -24,
                max: 24,
                divisions: 48,
                activeColor: accent,
                label: _diffLabel(diffHalfHours * 30),
                onChanged: (v) => setState(() => diffHalfHours = v.round()),
              ),
              Hint(autoTz
                  ? 'Home time zone detected from this phone (UTC${home >= 0 ? '+' : '−'}${(home.abs() / 60).toStringAsFixed(home.abs() % 60 == 0 ? 0 : 1)}).'
                  : 'Auto-detect is off in mode settings: the saved home time zone is used.'),
              if (dateError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(dateError!, style: AppText.body(12.5, color: AppColors.coral, weight: FontWeight.w700)),
                ),
              const SizedBox(height: 18),
              GradientButton(
                label: 'Save trip',
                icon: Icons.check_rounded,
                gradient: mode.gradient,
                onPressed: () {
                  if (!dayOnly(ret).isAfter(dayOnly(departure))) {
                    setState(() => dateError = 'The return date must be after the departure date.');
                    return;
                  }
                  Navigator.pop(ctx, true);
                },
              ),
            ],
          ),
        ),
      ),
    );
    if (saved == true) {
      final dest = name.text.trim().isEmpty ? 'my destination' : name.text.trim();
      ref.read(modeProgramsProvider.notifier).setTrip(TripPlan(
            destination: dest,
            departure: dayOnly(departure),
            returnDate: dayOnly(ret),
            destinationOffsetMin: home + diffHalfHours * 30,
            homeOffsetMin: home,
          ));
      if (context.mounted) showNuviaSnack(context, 'Trip saved — your plan is ready');
    }
    Future<void>.delayed(const Duration(milliseconds: 600), name.dispose); // after the sheet's close animation
  }
}
