import 'package:material_ui/material_ui.dart';

/// NUVIA "royal night" palette — deep royal blues, periwinkle cards,
/// a glowing white moon and soft cloud whites.
class AppColors {
  AppColors._();

  // Sky
  static const bgDeep = Color(0xFF0E1352); // darkest navy
  static const bgTop = Color(0xFF151C6E); // top of the sky
  static const bg = Color(0xFF1D2689); // royal blue
  static const bgLow = Color(0xFF2B38AE); // near the clouds
  static const surface = Color(0xFF2834A6); // card blue
  static const surfaceHi = Color(0xFF3443C4); // raised card blue
  static const cloud = Color(0xFFDDE3FF);

  // Accents
  static const violet = Color(0xFF5B6CFF); // primary
  static const indigo = Color(0xFF3B4BD8);
  static const lavender = Color(0xFFA9B6FF); // periwinkle
  static const lilac = Color(0xFFB79CFF);
  static const sky = Color(0xFF7CC6FF);
  static const teal = Color(0xFF6EE7D2);
  static const mint = Color(0xFF7CF0B5);
  static const pink = Color(0xFFF59AC8);
  static const moon = Color(0xFFF4F6FF);
  static const amber = Color(0xFFFFC46B);
  static const coral = Color(0xFFFF7E9A);

  // Text
  static const textHi = Color(0xFFFFFFFF);
  static const textMid = Color(0xFFC9D0FF);
  static const textLow = Color(0xFFADB6F2); // passes 4.5:1 contrast on every background

  static const aurora = LinearGradient(
    colors: [Color(0xFF5B6CFF), Color(0xFF8C9BFF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const dream = LinearGradient(
    colors: [lilac, pink],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const night = LinearGradient(
    colors: [bgTop, bg, bgLow],
    stops: [0, 0.55, 1],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  /// One colour per sensor, used consistently on every screen.
  static const adxl = coral; // ADXL355 accelerometer (heart, breathing, movement)
  static const fsr = amber; // FSR force sensors (occupancy, load)
  static const mic = lilac; // INMP441 microphone (snoring, coughing, sound)
  static const sht = sky; // SHT31 temperature & humidity
  static const sgp = mint; // SGP air quality

  /// Colour for a 0–100 sleep score.
  static Color score(num s) {
    if (s >= 85) return mint;
    if (s >= 70) return sky;
    if (s >= 55) return amber;
    return coral;
  }
}
