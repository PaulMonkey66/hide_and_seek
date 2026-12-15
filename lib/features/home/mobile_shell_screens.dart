import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../../core/models/user_profile.dart';
import '../../core/widgets/jetlag_hud/hide_seek_wordmark.dart';
import '../../core/widgets/jetlag_hud/placeholder_card.dart';
import '../../core/widgets/jetlag_hud/version_badge.dart';
import '../auth/auth_provider.dart';
import '../card_packs/card_pack_repository.dart';
import '../reference/reference_browser_screen.dart';

/// Mobile 5-tab navigation shell (Home/Lobby, Live Map, Questions, Deck, History).
class MobileAppShell extends StatelessWidget {
  const MobileAppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  static const _tabTitles = [
    'LOBBY & SETUP',
    'LIVE MAP',
    'QUESTION MENU',
    'HIDER DECK',
    'SAVED GAMES',
  ];

  @override
  Widget build(BuildContext context) {
    final idx = navigationShell.currentIndex;
    return Scaffold(
      appBar: AppBar(
        title: const HideSeekWordmark(fontSize: 18, showSubtitle: true),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: JetLagColors.cardPureWhite.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                ),
                child: Text(
                  _tabTitles[idx],
                  style: GoogleFonts.montserrat(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: JetLagColors.cardPureWhite,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: idx,
        onDestinationSelected: (targetIndex) {
          navigationShell.goBranch(
            targetIndex,
            initialLocation: targetIndex == idx,
          );
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: 'Live Map',
          ),
          NavigationDestination(
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(Icons.grid_view_rounded),
            label: 'Questions',
          ),
          NavigationDestination(
            icon: Icon(Icons.style_outlined),
            selectedIcon: Icon(Icons.style),
            label: 'Deck',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'History',
          ),
        ],
      ),
    );
  }
}

/// Tab 1: Home / Lobby placeholder (Auth live in Step 2; Lobby arrives in Step 10).
class MobileHomePlaceholderView extends ConsumerWidget {
  const MobileHomePlaceholderView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    final profile = authState.profile;
    final stats = profile?.careerStats ?? const CareerStats();
    final savedPacksCount =
        ref.watch(userCardPacksProvider).valueOrNull?.length ?? 0;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: JetLagColors.midnightNavy,
            borderRadius: BorderRadius.circular(JetLagRadii.hudCardRadius),
          ),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: JetLagColors.warmMarigold,
                foregroundColor: JetLagColors.midnightNavy,
                child: Text(
                  profile?.initials ?? 'JL',
                  style: GoogleFonts.montserrat(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (profile?.displayName ?? 'Player').toUpperCase(),
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.montserrat(
                        color: JetLagColors.cardPureWhite,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      profile?.email ?? 'Signed in via Firebase Auth',
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: JetLagColors.cardPureWhite.withValues(
                          alpha: 0.78,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: authState.isBusy
                    ? null
                    : () => ref.read(authControllerProvider.notifier).signOut(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: JetLagColors.cardPureWhite,
                  side: BorderSide(
                    color: JetLagColors.cardPureWhite.withValues(alpha: 0.4),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.logout, size: 15),
                label: Text(
                  'SIGN OUT',
                  style: GoogleFonts.montserrat(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'CAREER STATS',
                  style: GoogleFonts.montserrat(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: JetLagColors.midnightNavy,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _CareerStatCell(
                      label: 'GAMES',
                      value: '${stats.gamesPlayed}',
                    ),
                    _CareerStatCell(
                      label: 'ROUNDS',
                      value: '${stats.roundsHidden}',
                    ),
                    _CareerStatCell(
                      label: 'BEST RUN',
                      value: stats.formattedBestHidingTime,
                    ),
                    _CareerStatCell(
                      label: 'DIST KM',
                      value: stats.totalDistanceKm.toStringAsFixed(0),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  savedPacksCount == 0
                      ? 'No saved games yet — No saved packs yet'
                      : 'No saved games yet — $savedPacksCount saved card pack${savedPacksCount == 1 ? "" : "s"}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: JetLagColors.midnightNavy.withValues(alpha: 0.65),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const StepPlaceholderCard(
          title: 'Create / Join Game Room',
          description:
              'Transit-only Lower Mainland lobby (1 Hider vs. 1–3 Seekers) with 6-character room codes, Metric defaults, and Option A Auto-Send policy.',
          stepBadge: 'Coming in Step 10',
          accentColor: JetLagColors.signalRed,
          icon: Icons.groups_2_outlined,
        ),
        StepPlaceholderCard(
          title: 'Rules, 80 Questions & 180 Cards Reference',
          description:
              'Offline Base Game + Expansion Pack Vol. 1 browser with S/M/L & Metric/Imperial resolution.',
          stepBadge: 'Live — Step 3',
          accentColor: JetLagColors.midnightNavy,
          icon: Icons.menu_book_outlined,
          onTap: () => context.push('/play/reference'),
        ),
        StepPlaceholderCard(
          title: 'Custom Card Packs',
          description:
              'Create Base ± Expansion 1 decks, hide money curses, add custom cards, and save to Firestore.',
          stepBadge: 'Live — Step 4',
          accentColor: JetLagColors.expansionPurple,
          icon: Icons.style_outlined,
          onTap: () => context.push('/play/card-packs'),
        ),
        const StepPlaceholderCard(
          title: 'Metro Vancouver Area Packs',
          description:
              'Pick curated municipality packs (North Shore, Vancouver, Full Region) authored in Web Curator Studio.',
          stepBadge: 'Coming in Step 8',
          accentColor: JetLagColors.measuringGreen,
          icon: Icons.public_outlined,
        ),
        const SizedBox(height: 12),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'JET LAG: HIDE + SEEK',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.0,
                color: JetLagColors.midnightNavy,
              ),
            ),
            VersionBadge(),
          ],
        ),
      ],
    );
  }
}

class _CareerStatCell extends StatelessWidget {
  const _CareerStatCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: GoogleFonts.montserrat(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: JetLagColors.midnightNavy,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: GoogleFonts.montserrat(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: JetLagColors.midnightNavy.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tab 2: Live Map placeholder styled with Maps.png cartographic palette.
class MobileMapPlaceholderView extends StatelessWidget {
  const MobileMapPlaceholderView({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const JetLagBannerHeader(
          title: 'Metro Vancouver Transit Grid',
          subtitle: '49.2827° N, 123.1207° W • Street View Disabled',
          color: JetLagColors.midnightNavy,
        ),
        Expanded(
          child: Container(
            width: double.infinity,
            margin: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: JetLagColors.mapWater,
              borderRadius: BorderRadius.circular(JetLagRadii.hudCardRadius),
              border: Border.all(
                color: JetLagColors.midnightNavy.withValues(alpha: 0.2),
              ),
            ),
            child: Stack(
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsets.all(24),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: JetLagColors.mapActiveLand,
                      borderRadius: BorderRadius.circular(
                        JetLagRadii.hudCardRadius,
                      ),
                      border: Border.all(color: JetLagColors.mapRoadTan),
                      boxShadow: [
                        BoxShadow(
                          color: JetLagColors.midnightNavy.withValues(
                            alpha: 0.12,
                          ),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.map_outlined,
                          size: 40,
                          color: JetLagColors.stationPillNavy,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Google Map Placeholder — Step 5',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.montserrat(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: JetLagColors.midnightNavy,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Uncluttered cartographic style, TransLink live future departures (Step 9), background GPS pins (Step 12), and hatched Fog-of-War cutdowns (Step 16).',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: JetLagColors.curseFloatingPurple.withValues(
                        alpha: 0.9,
                      ),
                      borderRadius: BorderRadius.circular(
                        JetLagRadii.cursePillRadius,
                      ),
                    ),
                    child: Text(
                      'ETA TOGGLE: OFF (STEP 9)',
                      style: GoogleFonts.montserrat(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: JetLagColors.cardPureWhite,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Tab 3: Questions Browser (Read-Only Reference live in Step 3; Q&A in Step 14).
class MobileQuestionsPlaceholderView extends StatelessWidget {
  const MobileQuestionsPlaceholderView({super.key});

  @override
  Widget build(BuildContext context) {
    return const QuestionsReferenceView();
  }
}

/// Tab 4: Live Hider Hand & Face-Down Deck (Hand.png / Card Selection.png).
/// Keeps upcoming deck cards hidden during play; links out for between-game lookup.
class MobileDeckPlaceholderView extends StatelessWidget {
  const MobileDeckPlaceholderView({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const JetLagBannerHeader(
          compact: true,
          title: 'HIDER HAND & CURSES',
          subtitle: 'Cards appear only as drawn — Deck Engine arrives in Steps 17–18',
          color: JetLagColors.expansionPurple,
        ),
        Expanded(
          child: Container(
            width: double.infinity,
            color: JetLagColors.handMatSlate,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '6-SLOT HIDER HAND',
                  style: GoogleFonts.montserrat(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: JetLagColors.cardPureWhite,
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: GridView.builder(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 0.72,
                        ),
                    itemCount: 6,
                    itemBuilder: (context, index) {
                      return Container(
                        decoration: BoxDecoration(
                          color: JetLagColors.emptyHandSlot,
                          borderRadius: BorderRadius.circular(
                            JetLagRadii.cardRadius,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            'SLOT ${index + 1}',
                            style: GoogleFonts.montserrat(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: JetLagColors.cardPureWhite.withValues(
                                alpha: 0.7,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: const BoxDecoration(
            color: JetLagColors.drawTrayCrimson,
            border: Border(
              top: BorderSide(color: JetLagColors.midnightNavy, width: 2),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 46,
                decoration: BoxDecoration(
                  color: JetLagColors.midnightNavy,
                  borderRadius: BorderRadius.circular(JetLagRadii.cardRadius),
                  border: Border.all(
                    color: JetLagColors.cardPureWhite,
                    width: 1.5,
                  ),
                ),
                child: const Icon(
                  Icons.shield_outlined,
                  color: JetLagColors.cardPureWhite,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'FACE-DOWN DECK',
                      style: GoogleFonts.montserrat(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                        color: JetLagColors.cardPureWhite,
                      ),
                    ),
                    Text(
                      'Upcoming cards stay hidden until drawn',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: JetLagColors.cardPureWhite.withValues(
                          alpha: 0.85,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: () => context.push('/play/reference?tab=cards'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: JetLagColors.cardPureWhite,
                  side: BorderSide(
                    color: JetLagColors.cardPureWhite.withValues(alpha: 0.7),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  'CARD REF',
                  style: GoogleFonts.montserrat(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Tab 5: History & Broadcast HUD preview (Timers and Curses.png + Step 20).
class MobileHistoryPlaceholderView extends StatelessWidget {
  const MobileHistoryPlaceholderView({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: JetLagColors.hudOffWhite,
            borderRadius: BorderRadius.circular(JetLagRadii.hudCardRadius),
            border: const Border(
              right: BorderSide(color: JetLagColors.midnightNavy, width: 6),
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: JetLagColors.rankGold,
                  borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                ),
                child: Text(
                  '1st',
                  style: GoogleFonts.montserrat(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: JetLagColors.cardPureWhite,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '00:00:00',
                    style: JetLagTheme.tabularClockStyle.copyWith(fontSize: 28),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const VersionBadge(compact: true),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const StepPlaceholderCard(
          title: 'Saved Games, Breadcrumb Replay & Stats',
          description:
              'Revisit any completed Metro Vancouver match, scrub through GPS trails & Fog-of-War cuts, view MVP questions, and launch rematches.',
          stepBadge: 'Coming in Step 20',
          accentColor: JetLagColors.midnightNavy,
          icon: Icons.analytics_outlined,
        ),
      ],
    );
  }
}
