import 'package:material_ui/material_ui.dart';

import 'program_json.dart';

// ───────────────────────── Elderly (MR23–MR26) ─────────────────────────

@immutable
class ElderlyPlan {
  const ElderlyPlan({
    this.noReturnMin = 15,
    this.notifyFrom = const TimeOfDay(hour: 22, minute: 0),
    this.notifyUntil = const TimeOfDay(hour: 7, minute: 0),
  });

  static const noReturnOptions = [10, 15, 20, 30];

  /// MR24: notify the caregiver when the user is out of bed longer than this.
  final int noReturnMin;

  /// MR26: caregiver notifications are only sent inside this window.
  final TimeOfDay notifyFrom;
  final TimeOfDay notifyUntil;

  ElderlyPlan copyWith({int? noReturnMin, TimeOfDay? notifyFrom, TimeOfDay? notifyUntil}) => ElderlyPlan(
        noReturnMin: noReturnMin ?? this.noReturnMin,
        notifyFrom: notifyFrom ?? this.notifyFrom,
        notifyUntil: notifyUntil ?? this.notifyUntil,
      );

  Map<String, Object?> toJson() =>
      {'noReturnMin': noReturnMin, 'from': todMinutes(notifyFrom), 'until': todMinutes(notifyUntil)};
  static ElderlyPlan fromJson(Map<String, dynamic> j) {
    const d = ElderlyPlan();
    final n = (j['noReturnMin'] as num?)?.toInt();
    return ElderlyPlan(
      noReturnMin: n != null && noReturnOptions.contains(n) ? n : d.noReturnMin,
      notifyFrom: todFromJson(j['from'], d.notifyFrom),
      notifyUntil: todFromJson(j['until'], d.notifyUntil),
    );
  }
}
