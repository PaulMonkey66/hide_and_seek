import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'design_tokens.dart';

/// Builds the outdoor-readable Jet Lag broadcast theme and text styles.
abstract final class JetLagTheme {
  static const TextStyle tabularClockStyle = TextStyle(
    fontWeight: FontWeight.w800,
    fontFeatures: [FontFeature.tabularFigures()],
    color: JetLagColors.midnightNavy,
    letterSpacing: 0.6,
  );

  static ThemeData light() {
    final baseTextTheme = GoogleFonts.plusJakartaSansTextTheme();
    final headingStyle = GoogleFonts.montserrat(
      fontWeight: FontWeight.w800,
      color: JetLagColors.midnightNavy,
      letterSpacing: 0.6,
    );

    final colorScheme = ColorScheme.fromSeed(
      seedColor: JetLagColors.midnightNavy,
      primary: JetLagColors.midnightNavy,
      secondary: JetLagColors.signalRed,
      tertiary: JetLagColors.warmMarigold,
      surface: JetLagColors.trayOffWhite,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: JetLagColors.trayOffWhite,
      textTheme: baseTextTheme.copyWith(
        headlineSmall: headingStyle.copyWith(fontSize: 20),
        titleLarge: headingStyle.copyWith(fontSize: 18),
        titleMedium: headingStyle.copyWith(fontSize: 15),
        labelLarge: headingStyle.copyWith(fontSize: 13),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: JetLagColors.midnightNavy,
        foregroundColor: JetLagColors.cardPureWhite,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: headingStyle.copyWith(
          color: JetLagColors.cardPureWhite,
          fontSize: 18,
        ),
      ),
      cardTheme: CardThemeData(
        color: JetLagColors.cardPureWhite,
        elevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(JetLagRadii.hudCardRadius),
          side: BorderSide(
            color: JetLagColors.midnightNavy.withValues(alpha: 0.10),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: JetLagColors.cardPureWhite,
        indicatorColor: JetLagColors.midnightNavy.withValues(alpha: 0.12),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return GoogleFonts.montserrat(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected
                ? JetLagColors.midnightNavy
                : JetLagColors.midnightNavy.withValues(alpha: 0.65),
          );
        }),
      ),
    );
  }
}
