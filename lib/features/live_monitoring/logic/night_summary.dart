/// A plain-words summary of last night, built from the recorded night with
/// fixed rules (no AI). Pure Dart, unit-tested in `test/night_summary_test.dart`.
///
/// Readings are compared with the person's normal ranges ([NormalRanges]),
/// the same ranges the live alerts use, so the summary and the alerts agree.
library;

import 'dart:math' as math;

import '../../../core/models/sleep_night.dart';
import 'live_alerts.dart';

enum SummaryTopic { sleep, heart, breathing, snoring, cough, bed, room, air }

/// One fact in the summary, shown as a small tile.
class SummaryItem {
  const SummaryItem({required this.topic, required this.label, required this.value, required this.note, required this.ok});
  final SummaryTopic topic;
  final String label; // "Heart rate"
  final String value; // "61 bpm"
  final String note; // "inside your normal 49–74"
  final bool ok; // false = worth a look
}

class NightSummary {
  const NightSummary({
    required this.night,
    required this.headline,
    required this.text,
    required this.items,
    required this.outOfRange,
  });

  final SleepNight night;

  /// e.g. "A good night"
  final String headline;

  /// Two or three sentences in plain words.
  final String text;

  final List<SummaryItem> items;

  /// How many 10-minute readings (heart, breathing, room, air) were outside
  /// the normal range. Stands in for last night's alerts until the backend
  /// stores them.
  final int outOfRange;

  int get needsLook => items.where((i) => !i.ok).length;

  // Fixed comfort limits for the room (common sleep guidance).
  static const minSleepMin = 7 * 60;
  static const stuffyEco2 = 1000.0;
  static const manyCoughs = 4;
  static const manyExits = 2;

  static NightSummary from(SleepNight n, NormalRanges ranges, {List<SleepNight> history = const []}) {
    final past = history.take(14).toList();
    final snoreUsual =
        past.isEmpty ? null : past.map((e) => e.snoreEvents).reduce((a, b) => a + b) / past.length;

    String r0(double v) => v.round().toString();
    String span(MetricRange m) => '${r0(m.low)}–${r0(m.high)}';
    int outside(List<double> xs, MetricRange m) => xs.where((v) => !m.contains(v)).length;
    String times(int k) => k == 1 ? 'once' : (k == 2 ? 'twice' : '$k times');

    // ── Sleep
    final sleptOk = n.durationMin >= minSleepMin;
    final sleep = SummaryItem(
      topic: SummaryTopic.sleep,
      label: 'Sleep',
      value: n.durationLabel,
      note: '${(n.efficiency * 100).round()}% of time in bed asleep${sleptOk ? '' : ' · under 7 h'}',
      ok: sleptOk,
    );

    // ── Heart / breathing (ADXL355)
    final hrOut = outside(n.heartRate, ranges.heart);
    final heart = SummaryItem(
      topic: SummaryTopic.heart,
      label: 'Heart rate',
      value: '${r0(n.hrAvg)} bpm',
      note: hrOut == 0
          ? 'stayed in ${ranges.heart.whose} ${span(ranges.heart)}'
          : 'left ${ranges.heart.whose} ${span(ranges.heart)} ${times(hrOut)}',
      ok: hrOut == 0,
    );
    final rrOut = outside(n.respiration, ranges.breathing);
    final breathing = SummaryItem(
      topic: SummaryTopic.breathing,
      label: 'Breathing',
      value: '${n.respAvg.toStringAsFixed(1)} /min',
      note: rrOut == 0
          ? 'stayed in ${ranges.breathing.whose} ${span(ranges.breathing)}'
          : 'left ${ranges.breathing.whose} ${span(ranges.breathing)} ${times(rrOut)}',
      ok: rrOut == 0,
    );

    // ── Sound (INMP441)
    final moreSnoring = snoreUsual != null && n.snoreEvents > snoreUsual * 1.2 && n.snoreEvents >= 15;
    final snoring = SummaryItem(
      topic: SummaryTopic.snoring,
      label: 'Snoring',
      value: '${n.snoreEvents}',
      note: snoreUsual == null ? 'snores' : (moreSnoring ? 'more than your usual ${r0(snoreUsual)}' : 'about your usual ${r0(snoreUsual)}'),
      ok: !moreSnoring,
    );
    final cough = SummaryItem(
      topic: SummaryTopic.cough,
      label: 'Coughs',
      value: '${n.coughEvents}',
      note: n.coughEvents == 0 ? 'none' : (n.coughEvents >= manyCoughs ? 'more than a few' : 'a few'),
      ok: n.coughEvents < manyCoughs,
    );

    // ── Bed (FSR)
    final bed = SummaryItem(
      topic: SummaryTopic.bed,
      label: 'Got up',
      value: '${n.bedExits}',
      note: n.bedExits == 0 ? 'stayed in bed all night' : 'time${n.bedExits == 1 ? '' : 's'} out of bed',
      ok: n.bedExits < manyExits,
    );

    // ── Room (SHT31)
    final tempOk = ranges.temperature.contains(n.tempAvg);
    final humOk = ranges.humidity.contains(n.humidityAvg);
    final room = SummaryItem(
      topic: SummaryTopic.room,
      label: 'Room',
      value: '${n.tempAvg.toStringAsFixed(1)}°C · ${r0(n.humidityAvg)}%',
      note: tempOk && humOk
          ? 'comfortable'
          : [
              if (!tempOk) n.tempAvg > ranges.temperature.high ? 'warmer than usual' : 'colder than usual',
              if (!humOk) n.humidityAvg > ranges.humidity.high ? 'humid' : 'dry',
            ].join(' · '),
      ok: tempOk && humOk,
    );

    // ── Air (SGP30)
    final co2Peak = n.eco2.reduce(math.max);
    final air = SummaryItem(
      topic: SummaryTopic.air,
      label: 'Air',
      value: '${r0(co2Peak)} ppm',
      note: co2Peak > stuffyEco2 ? 'CO₂ peak · got stuffy' : 'CO₂ peak · fresh enough',
      ok: co2Peak <= stuffyEco2,
    );

    final items = [sleep, heart, breathing, snoring, cough, bed, room, air];

    final outOfRange = hrOut +
        rrOut +
        outside(n.temperature, ranges.temperature) +
        outside(n.humidity, ranges.humidity) +
        n.eco2.where((v) => v > ranges.eco2.high).length;

    // ── Words
    final headline = switch (n.score) {
      >= 85 => 'An excellent night',
      >= 70 => 'A good night',
      >= 55 => 'A fair night',
      _ => 'A restless night',
    };

    final s = <String>[];
    s.add('You slept ${n.durationLabel} (score ${n.score}).');
    if (heart.ok && breathing.ok) {
      s.add('Heart rate and breathing stayed in your normal range.');
    } else {
      final parts = [
        if (!heart.ok) 'heart rate left your normal range ${times(hrOut)}',
        if (!breathing.ok) 'breathing left its normal range ${times(rrOut)}',
      ].join(' and ');
      s.add('${parts[0].toUpperCase()}${parts.substring(1)}.');
    }
    final events = [
      if (n.coughEvents > 0) 'coughed ${times(n.coughEvents)}',
      if (n.snoreEvents > 0) 'snored ${n.snoreEvents} times',
      if (n.bedExits > 0) 'got up ${times(n.bedExits)}',
    ];
    if (events.isNotEmpty) {
      s.add('You ${_list(events)}.');
    }
    s.add(room.ok ? 'The room was comfortable.' : 'The room was ${room.note.replaceAll(' · ', ' and ')}.');

    return NightSummary(night: n, headline: headline, text: s.join(' '), items: items, outOfRange: outOfRange);
  }

  static String _list(List<String> xs) =>
      xs.length == 1 ? xs.first : '${xs.sublist(0, xs.length - 1).join(', ')} and ${xs.last}';
}
