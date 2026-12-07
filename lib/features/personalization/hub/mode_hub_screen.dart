import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/providers.dart';
import '../../../core/models/sleep_mode.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/starfield_background.dart';
import '../../doctor/doctor_dashboard_screen.dart';
import '../../doctor/doctor_widgets.dart';
import '../state/mode_insight_providers.dart';
import '../state/personalization_providers.dart';
import '../widgets/event_suggestion_card.dart';
import '../widgets/programs/mode_program_panel.dart';
import 'mode_content.dart';
import 'mode_motif.dart';
import 'widgets/hub_cards.dart';

/// The personal "space" of a mode: its own colours, motion, stats and content.
class ModeHubScreen extends ConsumerStatefulWidget {
  const ModeHubScreen({super.key, required this.modeId});
  final String modeId;

  @override
  ConsumerState<ModeHubScreen> createState() => _ModeHubScreenState();
}

class _ModeHubScreenState extends ConsumerState<ModeHubScreen> {
  String? _challenge; // Baby & Parent: null = everything

  /// Baby & Parent: the child's age band, saved with the mode's program so the
  /// setup card and this filter always agree.
  int get _age => ref.watch(modeProgramsProvider).baby.ageBand;

  void _back() => context.canPop() ? context.pop() : context.go('/home');

  bool _visible(HubItem i) =>
      (i.ages.isEmpty || i.ages.contains(_age)) &&
      (_challenge == null || i.challenges.isEmpty || i.challenges.contains(_challenge));

  @override
  Widget build(BuildContext context) {
    if (widget.modeId == 'doctor') return const DoctorDashboardScreen();

    final modes = ref.watch(modesProvider);
    final mode = modes.firstWhere((m) => m.id == widget.modeId, orElse: () => modes.first);
    final content = ModeContent.of(mode.id);
    final stats = ref.watch(modeStatsProvider(mode.id)); // SR18: each mode shows its own metrics
    final isBaby = mode.id == 'baby';
    final bottom = MediaQuery.paddingOf(context).bottom;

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
                  if (stats.isNotEmpty)
                    FadeSlideIn(
                      delay: stagger(0),
                      child: Row(
                        children: [
                          for (var i = 0; i < stats.length; i++) ...[
                            if (i > 0) const SizedBox(width: 10),
                            Expanded(child: HubStatTile(stats[i].icon, stats[i].label, stats[i].value, stats[i].color)),
                          ],
                        ],
                      ),
                    ),
                  // Entered an exam, trip or rota here while another mode is active?
                  EventSuggestionCard(onlyFor: mode.id),
                  const SizedBox(height: 14),
                  FadeSlideIn(delay: stagger(1), child: ModeRecommendationsCard(mode: mode)),
                  SectionHeader(ModeIdentity.of(mode.id).toolsTitle),
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 12),
                    child: Text(ModeIdentity.of(mode.id).toolsSubtitle, style: AppText.body(12.5)),
                  ),
                  ModeProgramPanel(mode: mode),
                  AlertSensitivityNote(mode: mode),
                  if (isBaby) ...[
                    const SectionHeader('Stories & games for tonight'),
                    FadeSlideIn(delay: stagger(1), child: _parentControls(mode, content)),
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

    // Elderly mode: larger text everywhere in its space (its "Large text" setting).
    final prefs = ref.watch(modePrefsProvider(mode.id));
    if (mode.id == 'elderly' && (prefs.settings['Large text'] ?? true)) {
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
                onTap: () => context.push('/modes/change'),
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

  /// Baby & Parent: pick the child's age and tonight's difficulty. The stories,
  /// games and tips below are filtered by both. The age is the same setting as
  /// in the child-bed setup card.
  Widget _parentControls(SleepMode mode, ModeContent content) {
    final shown = [for (final sec in content.sections) ...sec.items.where(_visible)].length;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Your child's age", style: AppText.body(12.5, color: AppColors.textHi, weight: FontWeight.w700)),
          const SizedBox(height: 10),
          SegmentedPill(
            options: ModeContent.ageBands,
            index: _age,
            onChanged: (i) => ref.read(modeProgramsProvider.notifier).updateBaby((b) => b.copyWith(ageBand: i)),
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
          const SizedBox(height: 12),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: Text(
              '$shown ideas below for ${ModeContent.ageBands[_age]}',
              key: ValueKey('$shown-$_age-$_challenge'),
              style: AppText.body(12, color: mode.colors.first, weight: FontWeight.w700),
            ),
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
              itemBuilder: (context, i) => HubCarouselCard(item: items[i], mode: mode),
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
              child: HubListTile(item: items[i], mode: mode),
            ),
          ),
    ];
  }
}
