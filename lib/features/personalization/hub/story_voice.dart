import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:material_ui/material_ui.dart';

/// How a bedtime story is read aloud. Each style sets the speed and pitch of
/// the device's own text-to-speech voice, picked so it suits a baby or a child.
enum VoiceStyle {
  lullaby('Lullaby', 'Very slow and soft, for babies', Icons.bedtime_rounded, rate: 0.36, pitch: 1.25),
  gentle('Gentle', 'Slow and warm, for bedtime', Icons.favorite_rounded, rate: 0.42, pitch: 1.15),
  playful('Playful', 'Bright and cheerful, for toddlers and kids', Icons.auto_awesome_rounded, rate: 0.48, pitch: 1.4),
  calm('Calm', 'Slow and low, very soothing', Icons.nights_stay_rounded, rate: 0.4, pitch: 0.95);

  const VoiceStyle(this.label, this.description, this.icon, {required this.rate, required this.pitch});
  final String label;
  final String description;
  final IconData icon;

  /// Speech rate on phones (0.5 is normal speed there).
  final double rate;
  final double pitch;

  /// Browsers count 1.0 as normal speed, phones 0.5, so web doubles the rate.
  double get platformRate => kIsWeb ? rate * 2 : rate;
}

/// The parent's choice: a [style] and optionally one of the device's voices.
/// With no voice chosen, a girl's voice is picked automatically (see
/// [pickGirlVoice]).
@immutable
class StoryVoiceSettings {
  const StoryVoiceSettings({this.style = VoiceStyle.gentle, this.voiceName, this.voiceLocale});

  final VoiceStyle style;

  /// A specific installed voice, or null for the automatic girl's voice.
  final String? voiceName;
  final String? voiceLocale;

  StoryVoiceSettings copyWith({VoiceStyle? style, String? voiceName, String? voiceLocale, bool defaultVoice = false}) =>
      StoryVoiceSettings(
        style: style ?? this.style,
        voiceName: defaultVoice ? null : (voiceName ?? this.voiceName),
        voiceLocale: defaultVoice ? null : (voiceLocale ?? this.voiceLocale),
      );
}

/// Shared by every story, so the parent only picks once per app session.
final storyVoiceProvider = StateProvider<StoryVoiceSettings>((ref) => const StoryVoiceSettings());

/// One installed voice the parent can choose from.
@immutable
class DeviceVoice {
  const DeviceVoice(this.name, this.locale);
  final String name;
  final String locale;
}

/// Applies [settings] to [tts] (speed, pitch and voice). With no voice chosen
/// it uses [girlVoice], the automatic pick from [pickGirlVoice].
Future<void> applyStoryVoice(FlutterTts tts, StoryVoiceSettings settings, {DeviceVoice? girlVoice}) async {
  await tts.setSpeechRate(settings.style.platformRate);
  await tts.setPitch(settings.style.pitch);
  final name = settings.voiceName ?? girlVoice?.name;
  final locale = settings.voiceLocale ?? girlVoice?.locale;
  if (name != null && locale != null) {
    await tts.setVoice({'name': name, 'locale': locale});
  } else {
    await tts.setLanguage('en-US');
  }
}

/// Parts of voice names that mean a girl's or woman's voice, best first.
/// "Ana" is Microsoft's child girl voice (Edge / Windows); the rest are common
/// female voices on Windows, macOS / iOS, Chrome and Android.
const List<String> _girlVoiceHints = [
  'ana', 'jenny', 'aria', 'michelle', 'emma', 'sonia', 'libby', 'natasha', 'clara', 'zira',
  'samantha', 'karen', 'moira', 'tessa', 'serena', 'victoria', 'fiona',
  'google us english', 'female', 'x-sfg', 'x-tpf', 'x-iob',
];

/// Whether [hint] appears in [name] as a whole word ("ana" matches
/// "Microsoft Ana Online", not "Daniel").
bool _hasHint(String name, String hint) =>
    RegExp('(^|[^a-z])${RegExp.escape(hint)}([^a-z]|\$)').hasMatch(name.toLowerCase());

/// True when [voice]'s name looks like a girl's or woman's voice.
bool isGirlVoice(DeviceVoice voice) => _girlVoiceHints.any((h) => _hasHint(voice.name, h));

/// The best girl's voice among [voices] (in [_girlVoiceHints] order), or null.
DeviceVoice? pickGirlVoice(List<DeviceVoice> voices) {
  for (final hint in _girlVoiceHints) {
    for (final v in voices) {
      if (_hasHint(v.name, hint)) return v;
    }
  }
  return null;
}

/// English voices installed on this device, sorted by name.
Future<List<DeviceVoice>> englishVoices(FlutterTts tts) async {
  final raw = await tts.getVoices;
  final voices = <DeviceVoice>[];
  if (raw is List) {
    for (final v in raw) {
      if (v is Map) {
        final name = v['name']?.toString();
        final locale = v['locale']?.toString();
        if (name != null && locale != null && locale.toLowerCase().startsWith('en')) {
          voices.add(DeviceVoice(name, locale));
        }
      }
    }
  }
  voices.sort((a, b) => a.name.compareTo(b.name));
  return voices;
}
