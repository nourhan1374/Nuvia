import 'package:material_ui/material_ui.dart';

import 'program_json.dart';

// ───────────────────────── Travel / Jet Lag (MR15–MR18) ─────────────────────────

/// A trip (MR15). Offsets are minutes east of UTC.
@immutable
class TripPlan {
  const TripPlan({
    required this.destination,
    required this.departure,
    required this.returnDate,
    required this.destinationOffsetMin,
    required this.homeOffsetMin,
  });

  final String destination;
  final DateTime departure;
  final DateTime returnDate;
  final int destinationOffsetMin;
  final int homeOffsetMin;

  /// Positive = destination is ahead (eastward travel).
  int get differenceMin => destinationOffsetMin - homeOffsetMin;

  /// True when the night that ended on [morning] was spent away from home, so
  /// the mattress could not record it (MR18).
  bool isAway(DateTime morning) {
    final m = dayOnly(morning);
    return m.isAfter(dayOnly(departure)) && !m.isAfter(dayOnly(returnDate));
  }

  /// Nights spent away (the mornings from the day after departure to return).
  int get nightsAway => dayOnly(returnDate).difference(dayOnly(departure)).inDays;

  /// Stable key of a trip: its departure day and destination.
  String get key => '${isoDay(departure)}|$destination';

  TripPlan copyWith({String? destination, DateTime? departure, DateTime? returnDate}) => TripPlan(
        destination: destination ?? this.destination,
        departure: departure ?? this.departure,
        returnDate: returnDate ?? this.returnDate,
        destinationOffsetMin: destinationOffsetMin,
        homeOffsetMin: homeOffsetMin,
      );

  Map<String, Object?> toJson() => {
        'destination': destination,
        'departure': isoDay(departure),
        'return': isoDay(returnDate),
        'destOffset': destinationOffsetMin,
        'homeOffset': homeOffsetMin,
      };
  static TripPlan? fromJson(Map<String, dynamic> j) {
    final dep = parseDate(j['departure']);
    final ret = parseDate(j['return']);
    if (dep == null || ret == null) return null;
    return TripPlan(
      destination: j['destination'] as String? ?? 'Destination',
      departure: dep,
      returnDate: ret,
      destinationOffsetMin: (j['destOffset'] as num?)?.toInt() ?? 0,
      homeOffsetMin: (j['homeOffset'] as num?)?.toInt() ?? 0,
    );
  }
}
