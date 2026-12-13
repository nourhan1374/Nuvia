import 'package:flutter/foundation.dart';

/// One alarm sound bundled with the app (generated for NUVIA, no third-party
/// audio). Only sounds whose file ships in `assets/sounds/` are listed, so
/// every option shown can actually be played.
@immutable
class AlarmSound {
  const AlarmSound({required this.id, required this.name, required this.description, required this.asset});

  final String id;
  final String name;
  final String description;

  /// Path relative to `assets/` (the form audio players expect).
  final String asset;
}

/// The general collection, offered in every mode.
const kAlarmSounds = <AlarmSound>[
  AlarmSound(id: 'soft_chime', name: 'Soft chime', description: 'Calm bell chord', asset: 'sounds/alarms/soft_chime.mp3'),
  AlarmSound(id: 'morning_bells', name: 'Morning bells', description: 'Clear bell sequence', asset: 'sounds/alarms/morning_bells.mp3'),
  AlarmSound(id: 'gentle_rise', name: 'Gentle rise', description: 'Tones that grow louder', asset: 'sounds/alarms/gentle_rise.mp3'),
  AlarmSound(id: 'warm_pulse', name: 'Warm pulse', description: 'Low, soft pulses', asset: 'sounds/alarms/warm_pulse.mp3'),
  AlarmSound(id: 'classic_beep', name: 'Classic beep', description: 'Short digital beeps', asset: 'sounds/alarms/classic_beep.mp3'),
];

/// The child-friendly collection, offered only while Baby & Parent mode is on.
const kChildAlarmSounds = <AlarmSound>[
  AlarmSound(id: 'music_box', name: 'Music box', description: 'Lullaby melody', asset: 'sounds/child/music_box.mp3'),
  AlarmSound(id: 'twinkle', name: 'Little star', description: 'Soft nursery tune', asset: 'sounds/child/twinkle.mp3'),
  AlarmSound(id: 'soft_xylophone', name: 'Soft xylophone', description: 'Light wooden notes', asset: 'sounds/child/soft_xylophone.mp3'),
  AlarmSound(id: 'little_birds', name: 'Little birds', description: 'Gentle chirps', asset: 'sounds/child/little_birds.mp3'),
];

const kDefaultAlarmSoundId = 'soft_chime';
const kDefaultChildAlarmSoundId = 'music_box';

/// The Baby & Parent mode id (see MockRepository.modes).
const kBabyModeId = 'baby';

/// Looks a sound up in [collection]; unknown ids fall back to its first sound.
AlarmSound alarmSoundById(String id, {List<AlarmSound> collection = kAlarmSounds}) =>
    collection.firstWhere((s) => s.id == id, orElse: () => collection.first);
