import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/alarm_sounds.dart';

/// Plays alarm sounds inside the app: previews in the sound pickers and the
/// "Test alarm" button. It does not schedule anything with the phone's alarm
/// clock (see Settings → Notifications & alarms for that limitation).
abstract class SoundPlayer {
  /// Plays [sound] once (or looping) at [volume] 0–1, stopping anything else.
  Future<void> play(AlarmSound sound, {required double volume, bool loop = false});
  Future<void> setVolume(double volume);
  Future<void> stop();

  /// Called when a sound ends by itself (not after [stop]).
  set onComplete(void Function()? callback);
  void dispose();
}

/// The real player (Android, iOS, web), backed by the audioplayers package.
class AudioSoundPlayer implements SoundPlayer {
  AudioPlayer? _player;
  StreamSubscription<void>? _done;
  void Function()? _onComplete;

  AudioPlayer get _p {
    final p = _player ??= AudioPlayer(playerId: 'nuvia_alarm_preview');
    _done ??= p.onPlayerComplete.listen((_) => _onComplete?.call());
    return p;
  }

  @override
  set onComplete(void Function()? callback) => _onComplete = callback;

  @override
  Future<void> play(AlarmSound sound, {required double volume, bool loop = false}) async {
    final p = _p;
    await p.stop();
    await p.setReleaseMode(loop ? ReleaseMode.loop : ReleaseMode.stop);
    await p.setVolume(volume.clamp(0.0, 1.0));
    await p.play(AssetSource(sound.asset));
  }

  @override
  Future<void> setVolume(double volume) async {
    await _player?.setVolume(volume.clamp(0.0, 1.0));
  }

  @override
  Future<void> stop() async {
    await _player?.stop();
  }

  @override
  void dispose() {
    _done?.cancel();
    _player?.dispose();
    _player = null;
    _done = null;
  }
}

final soundPlayerProvider = Provider<SoundPlayer>((ref) {
  final player = AudioSoundPlayer();
  ref.onDispose(player.dispose);
  return player;
});

/// What is playing now, so every row shows the right play/stop icon.
class PlaybackState {
  const PlaybackState({this.soundId, this.isTest = false});
  final String? soundId;

  /// True while the "Test alarm" is ringing (looping until stopped).
  final bool isTest;
  bool get isPlaying => soundId != null;
}

final playbackProvider = NotifierProvider<PlaybackController, PlaybackState>(PlaybackController.new);

/// The one place that starts and stops sounds, so only one plays at a time.
class PlaybackController extends Notifier<PlaybackState> {
  Timer? _testTimer;
  Timer? _buzz;

  SoundPlayer get _player => ref.read(soundPlayerProvider);

  @override
  PlaybackState build() {
    ref.onDispose(_cancelTimers);
    return const PlaybackState();
  }

  /// Starts a preview of [sound], or stops it when it is already playing.
  Future<void> togglePreview(AlarmSound sound, {required double volume}) async {
    if (state.soundId == sound.id && !state.isTest) return stop();
    await preview(sound, volume: volume);
  }

  Future<void> preview(AlarmSound sound, {required double volume}) async {
    _cancelTimers();
    state = PlaybackState(soundId: sound.id);
    _player.onComplete = () => state = const PlaybackState();
    try {
      await _player.play(sound, volume: volume);
    } catch (_) {
      state = const PlaybackState();
      rethrow;
    }
  }

  /// Rings like the alarm would (looping, with vibration if on) for up to
  /// [duration], until [stop] is called.
  Future<void> testAlarm(AlarmSound sound,
      {required double volume, required bool vibrate, Duration duration = const Duration(seconds: 10)}) async {
    _cancelTimers();
    state = PlaybackState(soundId: sound.id, isTest: true);
    _player.onComplete = null;
    if (vibrate) {
      unawaited(HapticFeedback.vibrate());
      _buzz = Timer.periodic(const Duration(milliseconds: 1200), (_) => HapticFeedback.vibrate());
    }
    _testTimer = Timer(duration, stop);
    try {
      await _player.play(sound, volume: volume, loop: true);
    } catch (_) {
      await stop();
      rethrow;
    }
  }

  Future<void> setVolume(double volume) => _player.setVolume(volume);

  Future<void> stop() async {
    _cancelTimers();
    state = const PlaybackState();
    await _player.stop();
  }

  void _cancelTimers() {
    _testTimer?.cancel();
    _buzz?.cancel();
    _testTimer = null;
    _buzz = null;
  }
}
