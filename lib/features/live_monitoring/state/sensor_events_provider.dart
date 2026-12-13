import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/providers.dart';
import '../../../core/models/sensor_packet.dart';

enum SoundEventKind { snoring, cough }

class SoundEvent {
  const SoundEvent(this.kind, this.time);
  final SoundEventKind kind;
  final DateTime time;
}

/// Tonight's snoring spells and coughs with their times, newest first.
/// The packets only carry running counts, so this watches them change:
/// a cough is the cough count going up, a snoring spell is "snoring now"
/// switching on.
final soundEventsProvider = NotifierProvider<SoundEventsNotifier, List<SoundEvent>>(SoundEventsNotifier.new);

class SoundEventsNotifier extends Notifier<List<SoundEvent>> {
  SensorPacket? _prev;

  static const maxEvents = 30;

  @override
  List<SoundEvent> build() {
    ref.listen<AsyncValue<List<SensorPacket>>>(liveWindowProvider, (_, next) {
      final w = next.valueOrNull;
      if (w == null || w.isEmpty) return;
      final p = w.last;
      final prev = _prev;
      _prev = p;
      if (prev == null || !p.time.isAfter(prev.time)) return;
      final fresh = <SoundEvent>[
        if (p.snoringNow && !prev.snoringNow) SoundEvent(SoundEventKind.snoring, p.time),
        if (p.coughCount > prev.coughCount) SoundEvent(SoundEventKind.cough, p.time),
      ];
      if (fresh.isNotEmpty) state = [...fresh, ...state].take(maxEvents).toList();
    }, fireImmediately: true);
    return const [];
  }
}
