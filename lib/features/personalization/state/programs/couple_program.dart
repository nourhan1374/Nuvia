import 'package:material_ui/material_ui.dart';

// ───────────────────────── Couple (MR19–MR22) ─────────────────────────

enum BedSide { left, right }

@immutable
class CouplePlan {
  const CouplePlan({
    this.partnerName = '',
    this.mySide = BedSide.left,
    this.iShare = false,
    this.partnerShares = false,
  });

  /// The second sleeper's profile on this mattress (MR19). Empty = not set up.
  final String partnerName;
  final BedSide mySide;

  /// MR22: each partner's data stays private unless they choose to share.
  final bool iShare;

  /// The partner's own choice. In the real system only the partner can change
  /// it from their profile; here it is a clearly marked demo switch.
  final bool partnerShares;

  bool get hasPartner => partnerName.trim().isNotEmpty;
  BedSide get partnerSide => mySide == BedSide.left ? BedSide.right : BedSide.left;

  CouplePlan copyWith({String? partnerName, BedSide? mySide, bool? iShare, bool? partnerShares}) => CouplePlan(
        partnerName: partnerName ?? this.partnerName,
        mySide: mySide ?? this.mySide,
        iShare: iShare ?? this.iShare,
        partnerShares: partnerShares ?? this.partnerShares,
      );

  Map<String, Object?> toJson() =>
      {'partner': partnerName, 'side': mySide.name, 'iShare': iShare, 'partnerShares': partnerShares};
  static CouplePlan fromJson(Map<String, dynamic> j) => CouplePlan(
        partnerName: j['partner'] as String? ?? '',
        mySide: j['side'] == 'right' ? BedSide.right : BedSide.left,
        iShare: j['iShare'] as bool? ?? false,
        partnerShares: j['partnerShares'] as bool? ?? false,
      );
}
