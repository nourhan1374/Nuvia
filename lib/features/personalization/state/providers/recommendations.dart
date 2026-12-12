import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/api/providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/common.dart';
import '../../logic/schedule_math.dart';
import '../mode_programs.dart';
import '../personalization_providers.dart';
import 'athlete_providers.dart';
import 'baby_providers.dart';
import 'care_providers.dart';
import 'couple_providers.dart';
import 'elderly_providers.dart';
import 'shared_providers.dart';
import 'shift_providers.dart';
import 'student_providers.dart';
import 'travel_providers.dart';

// "For you tonight": each mode's recommendations from its own data.

// ───────────────────────── Recommendations (SR17, SR18) ─────────────────────────

@immutable
class ModeRecommendation {
  const ModeRecommendation(this.icon, this.title, this.why, {this.color = AppColors.lavender});
  final IconData icon;
  final String title;

  /// The evidence behind it, worded as a possible association.
  final String why;
  final Color color;
}

/// What the active mode suggests tonight. Each mode gives different advice
/// from its own data (SR18).
final modeRecommendationsProvider = Provider.family<List<ModeRecommendation>, String>((ref, modeId) {
  final goal = ref.watch(modePrefsProvider(modeId)).goalHours;
  final schedule = ref.watch(scheduleProvider);
  final recs = <ModeRecommendation>[];

  switch (modeId) {
    case 'student':
      {
        final s = ref.watch(studentInsightProvider);
        final boost = modeSettingOn(ref, 'student', 'Exam week boost') && (s.daysToExam ?? 99) <= 7;
        if (s.daysToExam != null && s.daysToExam! <= 3) {
          final target = suggestedBedtime(schedule.wake, boost ? goal + 0.5 : goal);
          recs.add(ModeRecommendation(Icons.school_rounded, 'Be in bed by ${tod(target)}',
              '${s.nextExam!.title} is ${s.daysToExam == 0 ? 'today' : 'in ${s.daysToExam} day${s.daysToExam == 1 ? '' : 's'}'}. Sleep after studying helps you keep what you learned.',
              color: AppColors.pink));
        }
        for (final f in s.flags.take(1)) {
          recs.add(ModeRecommendation(Icons.warning_amber_rounded, 'Protect the night before exams', '${f.reason}.',
              color: AppColors.amber));
        }
        if (s.irregular) {
          recs.add(ModeRecommendation(Icons.schedule_rounded, 'Keep the same wake time',
              'Your bedtime varied by about ${s.bedtimeSpreadMin} min this week. A fixed wake time steadies it.',
              color: AppColors.sky));
        }
        if (modeSettingOn(ref, 'student', 'Screen-time reminder')) {
          final screens = s.links.where((l) => l.habit.contains('screen'));
          recs.add(ModeRecommendation(
              Icons.phone_iphone_rounded,
              'Screens off 45 min before bed',
              screens.isEmpty
                  ? 'Log your screen time in the diary so NUVIA can check how it relates to your sleep.'
                  : screens.first.sentence));
        }
        if (modeSettingOn(ref, 'student', 'Nap suggestions') && s.inStudyPeriod) {
          recs.add(const ModeRecommendation(Icons.bolt_rounded, '20-minute nap before 15:00',
              'A short early nap can help in study weeks without delaying tonight\'s sleep.'));
        }
      }
    case 'athlete':
      {
        final r = ref.watch(recoveryProvider);
        final link = ref.watch(trainingLinkProvider);
        if (r.reduced) {
          recs.add(ModeRecommendation(Icons.battery_alert_rounded, 'Extra sleep or a lighter session',
              'Recovery estimate ${r.score} (reduced). Try 30–60 extra minutes of sleep tonight or an easier session tomorrow.',
              color: AppColors.coral));
        } else if (r.available) {
          recs.add(ModeRecommendation(Icons.bolt_rounded, 'Recovery looks ${r.label.toLowerCase()}',
              'Recovery estimate ${r.score}, compared with your own baseline.',
              color: AppColors.amber));
        } else {
          recs.add(ModeRecommendation(Icons.hourglass_bottom_rounded, 'Building your baseline',
              '${r.nightsToGo} more valid nights before a recovery estimate is shown.'));
        }
        if (link.loadSpike) {
          recs.add(ModeRecommendation(Icons.trending_up_rounded, 'Training load jumped this week',
              '${link.weekLoad.round()} load vs about ${link.usualWeekLoad.round()} in a usual week. Plan an easy day and protect sleep.',
              color: AppColors.amber));
        }
        if (modeSettingOn(ref, 'athlete', 'Post-workout wind down') &&
            ref
                .watch(modeProgramsProvider)
                .training
                .any((t) => dayOnly(t.date) == dayOnly(ref.watch(clockProvider)()))) {
          recs.add(const ModeRecommendation(Icons.self_improvement_rounded, 'Cool down before bed',
              'You trained today. A warm shower and 10 minutes of mobility help your heart rate settle.'));
        }
      }
    case 'shift':
      {
        final s = ref.watch(shiftInsightProvider);
        if (s.windows.isEmpty) {
          recs.add(const ModeRecommendation(Icons.calendar_month_rounded, 'Add your shifts',
              'Enter your rota so NUVIA can plan sleep windows around it.'));
        } else {
          final w = s.windows.first;
          recs.add(ModeRecommendation(Icons.bedtime_rounded, 'Sleep ${tod(w.sleepStart)}–${tod(w.sleepEnd)}',
              'Before your ${w.shift.label.toLowerCase()} shift on ${weekdayShort[w.date.weekday - 1]}. ${w.note}',
              color: AppColors.sky));
          if (w.napStart != null) {
            recs.add(ModeRecommendation(
                Icons.bolt_rounded, 'Optional nap at ${tod(w.napStart!)}', 'Up to 30 minutes before a night shift.'));
          }
        }
        if (modeSettingOn(ref, 'shift', 'Blackout reminder')) {
          recs.add(const ModeRecommendation(Icons.dark_mode_rounded, 'Make day sleep dark and quiet',
              'Blackout curtains or an eye mask, earplugs, phone on silent and a cool room.'));
        }
      }
    case 'travel':
      {
        final plan = ref.watch(jetLagPlanProvider);
        final today = dayOnly(ref.watch(clockProvider)());
        final step = plan.where((d) => d.date == today);
        if (ref.watch(modeProgramsProvider).trip == null) {
          recs.add(const ModeRecommendation(Icons.flight_rounded, 'Add your trip',
              'Enter dates and the destination time zone to get a gradual plan.'));
        } else if (step.isNotEmpty && modeSettingOn(ref, 'travel', 'Daily shift reminder')) {
          final d = step.first;
          recs.add(ModeRecommendation(
              Icons.schedule_rounded, 'Tonight: bed at ${tod(d.bedtime)}, up at ${tod(d.wake)}', d.tip,
              color: AppColors.teal));
        }
        final p = ref.watch(returnProgressProvider);
        if (p != null && p.started) {
          recs.add(ModeRecommendation(Icons.home_rounded, 'Back home: ${p.percent}% adjusted',
              'Keep morning light and your usual wake time until you are back to your baseline.'));
        }
      }
    case 'couple':
      {
        final c = ref.watch(modeProgramsProvider).couple;
        final d = ref.watch(disturbanceProvider);
        if (!c.hasPartner) {
          recs.add(const ModeRecommendation(
              Icons.person_add_rounded, 'Add your partner', 'Each of you gets your own side and your own report.'));
        } else if (modeSettingOn(ref, 'couple', 'Partner disturbance insights') &&
            d.wakeUps > 0 &&
            d.linked * 3 >= d.wakeUps) {
          recs.add(ModeRecommendation(Icons.swap_vert_rounded, 'Try separate blankets or side-sleeping',
              '${d.linked} of your ${d.wakeUps} wake-ups this week came right after movement or snoring on the other side. A possible link, not a cause.',
              color: AppColors.pink));
        }
      }
    case 'elderly':
      {
        final i = ref.watch(elderlyInsightProvider);
        for (final f in i.flags) {
          recs.add(ModeRecommendation(Icons.insights_rounded, f.title, f.evidence, color: AppColors.amber));
        }
        if (i.lastNight.isNotEmpty) {
          recs.add(const ModeRecommendation(Icons.light_rounded, 'Use a soft night light',
              'A dim path to the bathroom makes night-time exits safer.'));
        }
      }
    case 'baby':
      {
        final plan = ref.watch(modeProgramsProvider).baby;
        if (!plan.setupComplete) {
          recs.add(const ModeRecommendation(Icons.checklist_rounded, 'Finish the child bed setup',
              "Monitoring starts only on the child's own bed with a child-sized topper."));
        }
        final p = ref.watch(parentDisruptionProvider);
        if (plan.trackParentSleep && p.higherThanUsual) {
          recs.add(ModeRecommendation(Icons.bedtime_rounded, 'Share the night shifts',
              'You woke about ${p.avgWakeUps.toStringAsFixed(1)} times a night this week vs ${p.usualWakeUps.toStringAsFixed(1)} usually.',
              color: AppColors.pink));
        }
      }
    case 'caretaker':
      {
        final people = ref.watch(caretakerOverviewProvider);
        final criticalOnly = modeSettingOn(ref, 'caretaker', 'Critical alerts only');
        final busy = people.where((p) => p.shownAlerts(criticalOnly: criticalOnly) > 0);
        if (busy.isNotEmpty) {
          recs.add(ModeRecommendation(Icons.notifications_active_rounded, 'Check in with ${busy.first.contact.name}',
              '${busy.first.bedExits} bed exits last night, longest ${busy.first.longestExitMin} min.',
              color: AppColors.amber));
        }
      }
    default:
      break;
  }

  // From the former Standard mode: a clear sleep debt is worth one line in any
  // mode about the user's own sleep, when the mode has room for it. Baby &
  // Parent and Caretaker are about other people's nights, so they skip it.
  if (recs.length < 3 && modeId != 'baby' && modeId != 'caretaker' && modeId != 'doctor') {
    final b = sleepBalanceFor(ref, goal);
    if (b.debtMin >= 60) {
      recs.add(ModeRecommendation(Icons.battery_charging_full_rounded, 'Go to bed 20 minutes earlier',
          'You are about ${b.debtMin ~/ 60}h ${b.debtMin % 60}m short of your goal over the last ${b.nights} nights.',
          color: AppColors.amber));
    }
  }
  return recs;
});
