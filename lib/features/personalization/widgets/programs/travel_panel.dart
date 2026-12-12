import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/api/api_client.dart';
import '../../../../core/models/sleep_mode.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../logic/mode_insights.dart';
import '../../state/mode_insight_providers.dart';
import '../../state/mode_programs.dart';
import '../../state/personalization_providers.dart';
import 'program_common.dart';

/// Travel & Jet Lag mode (MR15–MR18), built around the trip like an
/// itinerary: a boarding-pass card for the trip, one small health tip, the
/// day-by-day clock plan, the way back to your usual sleep, and past trips
/// (whose nights stay out of the baseline).
class TravelPanel extends StatelessWidget {
  const TravelPanel({super.key, required this.mode});
  final SleepMode mode;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _TripPassCard(mode: mode), // MR15
        const _TipStrip(),
        _PlanCard(mode: mode), // MR16
        _ReturnCard(mode: mode), // MR17
        _TripsCard(mode: mode), // MR18 + past trips
      ],
    );
  }
}

String _diffLabel(int min) {
  if (min == 0) return '0 h';
  final h = min.abs() / 60;
  return '${min > 0 ? '+' : '−'}${h.toStringAsFixed(min.abs() % 60 == 0 ? 0 : 1)} h';
}

String _utc(int offsetMin) =>
    'UTC${offsetMin >= 0 ? '+' : '−'}${(offsetMin.abs() / 60).toStringAsFixed(offsetMin.abs() % 60 == 0 ? 0 : 1)}';

// ───────────────────────── Trip (MR15) ─────────────────────────

class _TripPassCard extends ConsumerWidget {
  const _TripPassCard({required this.mode});
  final SleepMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = ref.watch(modeProgramsProvider).trip;
    final now = ref.watch(clockProvider)();
    final accent = mode.colors.first;

    if (trip == null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: _PassFrame(
          colors: mode.colors,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('NO TRIP PLANNED', style: AppText.label),
              const SizedBox(height: 6),
              Text('Add your dates and the time difference to get a gradual bedtime plan.',
                  style: AppText.body(13, height: 1.4)),
              const SizedBox(height: 12),
              GradientButton(
                key: const ValueKey('trip-add'),
                label: 'Plan a trip',
                icon: Icons.flight_takeoff_rounded,
                gradient: mode.gradient,
                height: 46,
                onPressed: () => editTrip(context, ref, mode, null),
              ),
            ],
          ),
        ),
      );
    }

    final diff = wrappedDifference(trip.differenceMin);
    final phase = tripPhase(trip, now);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _PassFrame(
        colors: mode.colors,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _end('HOME', _utc(trip.homeOffsetMin), CrossAxisAlignment.start),
                Expanded(
                  child: Row(
                    children: [
                      Expanded(child: Container(height: 1, color: Colors.white24)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        // The plane points towards the destination.
                        child: RotatedBox(
                            quarterTurns: 1, child: Icon(Icons.flight_rounded, size: 18, color: accent)),
                      ),
                      Expanded(child: Container(height: 1, color: Colors.white24)),
                    ],
                  ),
                ),
                _end(trip.destination.toUpperCase(), _utc(trip.destinationOffsetMin), CrossAxisAlignment.end,
                    key: const ValueKey('trip-destination')),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: _field('DEPART', shortDate(trip.departure))),
                Expanded(child: _field('RETURN', shortDate(trip.returnDate))),
                Expanded(child: _field('NIGHTS', '${trip.nightsAway}')),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _Pill(
                    diff.abs() < 60
                        ? 'Same time zone'
                        : '${_diffLabel(diff)} · ${diff > 0 ? 'east, go earlier' : 'west, go later'}',
                    color: accent,
                    icon: Icons.public_rounded),
                _Pill(tripStatus(trip, now),
                    key: const ValueKey('trip-status'),
                    color: phase == TripPhase.away ? AppColors.amber : AppColors.mint,
                    icon: Icons.schedule_rounded),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (phase == TripPhase.readjusting || phase == TripPhase.done)
                  TextButton(
                    key: const ValueKey('trip-next'),
                    onPressed: () => editTrip(context, ref, mode, null, archiveCurrent: true),
                    child: Text('Next trip', style: AppText.body(12.5, color: accent, weight: FontWeight.w700)),
                  ),
                TextButton(
                  key: const ValueKey('trip-edit'),
                  onPressed: () => editTrip(context, ref, mode, trip),
                  child: Text('Edit', style: AppText.body(12.5, color: accent, weight: FontWeight.w700)),
                ),
                TextButton(
                  key: const ValueKey('trip-remove'),
                  onPressed: () {
                    final ctrl = ref.read(modeProgramsProvider.notifier);
                    ctrl.clearTrip();
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(SnackBar(
                        content: Text('Trip to ${trip.destination} removed'),
                        action: SnackBarAction(label: 'Undo', onPressed: () => ctrl.setTrip(trip)),
                      ));
                  },
                  child: Text('Remove', style: AppText.body(12.5, color: AppColors.textLow, weight: FontWeight.w700)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _end(String top, String bottom, CrossAxisAlignment align, {Key? key}) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 120),
        child: Column(
          crossAxisAlignment: align,
          children: [
            Text(top,
                key: key,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.display(17)),
            Text(bottom, style: AppText.body(11, color: AppColors.textLow)),
          ],
        ),
      );

  Widget _field(String label, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppText.label),
          const SizedBox(height: 2),
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.body(13, color: AppColors.textHi, weight: FontWeight.w700)),
        ],
      );
}

/// A small label like [ChipTag], but its text shortens with "…" when the
/// screen is narrow instead of overflowing.
class _Pill extends StatelessWidget {
  const _Pill(this.text, {super.key, required this.color, required this.icon});
  final String text;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 5),
            Flexible(
              child: Text(text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(11.5, color: color, weight: FontWeight.w700)),
            ),
          ],
        ),
      );
}

/// The trip card's look: a boarding pass with a coloured edge.
class _PassFrame extends StatelessWidget {
  const _PassFrame({required this.colors, required this.child});
  final List<Color> colors;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            colors: [colors.first.withValues(alpha: 0.28), colors.last.withValues(alpha: 0.12)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: colors.first.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Container(
              width: 6,
              margin: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: colors.first,
                borderRadius: const BorderRadius.horizontal(right: Radius.circular(4)),
              ),
            ),
            Expanded(child: Padding(padding: const EdgeInsets.fromLTRB(14, 16, 16, 10), child: child)),
          ],
        ),
      );
}

/// One short, phase-relevant health tip. Tap the arrow for the next one.
class _TipStrip extends ConsumerStatefulWidget {
  const _TipStrip();

  @override
  ConsumerState<_TipStrip> createState() => _TipStripState();
}

class _TipStripState extends ConsumerState<_TipStrip> {
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    final trip = ref.watch(modeProgramsProvider).trip;
    final phase = trip == null ? null : tripPhase(trip, ref.watch(clockProvider)());
    final tips = travelTips(phase);
    final tip = tips[_i % tips.length];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            const Icon(Icons.health_and_safety_rounded, size: 16, color: AppColors.teal),
            const SizedBox(width: 8),
            Expanded(
              child: Text(tip,
                  key: const ValueKey('travel-tip'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(12, color: AppColors.textMid, height: 1.35)),
            ),
            IconButton(
              key: const ValueKey('travel-tip-next'),
              tooltip: 'Next tip',
              visualDensity: VisualDensity.compact,
              onPressed: () => setState(() => _i++),
              icon: const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textLow),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── Clock plan (MR16) ─────────────────────────

class _PlanCard extends ConsumerWidget {
  const _PlanCard({required this.mode});
  final SleepMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = ref.watch(modeProgramsProvider).trip;
    if (trip == null) return const SizedBox.shrink();
    final plan = ref.watch(jetLagPlanProvider);
    final today = dayOnly(ref.watch(clockProvider)());
    final tonight = plan.where((d) => d.date == today);
    final accent = mode.colors.first;
    final maxShift = plan.fold<int>(60, (a, d) => d.shiftMin.abs() > a ? d.shiftMin.abs() : a);

    return ProgramCard(
      icon: Icons.route_rounded,
      title: 'Body-clock plan',
      subtitle: 'Bed and wake times, up to 1 hour a day',
      color: AppColors.teal,
      child: plan.isEmpty
          ? const EmptyLine('Less than an hour of difference: keep your usual schedule.',
              icon: Icons.check_circle_outline_rounded)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (tonight.isNotEmpty)
                  Container(
                    key: const ValueKey('plan-tonight'),
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.teal.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Tonight: bed ${tod(tonight.first.bedtime)}, up ${tod(tonight.first.wake)}. ${tonight.first.tip}',
                      style: AppText.body(12.5, color: AppColors.textHi, height: 1.4),
                    ),
                  ),
                Row(
                  children: [
                    Expanded(flex: 4, child: Text('DAY', style: AppText.label)),
                    Expanded(flex: 3, child: Text('BED', style: AppText.label)),
                    Expanded(flex: 3, child: Text('WAKE', style: AppText.label)),
                    Expanded(flex: 4, child: Text('SHIFT', textAlign: TextAlign.right, style: AppText.label)),
                  ],
                ),
                for (final (i, d) in plan.indexed) ...[
                  if (i == 0 || plan[i - 1].beforeTrip != d.beforeTrip)
                    Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 2),
                      child: Text(d.beforeTrip ? 'Before you leave' : 'After you return',
                          style: AppText.body(11.5, color: accent, weight: FontWeight.w700)),
                    ),
                  _planRow(d, today, maxShift),
                ],
                const Hint('Times come from your schedule in the Modes tab. Change it there and the plan follows.'),
              ],
            ),
    );
  }

  Widget _planRow(JetLagDay d, DateTime today, int maxShift) {
    final isToday = d.date == today;
    final past = d.date.isBefore(today);
    final color = past ? AppColors.textLow : AppColors.textHi;
    return Container(
      key: ValueKey('plan-row-${isoDay(d.date)}'),
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      decoration: BoxDecoration(
        color: isToday ? AppColors.teal.withValues(alpha: 0.12) : null,
        borderRadius: BorderRadius.circular(8),
        border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.05))),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(isToday ? 'Today' : shortDate(d.date),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.body(12, color: color, weight: isToday ? FontWeight.w800 : FontWeight.w500)),
          ),
          Expanded(flex: 3, child: Text(tod(d.bedtime), style: AppText.body(12.5, color: color, weight: FontWeight.w700))),
          Expanded(flex: 3, child: Text(tod(d.wake), style: AppText.body(12.5, color: color))),
          Expanded(
            flex: 4,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Flexible(
                  child: FractionallySizedBox(
                    widthFactor: d.shiftMin == 0 ? 0.04 : (d.shiftMin.abs() / maxShift).clamp(0.08, 1.0).toDouble(),
                    alignment: Alignment.centerRight,
                    child: Container(
                      height: 5,
                      margin: const EdgeInsets.only(right: 6),
                      decoration: BoxDecoration(
                          color: AppColors.teal.withValues(alpha: past ? 0.3 : 0.7),
                          borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
                ),
                Text(d.shiftMin == 0 ? 'usual' : _diffLabel(d.shiftMin),
                    style: AppText.body(11.5, color: color, weight: FontWeight.w700)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Back to your usual sleep (MR17) ─────────────────────────

class _ReturnCard extends ConsumerWidget {
  const _ReturnCard({required this.mode});
  final SleepMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = ref.watch(modeProgramsProvider).trip;
    if (trip == null) return const SizedBox.shrink();
    final p = ref.watch(returnProgressProvider);
    final days = ref.watch(weeklyAdjustmentProvider);
    final now = ref.watch(clockProvider)();
    final toReturn = dayOnly(trip.returnDate).difference(dayOnly(now)).inDays;

    return ProgramCard(
      icon: Icons.home_rounded,
      title: 'Back to your usual sleep',
      subtitle: 'Bedtime and sleep length vs your baseline',
      color: AppColors.mint,
      badge: p != null && p.started ? const EstimateBadge() : null,
      child: p == null || !p.started
          ? EmptyLine(
              toReturn <= 0
                  ? 'Progress starts with your first night back home.'
                  : 'Progress starts after you return, in $toReturn day${toReturn == 1 ? '' : 's'}.',
              icon: Icons.hourglass_empty_rounded)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (useMockData)
                  const Padding(padding: EdgeInsets.only(bottom: 8), child: DemoBadge(text: 'Demo nights')),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('${p.percent}%', key: const ValueKey('return-percent'), style: AppText.display(30)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          '${p.nightsBack} night${p.nightsBack == 1 ? '' : 's'} back'
                          '${p.bedtimeOffMin == null ? '' : ' · bedtime ${p.bedtimeOffMin! >= 0 ? '+' : '−'}${p.bedtimeOffMin!.abs()} min vs usual'}',
                          style: AppText.body(12),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: p.percent / 100,
                    minHeight: 6,
                    color: AppColors.mint,
                    backgroundColor: Colors.white12,
                  ),
                ),
                const SizedBox(height: 12),
                _MiniWeek(days: days),
                const Hint('Each bar compares that night with your usual bedtime and sleep length. Amber: under 70%.'),
              ],
            ),
    );
  }
}

/// Seven small bars, one per day; days without a value show their reason.
class _MiniWeek extends StatelessWidget {
  const _MiniWeek({required this.days});
  final List<DayValue> days;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Adjustment, last 7 days: ${[
        for (final d in days) '${weekdayShort[d.day.weekday - 1]} ${d.value == null ? (d.note ?? 'no value') : '${d.value!.round()}%'}'
      ].join(', ')}',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final d in days)
            Expanded(
              child: Column(
                children: [
                  Text(d.value == null ? (d.note == 'Away' ? '✈' : '—') : '${d.value!.round()}',
                      style: AppText.body(10.5, color: d.value == null ? AppColors.textLow : AppColors.textHi)),
                  const SizedBox(height: 3),
                  Container(
                    height: 44 * ((d.value ?? 6) / 100),
                    margin: const EdgeInsets.symmetric(horizontal: 5),
                    decoration: BoxDecoration(
                      color: d.value == null
                          ? Colors.white12
                          : d.value! >= 70
                              ? AppColors.mint
                              : AppColors.amber,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(weekdayShort[d.day.weekday - 1][0], style: AppText.body(10, color: AppColors.textLow)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ───────────────────────── Trips and the baseline (MR18) ─────────────────────────

class _TripsCard extends ConsumerWidget {
  const _TripsCard({required this.mode});
  final SleepMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final programs = ref.watch(modeProgramsProvider);
    final excluded = ref.watch(excludedTravelNightsProvider);
    final all = [if (programs.trip != null) programs.trip!, ...programs.pastTrips];
    final ctrl = ref.read(modeProgramsProvider.notifier);

    return ProgramCard(
      icon: Icons.luggage_rounded,
      title: 'Your trips',
      subtitle: 'Nights away stay out of your baseline',
      color: AppColors.lavender,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            excluded == 0
                ? 'No recorded nights are left out right now.'
                : '$excluded travel night${excluded == 1 ? ' is' : 's are'} left out of your baseline.',
            key: const ValueKey('trips-excluded'),
            style: AppText.body(12.5, color: AppColors.textHi),
          ),
          const SizedBox(height: 8),
          if (all.isEmpty)
            const EmptyLine('Trips you plan are listed here.', icon: Icons.luggage_rounded)
          else ...[
            Row(
              children: [
                Expanded(flex: 5, child: Text('TRIP', style: AppText.label)),
                Expanded(flex: 5, child: Text('DATES', style: AppText.label)),
                Expanded(flex: 3, child: Text('SHIFT', textAlign: TextAlign.right, style: AppText.label)),
                const SizedBox(width: 36),
              ],
            ),
            for (final t in all)
              Container(
                key: ValueKey('trip-row-${t.key}'),
                padding: const EdgeInsets.symmetric(vertical: 2),
                decoration: BoxDecoration(border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.06)))),
                child: Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: Text(identical(t, programs.trip) ? '${t.destination} (current)' : t.destination,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.body(12.5, color: AppColors.textHi, weight: FontWeight.w700)),
                    ),
                    Expanded(
                      flex: 5,
                      child: Text('${t.departure.day}/${t.departure.month}–${t.returnDate.day}/${t.returnDate.month}',
                          style: AppText.body(12, color: AppColors.textMid)),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text(_diffLabel(wrappedDifference(t.differenceMin)),
                          textAlign: TextAlign.right, style: AppText.body(12, color: AppColors.textMid)),
                    ),
                    SizedBox(
                      width: 36,
                      child: identical(t, programs.trip)
                          ? const SizedBox.shrink()
                          : IconButton(
                              key: ValueKey('trip-delete-${t.key}'),
                              tooltip: 'Remove',
                              visualDensity: VisualDensity.compact,
                              onPressed: () {
                                ctrl.removePastTrip(t.key);
                                ScaffoldMessenger.of(context)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(SnackBar(
                                    content: Text('${t.destination} removed from your trips'),
                                    action: SnackBarAction(label: 'Undo', onPressed: () => ctrl.restorePastTrip(t)),
                                  ));
                              },
                              icon: const Icon(Icons.close_rounded, size: 16, color: AppColors.textLow),
                            ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

// ───────────────────────── Trip editor ─────────────────────────

/// Adds a trip, or edits [current]. With [archiveCurrent], the current trip is
/// moved to past trips when the new one is saved.
Future<void> editTrip(BuildContext context, WidgetRef ref, SleepMode mode, TripPlan? current,
    {bool archiveCurrent = false}) async {
  final now = ref.read(clockProvider)();
  final today = dayOnly(now);
  final autoTz = ref.read(modePrefsProvider('travel')).isOn('Auto-detect time zone');
  final name = TextEditingController(text: current?.destination ?? '');
  var departure = current?.departure ?? today.add(const Duration(days: 5));
  var ret = current?.returnDate ?? today.add(const Duration(days: 12));
  final home = autoTz ? now.timeZoneOffset.inMinutes : (current?.homeOffsetMin ?? now.timeZoneOffset.inMinutes);
  var diffHalfHours = current == null ? 4 : (wrappedDifference(current.differenceMin) / 30).round();
  String? dateError;
  final accent = mode.colors.first;
  final first = today.subtract(const Duration(days: 60));

  final saved = await showNuviaSheet<bool>(
    context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => SingleChildScrollView(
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
                key: const ValueKey('trip-name'),
                controller: name,
                label: 'Destination',
                icon: Icons.place_rounded,
                textCapitalization: TextCapitalization.words),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlineButtonX(
                    key: const ValueKey('trip-departure'),
                    label: 'Leave ${shortDate(departure)}',
                    icon: Icons.flight_takeoff_rounded,
                    color: accent,
                    onPressed: () async {
                      final d = await pickDate(ctx,
                          initial: departure.isBefore(first) ? first : departure,
                          first: departure.isBefore(first) ? departure : first,
                          last: today.add(const Duration(days: 365)),
                          accent: accent);
                      if (d != null) {
                        setSheet(() {
                          departure = dayOnly(d);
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
                    key: const ValueKey('trip-return'),
                    label: 'Back ${shortDate(ret)}',
                    icon: Icons.flight_land_rounded,
                    color: accent,
                    onPressed: () async {
                      // Any date may be picked first (a trip can already be over);
                      // the order of the two dates is checked on Save.
                      final d = await pickDate(ctx,
                          initial: ret.isBefore(first) ? first : ret,
                          first: ret.isBefore(first) ? ret : first,
                          last: today.add(const Duration(days: 400)),
                          accent: accent);
                      if (d != null) {
                        setSheet(() {
                          ret = dayOnly(d);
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
                key: const ValueKey('trip-diff'),
                style: AppText.body(13.5, color: AppColors.textHi, weight: FontWeight.w700)),
            Slider(
              key: const ValueKey('trip-diff-slider'),
              value: diffHalfHours.toDouble(),
              min: -24,
              max: 24,
              divisions: 48,
              activeColor: accent,
              label: _diffLabel(diffHalfHours * 30),
              onChanged: (v) => setSheet(() => diffHalfHours = v.round()),
            ),
            Hint(autoTz
                ? 'Home time zone detected from this phone (${_utc(home)}).'
                : 'Auto-detect is off in mode settings: the saved home time zone is used.'),
            if (dateError != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(dateError!, style: AppText.body(12.5, color: AppColors.coral, weight: FontWeight.w700)),
              ),
            const SizedBox(height: 18),
            GradientButton(
              key: const ValueKey('trip-save'),
              label: 'Save trip',
              icon: Icons.check_rounded,
              gradient: mode.gradient,
              onPressed: () {
                if (!dayOnly(ret).isAfter(dayOnly(departure))) {
                  setSheet(() => dateError = 'The return date must be after the departure date.');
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
  final text = name.text.trim();
  Future<void>.delayed(const Duration(milliseconds: 600), name.dispose); // after the sheet's close animation
  if (saved != true) return;
  final ctrl = ref.read(modeProgramsProvider.notifier);
  if (archiveCurrent) ctrl.archiveTrip();
  ctrl.setTrip(TripPlan(
    destination: text.isEmpty ? 'My destination' : text,
    departure: dayOnly(departure),
    returnDate: dayOnly(ret),
    destinationOffsetMin: home + diffHalfHours * 30,
    homeOffsetMin: home,
  ));
  if (context.mounted) showNuviaSnack(context, 'Trip saved: your plan is ready');
}
