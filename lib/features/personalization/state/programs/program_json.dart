import 'package:material_ui/material_ui.dart';

// Shared helpers for the mode programs: day keys and small JSON readers.

DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// "yyyy-mm-dd" of a day.
String isoDay(DateTime d) => dayOnly(d).toIso8601String().substring(0, 10);

/// "yyyy-mm-dd" for a day (used as a key in saved maps).
String dayKey(DateTime d) => isoDay(d);

/// Stable key of one sleep session: its start, to the minute.
String sleepKey(DateTime bedtime) => bedtime.toIso8601String().substring(0, 16);

/// A saved date, or null if missing or unreadable.
DateTime? parseDate(Object? v) => v is String ? DateTime.tryParse(v) : null;

/// A time of day as minutes since midnight (how it is saved).
int todMinutes(TimeOfDay t) => t.hour * 60 + t.minute;

/// A saved time of day, or [fallback].
TimeOfDay todFromJson(Object? v, TimeOfDay fallback) =>
    v is num ? TimeOfDay(hour: (v.toInt() ~/ 60) % 24, minute: v.toInt() % 60) : fallback;

/// A saved list of objects (anything else is skipped).
List<Map<String, dynamic>> jsonList(Object? v) => [
      for (final e in (v as List? ?? const []))
        if (e is Map) e.cast<String, dynamic>()
    ];
