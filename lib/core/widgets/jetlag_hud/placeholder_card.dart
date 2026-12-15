import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/design_tokens.dart';

/// Full-width solid color header bar with subtle tactile print grain.
class JetLagBannerHeader extends StatelessWidget {
  const JetLagBannerHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.color = JetLagColors.menuBannerRed,
    this.trailing,
    this.compact = false,
  });

  final String title;
  final String? subtitle;
  final Color color;
  final Widget? trailing;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final fgColor = color.computeLuminance() > 0.48
        ? JetLagColors.midnightNavy
        : JetLagColors.cardPureWhite;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: color,
        image: const DecorationImage(
          image: AssetImage(JetLagAssets.printGrain),
          repeat: ImageRepeat.repeat,
          opacity: 0.25,
        ),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: 16,
        vertical: compact ? 8 : 12,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.toUpperCase(),
                  style: GoogleFonts.montserrat(
                    color: fgColor,
                    fontSize: compact ? 15 : 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      color: fgColor.withValues(alpha: 0.88),
                      fontSize: compact ? 11 : 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Standardized placeholder card marking unbuilt features per Step 1 scope.
class StepPlaceholderCard extends StatelessWidget {
  const StepPlaceholderCard({
    super.key,
    required this.title,
    required this.description,
    required this.stepBadge,
    this.accentColor = JetLagColors.midnightNavy,
    this.icon = Icons.layers_outlined,
    this.onTap,
  });

  final String title;
  final String description;
  final String stepBadge;
  final Color accentColor;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: accentColor,
                borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
              ),
              child: Icon(icon, color: JetLagColors.cardPureWhite, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: GoogleFonts.montserrat(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: JetLagColors.midnightNavy,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(
                            JetLagRadii.tileRadius,
                          ),
                        ),
                        child: Text(
                          stepBadge.toUpperCase(),
                          style: GoogleFonts.montserrat(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: accentColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    description,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: JetLagColors.midnightNavy.withValues(alpha: 0.78),
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? content
          : InkWell(onTap: onTap, child: content),
    );
  }
}
