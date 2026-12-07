import 'package:material_ui/material_ui.dart';

// ───────────────────────── Baby / Parent (MR27–MR30) ─────────────────────────

@immutable
class BabyPlan {
  const BabyPlan({
    this.childName = '',
    this.ageBand = 1,
    this.ownBedConfirmed = false,
    this.childTopperConfirmed = false,
    this.notifyWakings = true,
    this.notifyBedExits = true,
    this.trackParentSleep = true,
  });

  final String childName;

  /// 0 = 0–1 yrs, 1 = 2–4 yrs, 2 = 5–8 yrs (same bands as the mode space).
  final int ageBand;

  /// MR27: monitoring is only switched on for a child-sized topper on the
  /// child's own bed. Never for bed-sharing in an adult bed.
  final bool ownBedConfirmed;
  final bool childTopperConfirmed;

  /// MR28: notify the parent of wakings / bed exits.
  final bool notifyWakings;
  final bool notifyBedExits;

  /// MR29: show the parent's own disruption from their own mattress.
  final bool trackParentSleep;

  bool get setupComplete => childName.trim().isNotEmpty && ownBedConfirmed && childTopperConfirmed;

  BabyPlan copyWith({
    String? childName,
    int? ageBand,
    bool? ownBedConfirmed,
    bool? childTopperConfirmed,
    bool? notifyWakings,
    bool? notifyBedExits,
    bool? trackParentSleep,
  }) =>
      BabyPlan(
        childName: childName ?? this.childName,
        ageBand: ageBand ?? this.ageBand,
        ownBedConfirmed: ownBedConfirmed ?? this.ownBedConfirmed,
        childTopperConfirmed: childTopperConfirmed ?? this.childTopperConfirmed,
        notifyWakings: notifyWakings ?? this.notifyWakings,
        notifyBedExits: notifyBedExits ?? this.notifyBedExits,
        trackParentSleep: trackParentSleep ?? this.trackParentSleep,
      );

  Map<String, Object?> toJson() => {
        'child': childName,
        'age': ageBand,
        'ownBed': ownBedConfirmed,
        'topper': childTopperConfirmed,
        'wakings': notifyWakings,
        'exits': notifyBedExits,
        'parent': trackParentSleep,
      };
  static BabyPlan fromJson(Map<String, dynamic> j) {
    const d = BabyPlan();
    final age = (j['age'] as num?)?.toInt() ?? d.ageBand;
    return BabyPlan(
      childName: j['child'] as String? ?? '',
      ageBand: age.clamp(0, 2),
      ownBedConfirmed: j['ownBed'] as bool? ?? false,
      childTopperConfirmed: j['topper'] as bool? ?? false,
      notifyWakings: j['wakings'] as bool? ?? d.notifyWakings,
      notifyBedExits: j['exits'] as bool? ?? d.notifyBedExits,
      trackParentSleep: j['parent'] as bool? ?? d.trackParentSleep,
    );
  }
}
