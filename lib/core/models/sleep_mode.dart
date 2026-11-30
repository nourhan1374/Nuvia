import 'package:material_ui/material_ui.dart';

/// A personalization mode. Same app — different content, goals and permissions.
class SleepMode {
  const SleepMode({
    required this.id,
    required this.name,
    required this.tagline,
    required this.description,
    required this.icon,
    required this.colors,
    required this.features,
    required this.settings,
    required this.defaultGoalHours,
    required this.spotlightTitle,
    required this.spotlightBody,
    required this.metricLabel,
    required this.metricValue,
    this.hasDependents = false,
  });

  final String id;
  final String name;
  final String tagline;
  final String description;
  final IconData icon;
  final List<Color> colors;
  final List<String> features; // what changes on the dashboard
  final List<String> settings; // mode-specific toggles
  final double defaultGoalHours;
  final bool hasDependents;

  // Content shown on the Home "mode spotlight" card.
  final String spotlightTitle;
  final String spotlightBody;
  final String metricLabel;
  final String metricValue;

  LinearGradient get gradient => LinearGradient(
        colors: colors,
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
}
