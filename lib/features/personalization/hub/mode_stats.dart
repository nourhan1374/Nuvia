import 'package:material_ui/material_ui.dart';

import '../../../core/models/sleep_night.dart';
import '../../../core/theme/app_colors.dart';

/// One number at the top of a mode space.
class HubStat {
  const HubStat(this.icon, this.label, this.value, this.color);
  final IconData icon;
  final String label;
  final String value;
  final Color color;
}

/// The three headline numbers each mode cares about, from last night's data.
///
/// [linkedPeople] / [consentedPeople] are only used by the Caretaker mode.
List<HubStat> hubStatsFor(String modeId, SleepNight n, {int linkedPeople = 0, int consentedPeople = 0}) {
  final wakeUps = n.stages.where((s) => s.stage == SleepStage.awake).length;
  return switch (modeId) {
    'student' => [
        HubStat(Icons.insights_rounded, 'Score', '${n.score}', AppColors.sky),
        HubStat(Icons.bedtime_rounded, 'Slept', n.durationLabel, AppColors.lavender),
        HubStat(Icons.lightbulb_rounded, 'Focus tomorrow', n.score >= 75 ? 'High' : n.score >= 60 ? 'Medium' : 'Low',
            AppColors.amber),
      ],
    'athlete' => [
        HubStat(Icons.bolt_rounded, 'Recovery', '${n.score}%', AppColors.amber),
        HubStat(Icons.favorite_rounded, 'Resting HR', '${n.hrMin.round()} bpm', AppColors.coral),
        HubStat(Icons.nights_stay_rounded, 'Deep sleep', '${n.stageMinutes(SleepStage.deep).round()} min', AppColors.violet),
      ],
    'shift' => [
        HubStat(Icons.bedtime_rounded, 'Slept', n.durationLabel, AppColors.lavender),
        HubStat(Icons.speed_rounded, 'Efficiency', '${(n.efficiency * 100).round()}%', AppColors.mint),
        HubStat(Icons.visibility_rounded, 'Awake', '${n.awakeMin} min', AppColors.amber),
      ],
    'travel' => [
        HubStat(Icons.insights_rounded, 'Score', '${n.score}', AppColors.sky),
        HubStat(Icons.bedtime_rounded, 'Slept', n.durationLabel, AppColors.lavender),
        HubStat(Icons.thermostat_rounded, 'Room', '${n.tempAvg.toStringAsFixed(1)}°C', AppColors.teal),
      ],
    'couple' => [
        HubStat(Icons.insights_rounded, 'Your side', '${n.score}', AppColors.pink),
        HubStat(Icons.swap_vert_rounded, 'Restless', '${n.restlessMoments}', AppColors.amber),
        HubStat(Icons.graphic_eq_rounded, 'Snoring', '${n.snoreEvents}', AppColors.lilac),
      ],
    'elderly' => [
        HubStat(Icons.directions_walk_rounded, 'Bed exits', '${n.bedExits}', AppColors.amber),
        HubStat(Icons.bedtime_rounded, 'Slept', n.durationLabel, AppColors.mint),
        HubStat(Icons.favorite_rounded, 'Heart', '${n.hrAvg.round()} bpm', AppColors.coral),
      ],
    'baby' => [
        HubStat(Icons.bedtime_rounded, 'Your night', n.durationLabel, AppColors.lavender),
        HubStat(Icons.alarm_rounded, 'Wake-ups', '$wakeUps', AppColors.amber),
        HubStat(Icons.insights_rounded, 'Your score', '${n.score}', AppColors.pink),
      ],
    'caretaker' => [
        HubStat(Icons.groups_rounded, 'People', '$linkedPeople', AppColors.sky),
        HubStat(Icons.verified_user_rounded, 'Sharing', '$consentedPeople/$linkedPeople', AppColors.mint),
        HubStat(Icons.directions_walk_rounded, 'Bed exits', '${n.bedExits}', AppColors.amber),
      ],
    _ => [
        HubStat(Icons.insights_rounded, 'Score', '${n.score}', AppColors.sky),
        HubStat(Icons.bedtime_rounded, 'Slept', n.durationLabel, AppColors.lavender),
        HubStat(Icons.speed_rounded, 'Efficiency', '${(n.efficiency * 100).round()}%', AppColors.mint),
      ],
  };
}
