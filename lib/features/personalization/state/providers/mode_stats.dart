import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/api/providers.dart';
import '../../../../core/models/sleep_mode.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/common.dart';
import '../../logic/mode_insights.dart';
import '../personalization_models.dart';
import '../personalization_providers.dart';
import 'athlete_providers.dart';
import 'baby_providers.dart';
import 'care_providers.dart';
import 'couple_providers.dart';
import 'elderly_providers.dart';
import 'recommendations.dart';
import 'shared_providers.dart';
import 'shift_providers.dart';
import 'student_providers.dart';
import 'travel_providers.dart';

// The headline numbers of each mode space and the Home spotlight.

// ───────────────────────── Spotlight & headline stats ─────────────────────────

/// One headline number in a mode space or on the Home spotlight.
@immutable
class ModeStat {
  const ModeStat(this.icon, this.label, this.value, this.color);
  final IconData icon;
  final String label;
  final String value;
  final Color color;
}

/// Home spotlight text for [modeId], from real program data instead of
/// fixed demo strings.
@immutable
class ModeSpotlightData {
  const ModeSpotlightData(this.title, this.body, this.metricLabel, this.metricValue);
  final String title;
  final String body;
  final String metricLabel;
  final String metricValue;
}

final modeSpotlightProvider = Provider.family<ModeSpotlightData, String>((ref, modeId) {
  final SleepMode mode = modeById(ref.watch(modesProvider), modeId);
  final recs = ref.watch(modeRecommendationsProvider(mode.id));
  final stats = ref.watch(modeStatsProvider(mode.id));
  if (mode.id == 'doctor' || stats.isEmpty) {
    return ModeSpotlightData(mode.spotlightTitle, mode.spotlightBody, mode.metricLabel, mode.metricValue);
  }
  final first = stats.first;
  return ModeSpotlightData(
    recs.isEmpty ? '${mode.name} mode' : recs.first.title,
    recs.isEmpty ? mode.tagline : recs.first.why,
    first.label,
    first.value,
  );
});

/// The three numbers at the top of each mode space (SR18: modes change which
/// metrics are shown).
final modeStatsProvider = Provider.family<List<ModeStat>, String>((ref, modeId) {
  final history = ref.watch(historyProvider);
  if (history.isEmpty) return const [];
  final n = history.first;
  final programs = ref.watch(modeProgramsProvider);
  switch (modeId) {
    case 'student':
      {
        final s = ref.watch(studentInsightProvider);
        return [
          ModeStat(
              Icons.event_rounded,
              'Next exam',
              s.daysToExam == null
                  ? 'None'
                  : s.daysToExam == 0
                      ? 'Today'
                      : '${s.daysToExam}d',
              AppColors.pink),
          ModeStat(Icons.schedule_rounded, 'Regularity', s.irregular ? 'Irregular' : 'Steady',
              s.irregular ? AppColors.amber : AppColors.mint),
          ModeStat(Icons.bedtime_rounded, 'Slept', n.durationLabel, AppColors.lavender),
        ];
      }
    case 'athlete':
      {
        final r = ref.watch(recoveryProvider);
        final link = ref.watch(trainingLinkProvider);
        return [
          ModeStat(Icons.bolt_rounded, 'Recovery (est.)', r.available ? '${r.score}' : '—', AppColors.amber),
          ModeStat(Icons.favorite_rounded, 'Resting HR', '${n.hrMin.round()} bpm', AppColors.coral),
          ModeStat(Icons.fitness_center_rounded, 'Load · 7d', '${link.weekLoad.round()}', AppColors.violet),
        ];
      }
    case 'shift':
      {
        final s = ref.watch(shiftInsightProvider);
        final w = s.windows.isEmpty ? null : s.windows.first;
        return [
          ModeStat(Icons.calendar_month_rounded, 'Rota', s.pattern, AppColors.sky),
          ModeStat(Icons.bedtime_rounded, 'Next sleep', w == null ? '—' : tod(w.sleepStart), AppColors.lavender),
          ModeStat(Icons.speed_rounded, 'Efficiency', '${(n.efficiency * 100).round()}%', AppColors.mint),
        ];
      }
    case 'travel':
      {
        final trip = programs.trip;
        final p = ref.watch(returnProgressProvider);
        final diff = trip == null ? null : wrappedDifference(trip.differenceMin);
        return [
          ModeStat(
              Icons.public_rounded,
              'Time shift',
              diff == null
                  ? '—'
                  : '${diff >= 0 ? '+' : '−'}${(diff.abs() / 60).toStringAsFixed(diff.abs() % 60 == 0 ? 0 : 1)}h',
              AppColors.teal),
          ModeStat(Icons.home_rounded, 'Adjusted', p == null || !p.started ? '—' : '${p.percent}%', AppColors.mint),
          ModeStat(
              Icons.block_rounded, 'Left out', '${ref.watch(excludedTravelNightsProvider)} nights', AppColors.lavender),
        ];
      }
    case 'couple':
      {
        final c = programs.couple;
        final partner = ref.watch(partnerHistoryProvider);
        return [
          ModeStat(Icons.person_rounded, 'Your side', '${n.score}', AppColors.pink),
          ModeStat(
              Icons.person_outline_rounded,
              c.hasPartner ? c.partnerName : 'Partner',
              c.hasPartner && c.partnerShares && partner.isNotEmpty ? '${partner.first.score}' : 'Private',
              AppColors.lilac),
          ModeStat(
              Icons.swap_vert_rounded, 'Linked wake-ups', '${ref.watch(disturbanceProvider).linked}', AppColors.amber),
        ];
      }
    case 'elderly':
      {
        final i = ref.watch(elderlyInsightProvider);
        final longest = i.lastNight.isEmpty ? 0 : i.lastNight.map((e) => e.minutes).reduce((a, b) => a > b ? a : b);
        return [
          ModeStat(Icons.directions_walk_rounded, 'Bed exits', '${i.lastNight.length}', AppColors.amber),
          ModeStat(Icons.timer_rounded, 'Longest', i.lastNight.isEmpty ? '—' : '$longest min', AppColors.coral),
          ModeStat(Icons.bedtime_rounded, 'Slept', n.durationLabel, AppColors.mint),
        ];
      }
    case 'baby':
      {
        final child = ref.watch(childNightProvider);
        final p = ref.watch(parentDisruptionProvider);
        return [
          ModeStat(Icons.child_care_rounded, 'Child slept', child?.slept ?? 'Set up', AppColors.lavender),
          ModeStat(Icons.alarm_rounded, 'Wakings', child == null ? '—' : '${child.wakings}', AppColors.amber),
          ModeStat(Icons.person_rounded, 'Your wake-ups', p.avgWakeUps.toStringAsFixed(1), AppColors.pink),
        ];
      }
    case 'caretaker':
      {
        final contacts = ref.watch(careContactsProvider)['caretaker'] ?? const <CareContact>[];
        final people = ref.watch(caretakerOverviewProvider);
        return [
          ModeStat(Icons.groups_rounded, 'People', '${contacts.length}', AppColors.sky),
          ModeStat(Icons.verified_user_rounded, 'Sharing', '${people.length}/${contacts.length}', AppColors.mint),
          ModeStat(
              Icons.notifications_rounded,
              'To check',
              '${people.where((p) => p.shownAlerts(criticalOnly: modeSettingOn(ref, 'caretaker', 'Critical alerts only')) > 0).length}',
              AppColors.amber),
        ];
      }
    default:
      {
        final s = ref.watch(standardInsightProvider);
        return [
          ModeStat(Icons.insights_rounded, 'Score', '${n.score}', AppColors.sky),
          ModeStat(Icons.bedtime_rounded, 'Slept', n.durationLabel, AppColors.lavender),
          ModeStat(Icons.battery_charging_full_rounded, 'Sleep debt · 7d', '${s.debtMin ~/ 60}h ${s.debtMin % 60}m',
              AppColors.amber),
        ];
      }
  }
});
