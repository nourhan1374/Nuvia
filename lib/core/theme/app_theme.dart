import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

class AppTheme {
  AppTheme._();

  static ThemeData get dark {
    final base = ThemeData(brightness: Brightness.dark, useMaterial3: true);
    final text = base.textTheme.apply(
      fontFamily: GoogleFonts.manrope().fontFamily,
      bodyColor: AppColors.textHi,
      displayColor: AppColors.textHi,
    );
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.bg,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.lavender,
        secondary: AppColors.sky,
        surface: AppColors.surface,
        error: AppColors.coral,
        onPrimary: AppColors.bgDeep,
      ),
      textTheme: text,
      splashFactory: InkRipple.splashFactory,
      highlightColor: Colors.transparent,
      splashColor: Colors.white.withValues(alpha: 0.06),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.white : AppColors.lavender,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.violet : AppColors.bgDeep.withValues(alpha: 0.5),
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      sliderTheme: base.sliderTheme.copyWith(
        activeTrackColor: AppColors.lavender,
        inactiveTrackColor: Colors.white.withValues(alpha: 0.12),
        thumbColor: Colors.white,
        overlayColor: AppColors.lavender.withValues(alpha: 0.2),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      }),
    );
  }
}

/// Typography: Sora for headings and readings, Manrope for everything else.
class AppText {
  AppText._();

  static TextStyle display(
    double size, {
    FontWeight weight = FontWeight.w600,
    Color color = AppColors.textHi,
    double? spacing,
    double? height,
  }) =>
      GoogleFonts.sora(fontSize: size, fontWeight: weight, color: color, letterSpacing: spacing, height: height);

  static TextStyle body(
    double size, {
    FontWeight weight = FontWeight.w400,
    Color color = AppColors.textMid,
    double? height,
    double? spacing,
  }) =>
      GoogleFonts.manrope(fontSize: size, fontWeight: weight, color: color, height: height, letterSpacing: spacing);

  static TextStyle get label => body(11, weight: FontWeight.w600, color: AppColors.textLow, spacing: 1.1);
  static TextStyle get button => body(15.5, weight: FontWeight.w700, color: Colors.white, spacing: 0.2);
}
