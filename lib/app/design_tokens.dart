import 'package:flutter/material.dart';

/// Official Jet Lag: Hide + Seek visual language tokens.
///
/// Colors, radii, and textures match `IMPLEMENTATION_PLAN.md` Section 4
/// and the broadcast / physical box assets in `Reference Images/`.
abstract final class JetLagColors {
  // Brand Core (Style.png)
  static const midnightNavy = Color(0xFF1E2B3A);
  static const signalRed = Color(0xFFD94B43);
  static const menuBannerRed = Color(0xFFE53935);
  static const warmMarigold = Color(0xFFF4C343);
  static const sunsetOrange = Color(0xFFE87A35);
  static const expansionPurple = Color(0xFF4E3B7B);
  static const trayOffWhite = Color(0xFFF2F3F5);
  static const hudOffWhite = Color(0xFFF4F5F7);

  // 6 Question Categories (Question Overview.png & Question Overview 2.png)
  static const matchingNavy = Color(0xFF253447);
  static const measuringGreen = Color(0xFF46A049);
  static const thermometerYellow = Color(0xFFF7C948);
  static const radarOrange = Color(0xFFF27935);
  static const tentaclesPurple = Color(0xFF9368B7);
  static const photosSkyBlue = Color(0xFF7FB2D4);

  // Cartographic Map & Fog-of-War (Maps.png & Seeker Map.png)
  static const mapWater = Color(0xFF9EC6DC);
  static const mapActiveLand = Color(0xFFF5F7F8);
  static const mapActiveLandBright = Color(0xFFF7F8F9);
  static const mapOutOfPlayLand = Color(0xFFCDD7DC);
  static const mapRoadTan = Color(0xFFD9C9A3);
  static const fogOfWarSlate = Color(0xFF1E3A52);
  static const stationPillNavy = Color(0xFF1D2D3E);

  // Broadcast HUD & Rank Badges (Timers and Curses.png)
  static const curseFloatingPurple = Color(0xFF4B3E6E);
  static const rankGold = Color(0xFFC59B27);
  static const rankSilver = Color(0xFF9DA3A8);
  static const rankBronze = Color(0xFFC28550);

  // Time Bonus Tiers
  static const bonusRed = Color(0xFFD94B43);
  static const bonusOrange = Color(0xFFF27935);
  static const bonusYellow = Color(0xFFF7C948);
  static const bonusGreen = Color(0xFF46A049);
  static const bonusBlue = Color(0xFF2E7BB4);
  static const bonusBlack = Color(0xFF1A202C);

  // Card Table, Hand Mat & Curse Reveal (Hand.png, Card Selection.png, Curse.png)
  static const handMatSlate = Color(0xFF7A8B9B);
  static const emptyHandSlot = Color(0x615F7080); // ~38% alpha
  static const drawTrayCrimson = Color(0xFF9E5158);
  static const cardPureWhite = Color(0xFFFFFFFF);
  static const curseBurstSkyBlue = Color(0xFF8AB6C9);
}

abstract final class JetLagRadii {
  /// Sharp-cornered geometry for Question tiles, cards, and station pills.
  static const double tileRadius = 4.0;
  static const double cardRadius = 4.0;
  static const double hudCardRadius = 6.0;

  /// Full pill radius reserved for floating Curse chips (#4B3E6E).
  static const double cursePillRadius = 20.0;
}

abstract final class JetLagAssets {
  static const String printGrain = 'assets/textures/print_grain.png';
}
