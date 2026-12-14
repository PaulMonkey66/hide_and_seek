import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/design_tokens.dart';

/// Geometric HIDE+SEEK wordmark modeled after Reference Images/Style.png.
class HideSeekWordmark extends StatelessWidget {
  const HideSeekWordmark({
    super.key,
    this.fontSize = 20,
    this.onDark = true,
    this.showSubtitle = false,
  });

  final double fontSize;
  final bool onDark;
  final bool showSubtitle;

  @override
  Widget build(BuildContext context) {
    final textColor = onDark
        ? JetLagColors.cardPureWhite
        : JetLagColors.midnightNavy;

    final baseStyle = GoogleFonts.montserrat(
      fontSize: fontSize,
      fontWeight: FontWeight.w900,
      letterSpacing: 0.8,
      height: 1.0,
      color: textColor,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('HIDE', style: baseStyle),
            Text(
              '+',
              style: baseStyle.copyWith(color: JetLagColors.signalRed),
            ),
            Text('SEEK', style: baseStyle),
            const SizedBox(width: 8),
            // Compact retro transit stripe motif from Style.png
            Container(
              height: fontSize * 0.65,
              width: 14,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    JetLagColors.warmMarigold,
                    JetLagColors.sunsetOrange,
                    JetLagColors.signalRed,
                  ],
                ),
              ),
            ),
          ],
        ),
        if (showSubtitle) ...[
          const SizedBox(height: 3),
          Text(
            'LOWER MAINLAND EDITION',
            style: GoogleFonts.montserrat(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.4,
              color: textColor.withValues(alpha: 0.72),
            ),
          ),
        ],
      ],
    );
  }
}
