import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/design_tokens.dart';
import '../../models/round_state.dart';

/// Jet Lag Broadcast Clock & Standings HUD modeled directly after
/// `Reference Images/Timers and Curses.png`.
class BroadcastTimerCard extends StatelessWidget {
  const BroadcastTimerCard({
    super.key,
    required this.clockSnapshot,
    required this.standings,
    this.activeHiderUid,
  });

  final RoundClockSnapshot clockSnapshot;
  final List<BroadcastStandingRow> standings;
  final String? activeHiderUid;

  Color _accentStripeColor() {
    if (clockSnapshot.isPaused) return JetLagColors.warmMarigold;
    switch (clockSnapshot.phase) {
      case RoundPhase.hiding:
      case RoundPhase.endgame:
        return JetLagColors.signalRed;
      case RoundPhase.seeking:
        return JetLagColors.midnightNavy;
      case RoundPhase.found:
        return JetLagColors.measuringGreen;
      case RoundPhase.prep:
        return JetLagColors.photosSkyBlue;
    }
  }

  int _activeHiderRank() {
    if (activeHiderUid == null) return 1;
    for (final row in standings) {
      if (row.uid == activeHiderUid) return row.rank;
    }
    return 1;
  }

  static Color rankColor(int rank) {
    switch (rank) {
      case 1:
        return JetLagColors.rankGold;
      case 2:
        return JetLagColors.rankSilver;
      default:
        return JetLagColors.rankBronze;
    }
  }

  static String rankSuffix(int rank) {
    switch (rank) {
      case 1:
        return 'st';
      case 2:
        return 'nd';
      case 3:
        return 'rd';
      default:
        return 'th';
    }
  }

  @override
  Widget build(BuildContext context) {
    final showRankOnMain =
        clockSnapshot.phase == RoundPhase.seeking ||
        clockSnapshot.phase == RoundPhase.endgame ||
        clockSnapshot.phase == RoundPhase.found;
    final activeRank = _activeHiderRank();
    final stripeColor = _accentStripeColor();
    final otherStandings = standings.where((r) => !r.isLiveHider).take(3).toList();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // Main tabular HH:MM:SS broadcast clock card
        Container(
          decoration: BoxDecoration(
            color: JetLagColors.hudOffWhite.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
            boxShadow: const [
              BoxShadow(
                color: Color(0x38000000),
                blurRadius: 8,
                offset: Offset(0, 3),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: IntrinsicHeight(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showRankOnMain)
                  _RankBadge(rank: activeRank, height: 38, fontSize: 18)
                else
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    color: stripeColor,
                    alignment: Alignment.center,
                    child: Text(
                      clockSnapshot.isPaused
                          ? 'PAUSE'
                          : clockSnapshot.phase.badgeLabel,
                      style: GoogleFonts.montserrat(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                        color: clockSnapshot.isPaused
                            ? JetLagColors.midnightNavy
                            : JetLagColors.cardPureWhite,
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (clockSnapshot.isPaused)
                        const Padding(
                          padding: EdgeInsets.only(right: 5),
                          child: Icon(
                            Icons.pause_circle_filled,
                            size: 16,
                            color: JetLagColors.signalRed,
                          ),
                        ),
                      Text(
                        clockSnapshot.formattedClock,
                        style: GoogleFonts.montserrat(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                          height: 1.05,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: JetLagColors.midnightNavy,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(width: 6, color: stripeColor),
              ],
            ),
          ),
        ),
        if (otherStandings.isNotEmpty) const SizedBox(height: 5),
        // Stacked completed standings rows for OTHER players with square avatars
        for (final row in otherStandings)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Container(
              decoration: BoxDecoration(
                color: JetLagColors.hudOffWhite.withValues(alpha: 0.95),
                borderRadius: BorderRadius.circular(3),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x2A000000),
                    blurRadius: 4,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _RankBadge(rank: row.rank, height: 24, fontSize: 12.5),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    child: Text(
                      row.formattedTime,
                      style: GoogleFonts.montserrat(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: JetLagColors.midnightNavy,
                      ),
                    ),
                  ),
                  _SquareAvatar(
                    displayName: row.displayName,
                    photoUrl: row.photoUrl,
                    highlight: row.isLiveHider,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _RankBadge extends StatelessWidget {
  const _RankBadge({
    required this.rank,
    required this.height,
    required this.fontSize,
  });

  final int rank;
  final double height;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final bg = BroadcastTimerCard.rankColor(rank);
    final suffix = BroadcastTimerCard.rankSuffix(rank);
    return Container(
      height: height,
      padding: EdgeInsets.symmetric(horizontal: height > 30 ? 8 : 6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [bg, bg.withValues(alpha: 0.82)],
        ),
      ),
      alignment: Alignment.center,
      child: RichText(
        text: TextSpan(
          children: [
            TextSpan(
              text: '$rank',
              style: GoogleFonts.montserrat(
                fontSize: fontSize,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: JetLagColors.cardPureWhite,
              ),
            ),
            WidgetSpan(
              alignment: PlaceholderAlignment.top,
              child: Transform.translate(
                offset: const Offset(0, -2),
                child: Text(
                  suffix,
                  style: GoogleFonts.montserrat(
                    fontSize: fontSize * 0.56,
                    fontWeight: FontWeight.w800,
                    color: JetLagColors.cardPureWhite,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SquareAvatar extends StatelessWidget {
  const _SquareAvatar({
    required this.displayName,
    this.photoUrl,
    this.highlight = false,
  });

  final String displayName;
  final String? photoUrl;
  final bool highlight;

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'JL';
    if (parts.length == 1) {
      return parts.first
          .substring(0, parts.first.length >= 2 ? 2 : 1)
          .toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: highlight
            ? JetLagColors.signalRed
            : JetLagColors.midnightNavy,
      ),
      clipBehavior: Clip.antiAlias,
      child: photoUrl != null && photoUrl!.isNotEmpty
          ? Image.network(
              photoUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Center(
                child: Text(
                  _initials(displayName),
                  style: GoogleFonts.montserrat(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: JetLagColors.cardPureWhite,
                  ),
                ),
              ),
            )
          : Center(
              child: Text(
                _initials(displayName),
                style: GoogleFonts.montserrat(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  color: JetLagColors.cardPureWhite,
                ),
              ),
            ),
    );
  }
}
