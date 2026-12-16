import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app/design_tokens.dart';
import '../../app/theme.dart';
import '../../core/models/game_session.dart';
import '../../core/models/user_profile.dart';
import '../../core/widgets/jetlag_hud/hide_seek_wordmark.dart';
import '../../core/widgets/jetlag_hud/placeholder_card.dart';
import '../../core/widgets/jetlag_hud/version_badge.dart';
import '../area_packs/area_pack_repository.dart';
import '../area_packs/region_repository.dart';
import '../auth/auth_provider.dart';
import '../card_packs/card_pack_repository.dart';
import '../game_lobby/game_repository.dart';
import '../gameplay/map/game_map_widget.dart';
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
    final savedAreaPacksCount =
        ref.watch(userAreaPacksProvider).valueOrNull?.length ?? 0;
    final regionData = ref.watch(lowerMainlandRegionProvider).valueOrNull;
    final activeGames =
        ref.watch(activeUserGamesProvider).valueOrNull ?? const <GameSession>[];

    final currentUid = profile?.uid ?? '';
    final hostedGames = activeGames
        .where((g) => g.isHost(currentUid))
        .toList();
    final hostedDevGames = hostedGames
        .where((g) => g.isDevMode)
        .toList();

    Future<void> runGameCleanupAction(Future<void> Function() task) async {
      try {
        await task();
      } catch (e) {
        if (!context.mounted) return;
        final msg = e is FirebaseFunctionsException
            ? (e.message ?? e.code)
            : e.toString().replaceFirst('Exception: ', '');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Game action failed: $msg')),
        );
      }
    }

    Future<void> confirmDeleteGames(List<GameSession> targets, String title) async {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          title: Text(title),
          content: Text(
            targets.length == 1
                ? 'Permanently delete room ${targets.first.roomCode} and its snapshots? This cannot be undone.'
                : 'Permanently delete ${targets.length} rooms and their Cloud Storage snapshots? This cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: JetLagColors.signalRed,
                foregroundColor: JetLagColors.cardPureWhite,
              ),
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      await runGameCleanupAction(
        () => ref
            .read(gameRepositoryProvider)
            .deleteGames(targets.map((g) => g.gameId).toList()),
      );
    }

    Future<void> confirmArchiveAll(List<GameSession> targets) async {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          title: Text('Archive ${targets.length} Hosted Games?'),
          content: const Text(
            'Moves all your hosted rooms off Home into Archive / History and stops live timers.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              child: const Text('Archive All'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      await runGameCleanupAction(() async {
        final repo = ref.read(gameRepositoryProvider);
        for (final g in targets) {
          await repo.updateLobby(gameId: g.gameId, action: 'abandon_game');
        }
      });
    }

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
                  'No saved games yet — $savedPacksCount card pack${savedPacksCount == 1 ? "" : "s"} • '
                  '$savedAreaPacksCount area pack${savedAreaPacksCount == 1 ? "" : "s"}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: JetLagColors.midnightNavy.withValues(alpha: 0.65),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (activeGames.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Text(
                  'ACTIVE GAMES (${activeGames.length})',
                  style: GoogleFonts.montserrat(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: JetLagColors.midnightNavy,
                  ),
                ),
                const Spacer(),
                if (hostedDevGames.isNotEmpty || hostedGames.length >= 2)
                  PopupMenuButton<String>(
                    tooltip: 'Clean Up Rooms',
                    onSelected: (choice) {
                      if (choice == 'delete_dev' && hostedDevGames.isNotEmpty) {
                        confirmDeleteGames(
                          hostedDevGames,
                          'Delete ${hostedDevGames.length} Dev Game${hostedDevGames.length == 1 ? '' : 's'}?',
                        );
                      } else if (choice == 'archive_hosted' &&
                          hostedGames.isNotEmpty) {
                        confirmArchiveAll(hostedGames);
                      }
                    },
                    itemBuilder: (_) => [
                      if (hostedDevGames.isNotEmpty)
                        PopupMenuItem<String>(
                          value: 'delete_dev',
                          child: Row(
                            children: [
                              const Icon(
                                Icons.delete_sweep_outlined,
                                size: 18,
                                color: JetLagColors.signalRed,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Delete All Dev Games (${hostedDevGames.length})',
                              ),
                            ],
                          ),
                        ),
                      if (hostedGames.isNotEmpty)
                        PopupMenuItem<String>(
                          value: 'archive_hosted',
                          child: Row(
                            children: [
                              const Icon(
                                Icons.archive_outlined,
                                size: 18,
                                color: JetLagColors.midnightNavy,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Archive All Hosted (${hostedGames.length})',
                              ),
                            ],
                          ),
                        ),
                    ],
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: JetLagColors.midnightNavy.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(
                          JetLagRadii.tileRadius,
                        ),
                        border: Border.all(
                          color: JetLagColors.midnightNavy.withValues(
                            alpha: 0.2,
                          ),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.cleaning_services_outlined,
                            size: 13,
                            color: JetLagColors.midnightNavy,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Clean Up',
                            style: GoogleFonts.montserrat(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: JetLagColors.midnightNavy,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          for (final game in activeGames)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
              decoration: BoxDecoration(
                color: game.isDevMode
                    ? JetLagColors.expansionPurple
                    : JetLagColors.signalRed,
                borderRadius: BorderRadius.circular(JetLagRadii.hudCardRadius),
              ),
              child: Row(
                children: [
                  Icon(
                    game.isDevMode
                        ? Icons.build_circle_outlined
                        : Icons.play_circle_outline,
                    color: JetLagColors.cardPureWhite,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                'RESUME ${game.status.label.toUpperCase()} • ${game.roomCode}',
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.montserrat(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                  color: JetLagColors.cardPureWhite,
                                ),
                              ),
                            ),
                            if (game.isDevMode) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: JetLagColors.warmMarigold,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                                child: Text(
                                  'DEV',
                                  style: GoogleFonts.montserrat(
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w900,
                                    color: JetLagColors.midnightNavy,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${game.areaPackSummary.name} • ${game.players.length}/4 players',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: JetLagColors.cardPureWhite),
                        ),
                      ],
                    ),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: JetLagColors.cardPureWhite,
                      foregroundColor: JetLagColors.midnightNavy,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    onPressed: () => context.push(
                      game.status == GameStatus.active ||
                              game.status == GameStatus.paused
                          ? '/play/game/${game.gameId}'
                          : '/play/lobby/${game.gameId}',
                    ),
                    child: const Text('Open'),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Game options',
                    icon: const Icon(
                      Icons.more_vert,
                      color: JetLagColors.cardPureWhite,
                    ),
                    onSelected: (action) {
                      if (action == 'archive') {
                        runGameCleanupAction(
                          () => ref.read(gameRepositoryProvider).updateLobby(
                            gameId: game.gameId,
                            action: 'abandon_game',
                          ),
                        );
                      } else if (action == 'delete') {
                        confirmDeleteGames(
                          [game],
                          'Delete Room ${game.roomCode}?',
                        );
                      } else if (action == 'leave') {
                        runGameCleanupAction(
                          () => ref.read(gameRepositoryProvider).updateLobby(
                            gameId: game.gameId,
                            action: 'leave_game',
                          ),
                        );
                      }
                    },
                    itemBuilder: (_) {
                      final isHost = game.isHost(currentUid);
                      return [
                        if (isHost) ...[
                          const PopupMenuItem<String>(
                            value: 'archive',
                            child: Row(
                              children: [
                                Icon(Icons.archive_outlined, size: 18),
                                SizedBox(width: 8),
                                Text('Archive'),
                              ],
                            ),
                          ),
                          const PopupMenuItem<String>(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(
                                  Icons.delete_forever_outlined,
                                  size: 18,
                                  color: JetLagColors.signalRed,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Delete Permanently',
                                  style: TextStyle(
                                    color: JetLagColors.signalRed,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else
                          const PopupMenuItem<String>(
                            value: 'leave',
                            child: Row(
                              children: [
                                Icon(Icons.exit_to_app, size: 18),
                                SizedBox(width: 8),
                                Text('Leave Room'),
                              ],
                            ),
                          ),
                      ];
                    },
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
        ],
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TRANSIT-ONLY MULTIPLAYER (1 HIDER VS. 1–3 SEEKERS)',
                  style: GoogleFonts.montserrat(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: JetLagColors.midnightNavy,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => context.push('/play/lobby/create'),
                        icon: const Icon(Icons.add_box_outlined, size: 18),
                        label: const Text('Host Game'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => context.push('/play/lobby/join'),
                        icon: const Icon(Icons.meeting_room_outlined, size: 18),
                        label: const Text('Join by Code'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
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
        StepPlaceholderCard(
          title: 'Metro Vancouver Area Packs',
          description: regionData == null
              ? 'Preview curated municipality packs (North Shore Only, Vancouver Only, Metro Vancouver) or build custom packs on Web.'
              : 'Preview curated municipality packs (North Shore Only, Vancouver Only, Metro Vancouver) or build custom packs on Web.\n\n${regionData.summaryLabel}',
          stepBadge: 'Live — Step 8',
          accentColor: JetLagColors.measuringGreen,
          icon: Icons.public_outlined,
          onTap: () => context.push('/play/area-packs'),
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

/// Tab 2: Live Map backed by GoogleMap with Jet Lag cartographic style.
class MobileMapPlaceholderView extends StatelessWidget {
  const MobileMapPlaceholderView({super.key});

  @override
  Widget build(BuildContext context) {
    return const GameMapWidget(
      showHeader: true,
      showEtaPlaceholder: true,
      statusBadgeText: 'STREET VIEW DISABLED • BASE STYLE',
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
