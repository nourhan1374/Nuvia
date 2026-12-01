import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/providers.dart';
import '../../../core/models/sleep_mode.dart';
import '../../../core/models/sleep_night.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/starfield_background.dart';
import '../../doctor/doctor_dashboard_screen.dart';
import '../../doctor/doctor_widgets.dart';
import 'mode_content.dart';
import 'mode_motif.dart';

/// The personal "space" of a mode: its own colours, motion, stats and content.
class ModeHubScreen extends ConsumerStatefulWidget {
  const ModeHubScreen({super.key, required this.modeId});
  final String modeId;

  @override
  ConsumerState<ModeHubScreen> createState() => _ModeHubScreenState();
}

class _ModeHubScreenState extends ConsumerState<ModeHubScreen> {
  int _age = 1; // Baby & Parent: 0 = 0–1, 1 = 2–4, 2 = 5–8
  String? _challenge; // Baby & Parent: null = everything

  void _back() => context.canPop() ? context.pop() : context.go('/home');

  bool _visible(HubItem i) =>
      (i.ages.isEmpty || i.ages.contains(_age)) &&
      (_challenge == null || i.challenges.isEmpty || i.challenges.contains(_challenge));

  List<(IconData, String, String, Color)> _stats(String id, SleepNight n) {
    final awakeCount = n.stages.where((s) => s.stage == SleepStage.awake).length;
    return switch (id) {
      'student' => [
          (Icons.insights_rounded, 'Score', '${n.score}', AppColors.sky),
          (Icons.bedtime_rounded, 'Slept', n.durationLabel, AppColors.lavender),
          (Icons.lightbulb_rounded, 'Focus tomorrow', n.score >= 75 ? 'High' : n.score >= 60 ? 'Medium' : 'Low', AppColors.amber),
        ],
      'athlete' => [
          (Icons.bolt_rounded, 'Recovery', '${n.score}%', AppColors.amber),
          (Icons.favorite_rounded, 'Resting HR', '${n.hrMin.round()} bpm', AppColors.coral),
          (Icons.nights_stay_rounded, 'Deep sleep', '${n.stageMinutes(SleepStage.deep).round()} min', AppColors.violet),
        ],
      'shift' => [
          (Icons.bedtime_rounded, 'Slept', n.durationLabel, AppColors.lavender),
          (Icons.speed_rounded, 'Efficiency', '${(n.efficiency * 100).round()}%', AppColors.mint),
          (Icons.visibility_rounded, 'Awake', '${n.awakeMin} min', AppColors.amber),
        ],
      'travel' => [
          (Icons.insights_rounded, 'Score', '${n.score}', AppColors.sky),
          (Icons.bedtime_rounded, 'Slept', n.durationLabel, AppColors.lavender),
          (Icons.thermostat_rounded, 'Room', '${n.tempAvg.toStringAsFixed(1)}°C', AppColors.teal),
        ],
      'couple' => [
          (Icons.insights_rounded, 'Your side', '${n.score}', AppColors.pink),
          (Icons.swap_vert_rounded, 'Restless', '${n.restlessMoments}', AppColors.amber),
          (Icons.graphic_eq_rounded, 'Snoring', '${n.snoreEvents}', AppColors.lilac),
        ],
      'elderly' => [
          (Icons.directions_walk_rounded, 'Bed exits', '${n.bedExits}', AppColors.amber),
          (Icons.bedtime_rounded, 'Slept', n.durationLabel, AppColors.mint),
          (Icons.favorite_rounded, 'Heart', '${n.hrAvg.round()} bpm', AppColors.coral),
        ],
      'baby' => [
          (Icons.bedtime_rounded, 'Your night', n.durationLabel, AppColors.lavender),
          (Icons.alarm_rounded, 'Wake-ups', '$awakeCount', AppColors.amber),
          (Icons.insights_rounded, 'Your score', '${n.score}', AppColors.pink),
        ],
      'caretaker' => [
          (Icons.groups_rounded, 'People', '2', AppColors.sky),
          (Icons.check_circle_rounded, 'Calm', '2/2', AppColors.mint),
          (Icons.directions_walk_rounded, 'Bed exits', '${n.bedExits}', AppColors.amber),
        ],
      _ => [
          (Icons.insights_rounded, 'Score', '${n.score}', AppColors.sky),
          (Icons.bedtime_rounded, 'Slept', n.durationLabel, AppColors.lavender),
          (Icons.speed_rounded, 'Efficiency', '${(n.efficiency * 100).round()}%', AppColors.mint),
        ],
    };
  }

  @override
  Widget build(BuildContext context) {
    if (widget.modeId == 'doctor') return const DoctorDashboardScreen();

    final modes = ref.watch(modesProvider);
    final mode = modes.firstWhere((m) => m.id == widget.modeId, orElse: () => modes.first);
    final content = ModeContent.of(mode.id);
    final night = ref.watch(historyProvider).first;
    final stats = _stats(mode.id, night);
    final isBaby = mode.id == 'baby';
    final bottom = MediaQuery.paddingOf(context).bottom;

    // "Tonight's pick" for Baby & Parent: first visible story.
    HubItem? pick;
    if (isBaby) {
      for (final s in content.sections.where((s) => s.kind == 'stories')) {
        for (final i in s.items) {
          if (_visible(i)) {
            pick = i;
            break;
          }
        }
      }
    }

    Widget body = StarfieldBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            _header(mode, content),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, bottom + 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FadeSlideIn(
                    delay: stagger(0),
                    child: Row(
                      children: [
                        for (var i = 0; i < stats.length; i++) ...[
                          if (i > 0) const SizedBox(width: 10),
                          Expanded(child: _StatTile(stats[i].$1, stats[i].$2, stats[i].$3, stats[i].$4)),
                        ],
                      ],
                    ),
                  ),
                  if (isBaby) ...[
                    const SectionHeader('Tell us about tonight'),
                    FadeSlideIn(delay: stagger(1), child: _parentControls(mode)),
                    if (pick != null) ...[
                      const SizedBox(height: 14),
                      FadeSlideIn(delay: stagger(2), child: _PickCard(item: pick, mode: mode)),
                    ],
                  ],
                  for (var s = 0; s < content.sections.length; s++)
                    ..._section(content.sections[s], mode, s),
                  const SizedBox(height: 24),
                  OutlineButtonX(
                    label: 'Mode settings',
                    icon: Icons.tune_rounded,
                    color: mode.colors.first,
                    onPressed: () => context.push('/modes/${mode.id}'),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: Text('General wellbeing guidance · Not medical advice',
                        textAlign: TextAlign.center, style: AppText.body(11.5, color: AppColors.textLow)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    // Elderly mode: larger text everywhere in its space.
    if (mode.id == 'elderly') {
      body = MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.15)),
        child: body,
      );
    }
    return body;
  }

  Widget _header(SleepMode mode, ModeContent content) {
    return AuroraBackdrop(
      colors: mode.colors,
      height: 360,
      child: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Positioned.fill(child: ModeMotif(style: content.motif, icons: content.icons)),
            Positioned(
              left: 16,
              top: 8,
              child: CircleIconButton(icon: Icons.arrow_back_rounded, onTap: _back),
            ),
            Positioned(
              right: 16,
              top: 14,
              child: Pressable(
                onTap: () => context.go('/modes'),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.swap_horiz_rounded, color: Colors.white, size: 16),
                      const SizedBox(width: 6),
                      Text('Change mode', style: AppText.body(12, color: Colors.white, weight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
            ),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 22),
                  Floating(
                    amplitude: 4,
                    period: const Duration(seconds: 6),
                    child: RippleRings(
                      size: 128,
                      count: 2,
                      color: Colors.white,
                      period: const Duration(seconds: 5),
                      child: Container(
                        width: 78,
                        height: 78,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: mode.gradient,
                          boxShadow: [BoxShadow(color: mode.colors.first.withValues(alpha: 0.45), blurRadius: 26, spreadRadius: -4)],
                        ),
                        child: Icon(mode.icon, color: Colors.white, size: 40),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(mode.name.toUpperCase(), style: AppText.label.copyWith(color: Colors.white70)),
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Text(content.greeting, textAlign: TextAlign.center, style: AppText.display(22)),
                  ),
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Text(content.headline,
                        textAlign: TextAlign.center, style: AppText.body(13, color: Colors.white70, height: 1.4)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _parentControls(SleepMode mode) {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Your child's age", style: AppText.body(12.5, color: AppColors.textHi, weight: FontWeight.w700)),
          const SizedBox(height: 10),
          SegmentedPill(
            options: ModeContent.ageBands,
            index: _age,
            onChanged: (i) => setState(() => _age = i),
          ),
          const SizedBox(height: 16),
          Text('What is hardest right now?', style: AppText.body(12.5, color: AppColors.textHi, weight: FontWeight.w700)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _chip('Everything', _challenge == null, mode, () => setState(() => _challenge = null)),
              for (final (key, label) in ModeContent.challengeOptions)
                _chip(label, _challenge == key, mode, () => setState(() => _challenge = key)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, bool on, SleepMode mode, VoidCallback onTap) {
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          gradient: on ? mode.gradient : null,
          color: on ? null : Colors.white.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: on ? 0.0 : 0.1)),
        ),
        child: Text(label, style: AppText.body(12.5, color: on ? Colors.white : AppColors.textMid, weight: FontWeight.w600)),
      ),
    );
  }

  List<Widget> _section(HubSection section, SleepMode mode, int index) {
    final items = section.items.where(_visible).toList();
    if (items.isEmpty) return const [];
    return [
      SectionHeader(section.title),
      Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 12, top: 0),
        child: Text(section.subtitle, style: AppText.body(12.5)),
      ),
      if (section.layout == HubLayout.carousel)
        FadeSlideIn(
          key: ValueKey('${section.title}_${_age}_$_challenge'),
          delay: stagger(2 + index),
          child: SizedBox(
            height: 204,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, i) => _CarouselCard(item: items[i], mode: mode),
            ),
          ),
        )
      else
        for (var i = 0; i < items.length; i++)
          FadeSlideIn(
            key: ValueKey('${section.title}_${items[i].title}_${_age}_$_challenge'),
            delay: stagger(i),
            offset: const Offset(0.06, 0),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ListTile(item: items[i], mode: mode),
            ),
          ),
    ];
  }
}

// ───────────────────────── Cards ─────────────────────────

class _StatTile extends StatelessWidget {
  const _StatTile(this.icon, this.label, this.value, this.color);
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

class _CarouselCard extends StatelessWidget {
  const _CarouselCard({required this.item, required this.mode});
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

class _ListTile extends StatelessWidget {
  const _ListTile({required this.item, required this.mode});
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

class _PickCard extends StatelessWidget {
  const _PickCard({required this.item, required this.mode});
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

// ───────────────────────── Detail sheet ─────────────────────────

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
