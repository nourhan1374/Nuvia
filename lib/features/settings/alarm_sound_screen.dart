import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/motion.dart';
import 'audio/sound_player.dart';
import 'data/alarm_sounds.dart';
import 'state/app_settings.dart';
import 'widgets/settings_widgets.dart';

/// Picks the alarm sound: the general collection, or ([child] true) the
/// child-friendly collection used in Baby & Parent mode. Tapping a sound
/// selects it and plays a preview; the play button previews without choosing.
class AlarmSoundScreen extends ConsumerWidget {
  const AlarmSoundScreen({super.key, this.child = false});
  final bool child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appSettingsProvider);
    final playing = ref.watch(playbackProvider);
    final sounds = child ? kChildAlarmSounds : kAlarmSounds;
    final selectedId = child
        ? alarmSoundById(app.childAlarmSoundId, collection: kChildAlarmSounds).id
        : alarmSoundById(app.alarmSoundId).id;
    final player = ref.read(playbackProvider.notifier);

    Future<void> preview(AlarmSound s, {bool toggle = false}) async {
      try {
        if (toggle) {
          await player.togglePreview(s, volume: app.alarmVolume);
        } else {
          await player.preview(s, volume: app.alarmVolume);
        }
      } catch (_) {
        if (context.mounted) showNuviaSnack(context, 'Couldn\'t play the sound on this device', icon: Icons.error_rounded);
      }
    }

    void select(AlarmSound s) {
      ref.read(appSettingsProvider.notifier).update(
            (a) => child ? a.copyWith(childAlarmSoundId: s.id) : a.copyWith(alarmSoundId: s.id),
          );
      preview(s);
    }

    return SettingsPage(
      title: child ? 'Child-friendly sound' : 'Alarm sound',
      stopSoundsOnExit: true,
      children: [
        SettingsSectionLabel(child ? 'Baby & Parent collection' : 'Sounds'),
        FadeSlideIn(
          delay: stagger(1),
          child: SettingsGroup(children: [
            for (final s in sounds)
              _SoundRow(
                sound: s,
                selected: s.id == selectedId,
                playing: playing.soundId == s.id,
                onSelect: () => select(s),
                onPreview: () => preview(s, toggle: true),
              ),
          ]),
        ),
        SettingsNote(child
            ? 'Used instead of your usual alarm sound only while Baby & Parent mode is active. '
                'Your usual sound (${alarmSoundById(app.alarmSoundId).name}) stays as it is.'
            : 'Used in every mode. Previews play at the alarm volume '
                '(${(app.alarmVolume * 100).round()}%).'),
      ],
    );
  }
}

class _SoundRow extends StatelessWidget {
  const _SoundRow({
    required this.sound,
    required this.selected,
    required this.playing,
    required this.onSelect,
    required this.onPreview,
  });

  final AlarmSound sound;
  final bool selected, playing;
  final VoidCallback onSelect, onPreview;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Pressable(
        onTap: onSelect,
        scale: 0.98,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 14, 6),
          child: Row(
            children: [
              IconButton(
                tooltip: playing ? 'Stop preview' : 'Play preview',
                onPressed: onPreview,
                icon: Icon(
                  playing ? Icons.stop_circle_rounded : Icons.play_circle_fill_rounded,
                  size: 32,
                  color: playing ? AppColors.amber : AppColors.lavender,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(sound.name,
                        style: AppText.body(14.5,
                            color: AppColors.textHi, weight: selected ? FontWeight.w800 : FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(playing ? 'Playing…' : sound.description, style: AppText.body(12.5)),
                  ],
                ),
              ),
              AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                opacity: selected ? 1 : 0,
                child: const Icon(Icons.check_rounded, color: AppColors.mint),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
