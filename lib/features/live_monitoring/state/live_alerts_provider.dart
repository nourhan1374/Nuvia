import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/providers.dart';
import '../../../core/models/sensor_packet.dart';
import '../logic/live_alerts.dart';

/// The person's normal ranges, learned from their recorded nights (dataset
/// averages until there are enough). Alerts use these; nobody edits them.
final normalRangesProvider = Provider<NormalRanges>(
  (ref) => NormalRanges.fromNights(ref.watch(historyProvider)),
);

/// Tonight's live alerts, newest first. Fed by the 1 Hz packets while a sleep
/// session is running; cleared when a new session starts.
final liveAlertsProvider = NotifierProvider<LiveAlertsNotifier, List<LiveAlert>>(LiveAlertsNotifier.new);

/// Alerts the user hasn't looked at yet.
final unseenLiveAlertsProvider = Provider<List<LiveAlert>>(
  (ref) => ref.watch(liveAlertsProvider).where((a) => !a.seen).toList(),
);

class LiveAlertsNotifier extends Notifier<List<LiveAlert>> {
  late LiveAlertEngine _engine;
  DateTime? _lastPacketAt; // time of the newest packet seen (packet clock)
  DateTime? _lastArrival; // when it arrived (wall clock), for the lost-signal check

  @override
  List<LiveAlert> build() {
    _engine = LiveAlertEngine(ref.read(normalRangesProvider));
    ref.listen(normalRangesProvider, (_, r) => _engine.ranges = r);

    ref.listen(sessionProvider, (prev, next) {
      final restarted = next.active && (prev == null || !prev.active || prev.startedAt != next.startedAt);
      if (restarted) {
        _engine.reset();
        state = const [];
      }
    });

    ref.listen<AsyncValue<List<SensorPacket>>>(liveWindowProvider, (_, next) {
      final w = next.valueOrNull;
      if (w == null || w.isEmpty) return;
      final p = w.last;
      if (_lastPacketAt != null && !p.time.isAfter(_lastPacketAt!)) return; // same packet again
      _lastPacketAt = p.time;
      _lastArrival = DateTime.now();
      if (!ref.read(sessionProvider).active) return;
      add(_engine.check(p));
    }, fireImmediately: true);

    final timer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!ref.read(sessionProvider).active) return;
      final a = _engine.checkSignal(DateTime.now(), _lastArrival);
      if (a != null) add([a]);
    });
    ref.onDispose(timer.cancel);

    return const [];
  }

  /// Adds new alerts to the top of the list.
  void add(List<LiveAlert> fresh) {
    if (fresh.isEmpty) return;
    if (fresh.any((a) => a.level != LiveAlertLevel.info)) HapticFeedback.heavyImpact();
    // Keep the list short: one night rarely needs more than 50.
    state = [...fresh.reversed, ...state].take(50).toList();
  }

  void markSeen(String id) => state = [for (final a in state) a.id == id ? a.markSeen() : a];

  void markAllSeen() => state = [for (final a in state) a.seen ? a : a.markSeen()];

  void clear() => state = const [];
}
