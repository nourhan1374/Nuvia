import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/models/sleep_mode.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/glass_card.dart';
import '../../logic/mode_insights.dart';
import '../../state/mode_insight_providers.dart';
import 'athlete_panel.dart';
import 'baby_panel.dart';
import 'couple_panel.dart';
import 'elderly_panel.dart';
import 'shift_panel.dart';
import 'standard_caretaker_panels.dart';
import 'student_panel.dart';
import 'travel_panel.dart';

/// Each mode's own words for its tools and its advice, so a mode space reads
/// like it was made for that person (a student's study desk, an athlete's
/// training room, a caregiver's night watch…).
class ModeIdentity {
  const ModeIdentity(this.toolsTitle, this.toolsSubtitle, this.adviceTitle);
  final String toolsTitle;
  final String toolsSubtitle;
  final String adviceTitle;

  static ModeIdentity of(String modeId) => switch (modeId) {
        'student' => const ModeIdentity(
            'Study desk', 'Exams, regularity and habits that affect your focus', "TONIGHT'S STUDY-SLEEP PLAN"),
        'athlete' => const ModeIdentity(
            'Training room', 'Recovery, load and your plan for the next days', "COACH'S NOTE FOR TONIGHT"),
        'shift' => const ModeIdentity(
            'Shift board', 'Your rota, sleep windows and what counts as which sleep', 'BEFORE YOUR NEXT SHIFT'),
        'travel' => const ModeIdentity(
            'Trip planner', 'Shift your clock before you go and track the way back', 'YOUR BODY-CLOCK STEP'),
        'couple' => const ModeIdentity(
            'Your side of the bed', 'Two sleepers, two reports, your choice what to share', 'FOR THE TWO OF YOU'),
        'elderly' => const ModeIdentity(
            'Night watch', 'Bed exits, caregivers and what is usual for you', 'FOR A SAFE, CALM NIGHT'),
        'baby' =>
          const ModeIdentity('Nursery', "Your child's bed, wakings and your own rest", 'FOR YOUR FAMILY TONIGHT'),
        'caretaker' =>
          const ModeIdentity('Care circle', 'The people you look after, with their consent', 'WORTH A CHECK-IN'),
        _ => const ModeIdentity('Sleep balance', 'Your week against your goal', 'FOR YOU TONIGHT'),
      };
}

/// The interactive part of a mode's space: what this mode adds on top of the
/// shared app (exam dates, training log, rota, trip, partner, bed exits…).
class ModeProgramPanel extends StatelessWidget {
  const ModeProgramPanel({super.key, required this.mode});
  final SleepMode mode;

  @override
  Widget build(BuildContext context) => switch (mode.id) {
        'student' => StudentPanel(mode: mode),
        'athlete' => AthletePanel(mode: mode),
        'shift' => ShiftPanel(mode: mode),
        'travel' => TravelPanel(mode: mode),
        'couple' => CouplePanel(mode: mode),
        'elderly' => ElderlyPanel(mode: mode),
        'baby' => BabyPanel(mode: mode),
        'caretaker' => CaretakerPanel(mode: mode),
        _ => StandardPanel(mode: mode),
      };
}

/// "For you tonight": recommendations that change with the mode (SR17, SR18).
class ModeRecommendationsCard extends ConsumerWidget {
  const ModeRecommendationsCard({super.key, required this.mode, this.max = 3});
  final SleepMode mode;
  final int max;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recs = ref.watch(modeRecommendationsProvider(mode.id)).take(max).toList();
    if (recs.isEmpty) return const SizedBox.shrink();
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(mode.icon, size: 16, color: mode.colors.first),
              const SizedBox(width: 6),
              Expanded(child: Text(ModeIdentity.of(mode.id).adviceTitle, style: AppText.label)),
            ],
          ),
          const SizedBox(height: 10),
          for (final r in recs)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(r.icon, size: 20, color: r.color),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r.title, style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w700)),
                        Text(r.why, style: AppText.body(12.5, height: 1.4)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          Text('Suggestions from your own data · not medical advice',
              style: AppText.body(11, color: AppColors.textLow)),
        ],
      ),
    );
  }
}

/// SR18: how sensitive alerts are in this mode, and why.
class AlertSensitivityNote extends StatelessWidget {
  const AlertSensitivityNote({super.key, required this.mode});
  final SleepMode mode;

  @override
  Widget build(BuildContext context) {
    final s = AlertSensitivity.forMode(mode.id);
    return GlassCard(
      padding: const EdgeInsets.all(14),
      radius: 18,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.tune_rounded, size: 18, color: mode.colors.first),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Alert sensitivity: ${s.label}',
                    style: AppText.body(13.5, color: AppColors.textHi, weight: FontWeight.w700)),
                Text(AlertSensitivity.reasonFor(mode.id), style: AppText.body(12, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
