import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/design_tokens.dart';
import '../../../core/widgets/jetlag_hud/hide_seek_wordmark.dart';
import '../../../core/widgets/jetlag_hud/placeholder_card.dart';
import '../../../core/widgets/jetlag_hud/version_badge.dart';

/// Web-only Curator Studio shell (Area Packs, Card Packs, Replays & Stats).
class WebCuratorShell extends StatefulWidget {
  const WebCuratorShell({
    super.key,
    required this.navigationShell,
    this.blockedLivePlayNotice = false,
  });

  final StatefulNavigationShell navigationShell;
  final bool blockedLivePlayNotice;

  @override
  State<WebCuratorShell> createState() => _WebCuratorShellState();
}

class _WebCuratorShellState extends State<WebCuratorShell> {
  bool _dismissedNotice = false;

  @override
  Widget build(BuildContext context) {
    final idx = widget.navigationShell.currentIndex;
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            HideSeekWordmark(fontSize: 18),
            SizedBox(width: 14),
            Text(
              'CURATOR STUDIO (WEB)',
              style: TextStyle(fontSize: 13, letterSpacing: 1.0),
            ),
          ],
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: Center(child: VersionBadge(compact: true)),
          ),
        ],
      ),
      body: Column(
        children: [
          if (widget.blockedLivePlayNotice && !_dismissedNotice)
            MaterialBanner(
              backgroundColor: JetLagColors.warmMarigold.withValues(alpha: 0.2),
              leading: const Icon(
                Icons.phonelink_lock,
                color: JetLagColors.midnightNavy,
              ),
              content: Text(
                'Gameplay is mobile-only (iOS/Android). Use the Web Curator Studio to build Area Packs, edit Card Packs, and review Replays.',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w600,
                  color: JetLagColors.midnightNavy,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => setState(() => _dismissedNotice = true),
                  child: const Text('DISMISS'),
                ),
              ],
            ),
          Expanded(
            child: Row(
              children: [
                NavigationRail(
                  selectedIndex: idx,
                  extended: MediaQuery.sizeOf(context).width >= 900,
                  backgroundColor: JetLagColors.cardPureWhite,
                  onDestinationSelected: (targetIndex) {
                    widget.navigationShell.goBranch(
                      targetIndex,
                      initialLocation: targetIndex == idx,
                    );
                  },
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.public_outlined),
                      selectedIcon: Icon(Icons.public),
                      label: Text('Area Packs'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.style_outlined),
                      selectedIcon: Icon(Icons.style),
                      label: Text('Card Packs'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.replay_circle_filled_outlined),
                      selectedIcon: Icon(Icons.replay_circle_filled),
                      label: Text('Replays & Stats'),
                    ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: widget.navigationShell),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class WebAreaPacksPlaceholderView extends StatelessWidget {
  const WebAreaPacksPlaceholderView({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: const [
        JetLagBannerHeader(
          title: 'AREA PACK CURATOR STUDIO',
          subtitle:
              'Metro Vancouver Municipalities, Borders, Transit Tiers & Editable POIs',
          color: JetLagColors.measuringGreen,
        ),
        SizedBox(height: 16),
        StepPlaceholderCard(
          title: 'Metro Vancouver Municipality & POI Curator',
          description:
              'Select Metro Vancouver municipalities, draw custom borders or exclusion zones, toggle SkyTrain/SeaBus/RapidBus hubs, and edit auto-seeded POIs.',
          stepBadge: 'Coming in Step 8',
          accentColor: JetLagColors.measuringGreen,
          icon: Icons.edit_location_alt_outlined,
        ),
      ],
    );
  }
}

class WebCardPacksPlaceholderView extends StatelessWidget {
  const WebCardPacksPlaceholderView({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: const [
        JetLagBannerHeader(
          title: 'CARD PACK EDITOR',
          subtitle:
              'Base Game (100) ± Expansion Pack Vol. 1 (80) + Custom Cards',
          color: JetLagColors.expansionPurple,
        ),
        SizedBox(height: 16),
        StepPlaceholderCard(
          title: 'Custom Card Pack Builder',
          description:
              'Toggle Base & Expansion 1 cards, adjust quantities and S/M/L values, create custom curses, and save reusable packs to Firestore.',
          stepBadge: 'Coming in Step 4',
          accentColor: JetLagColors.expansionPurple,
          icon: Icons.style_outlined,
        ),
      ],
    );
  }
}

class WebReplaysPlaceholderView extends StatelessWidget {
  const WebReplaysPlaceholderView({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: const [
        JetLagBannerHeader(
          title: 'REPLAYS & STATS ARCHIVE',
          subtitle:
              'Widescreen Breadcrumb GPS Replay, Fog-of-War Timeline & Friend Leaderboard',
          color: JetLagColors.midnightNavy,
        ),
        SizedBox(height: 16),
        StepPlaceholderCard(
          title: 'Saved Game Breadcrumb Replay & Stats',
          description:
              'Scrub through completed Lower Mainland games at 1x / 5x / 20x speed and review MVP elimination questions.',
          stepBadge: 'Coming in Step 20',
          accentColor: JetLagColors.midnightNavy,
          icon: Icons.analytics_outlined,
        ),
      ],
    );
  }
}
