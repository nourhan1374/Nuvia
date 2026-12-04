import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/models/sleep_mode.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/glass_card.dart';
import '../mode_content.dart';
import '../story_voice.dart';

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
                        _StoryReader(paragraphs: item.paragraphs, mode: mode),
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

/// Reads a story aloud with the device's own text-to-speech, one paragraph at
/// a time, highlighting the paragraph being read. The parent picks a voice
/// style (Lullaby, Gentle, Playful, Calm & deep) and, if they like, one of the
/// voices installed on the device. Works offline; no backend. Stops by itself
/// when the sheet is closed.
class _StoryReader extends ConsumerStatefulWidget {
  const _StoryReader({required this.paragraphs, required this.mode});
  final List<String> paragraphs;
  final SleepMode mode;

  @override
  ConsumerState<_StoryReader> createState() => _StoryReaderState();
}

class _StoryReaderState extends ConsumerState<_StoryReader> {
  final FlutterTts _tts = FlutterTts();
  bool _playing = false;
  bool _showVoices = false;
  int _current = -1; // paragraph being read, -1 = none
  int _resumeFrom = 0; // paragraph to start from on the next Play
  int _run = 0; // bumps on every Play/Pause so an old read-through stops
  List<DeviceVoice> _voices = const [];
  DeviceVoice? _girlVoice; // automatic pick when the parent hasn't chosen a voice

  @override
  void initState() {
    super.initState();
    _setUp();
  }

  Future<void> _setUp() async {
    await _tts.awaitSpeakCompletion(true);
    final all = await englishVoices(_tts);
    // Girls' voices first, so they are the easiest to find in the list.
    final voices = [...all.where(isGirlVoice), ...all.where((v) => !isGirlVoice(v))];
    _girlVoice = pickGirlVoice(voices);
    await applyStoryVoice(_tts, ref.read(storyVoiceProvider), girlVoice: _girlVoice);
    if (mounted) setState(() => _voices = voices);
  }

  Future<void> _play() async {
    final run = ++_run;
    setState(() => _playing = true);
    for (var i = _resumeFrom; i < widget.paragraphs.length; i++) {
      if (!mounted || run != _run) return;
      setState(() => _current = i);
      await _tts.speak(widget.paragraphs[i]);
      if (!mounted || run != _run) return;
      _resumeFrom = i + 1;
    }
    if (!mounted || run != _run) return;
    setState(() {
      _playing = false;
      _current = -1;
      _resumeFrom = 0;
    });
  }

  /// Pausing stops the voice; Play picks up again at the start of the same paragraph.
  Future<void> _pause() async {
    _run++;
    setState(() {
      _playing = false;
      _resumeFrom = _current < 0 ? 0 : _current;
    });
    await _tts.stop();
  }

  Future<void> _restart() async {
    _run++;
    await _tts.stop();
    if (!mounted) return;
    setState(() {
      _current = -1;
      _resumeFrom = 0;
    });
    await _play();
  }

  /// Saves the choice, then either keeps reading in the new voice (re-reading
  /// the current paragraph) or plays a short sample so the parent can hear it.
  Future<void> _choose(StoryVoiceSettings next) async {
    ref.read(storyVoiceProvider.notifier).state = next;
    final wasPlaying = _playing;
    _run++;
    await _tts.stop();
    await applyStoryVoice(_tts, next, girlVoice: _girlVoice);
    if (!mounted) return;
    if (wasPlaying) {
      setState(() => _resumeFrom = _current < 0 ? 0 : _current);
      await _play();
    } else {
      await _tts.speak('Goodnight, little one. Time to close your eyes.'); // a short sample
    }
  }

  @override
  void dispose() {
    _run++;
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final voice = ref.watch(storyVoiceProvider);
    final accent = widget.mode.colors.first;
    final total = widget.paragraphs.length;
    final status = _playing
        ? 'Reading · part ${_current + 1} of $total'
        : (_resumeFrom > 0 ? 'Paused · part ${_resumeFrom + 1} of $total' : 'Listen to the story');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(10, 10, 6, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            color: Colors.white.withValues(alpha: 0.07),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Pressable(
                    onTap: _playing ? _pause : _play,
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(shape: BoxShape.circle, gradient: widget.mode.gradient),
                      child: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 28),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(status, style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w700)),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            for (var i = 0; i < total; i++)
                              Expanded(
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 300),
                                  height: 4,
                                  margin: const EdgeInsets.only(right: 4),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(4),
                                    color: i < _resumeFrom || i == _current ? accent : Colors.white.withValues(alpha: 0.15),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Start again',
                    onPressed: _restart,
                    icon: const Icon(Icons.replay_rounded, color: AppColors.textMid),
                  ),
                ],
              ),
              // Voice: current choice, tap to open the options
              Pressable(
                scale: 0.98,
                onTap: () => setState(() => _showVoices = !_showVoices),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 8, 2),
                  child: Row(
                    children: [
                      Icon(voice.style.icon, size: 16, color: accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Voice: ${voice.style.label} · ${voice.voiceName ?? (_girlVoice == null ? 'Default' : 'Girl')}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.body(12.5, color: AppColors.textMid, weight: FontWeight.w600),
                        ),
                      ),
                      Text(_showVoices ? 'Done' : 'Change',
                          style: AppText.body(12.5, color: AppColors.lavender, weight: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                child: _showVoices ? _voiceOptions(voice, accent) : const SizedBox(width: double.infinity),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (var i = 0; i < total; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 350),
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: i == _current ? accent.withValues(alpha: 0.16) : Colors.transparent,
            ),
            child: Text(
              widget.paragraphs[i],
              style: AppText.body(
                16,
                color: _current < 0 || i == _current ? AppColors.textHi : AppColors.textMid,
                height: 1.7,
              ),
            ),
          ),
      ],
    );
  }

  Widget _voiceOptions(StoryVoiceSettings voice, Color accent) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('STYLE', style: AppText.label),
          const SizedBox(height: 8),
          for (final style in VoiceStyle.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _OptionTile(
                icon: style.icon,
                title: style.label,
                subtitle: style.description,
                selected: voice.style == style,
                accent: accent,
                onTap: () => _choose(voice.copyWith(style: style)),
              ),
            ),
          if (_voices.length > 1) ...[
            const SizedBox(height: 6),
            Text('VOICE ON THIS DEVICE', style: AppText.label),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _VoiceChip(
                  label: _girlVoice == null ? 'Default' : 'Girl (auto)',
                  selected: voice.voiceName == null,
                  accent: accent,
                  onTap: () => _choose(voice.copyWith(defaultVoice: true)),
                ),
                for (final v in _voices.take(14))
                  _VoiceChip(
                    label: v.name,
                    selected: voice.voiceName == v.name,
                    accent: accent,
                    onTap: () => _choose(voice.copyWith(voiceName: v.name, voiceLocale: v.locale)),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 6),
          Text('Tap a style or voice to hear a short sample.', style: AppText.body(11.5, color: AppColors.textLow)),
        ],
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.accent,
    required this.onTap,
  });
  final IconData icon;
  final String title, subtitle;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      scale: 0.98,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: selected ? accent.withValues(alpha: 0.16) : Colors.white.withValues(alpha: 0.04),
          border: Border.all(color: selected ? accent.withValues(alpha: 0.7) : Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: selected ? accent : AppColors.textMid),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.body(14, color: AppColors.textHi, weight: FontWeight.w700)),
                  Text(subtitle, style: AppText.body(12)),
                ],
              ),
            ),
            if (selected) Icon(Icons.check_circle_rounded, size: 20, color: accent),
          ],
        ),
      ),
    );
  }
}

class _VoiceChip extends StatelessWidget {
  const _VoiceChip({required this.label, required this.selected, required this.accent, required this.onTap});
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: selected ? accent.withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.06),
          border: Border.all(color: selected ? accent.withValues(alpha: 0.7) : Colors.white.withValues(alpha: 0.1)),
        ),
        child: Text(label, style: AppText.body(12.5, color: selected ? AppColors.textHi : AppColors.textMid, weight: FontWeight.w600)),
      ),
    );
  }
}
