import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app/design_tokens.dart';
import '../../core/models/game_session.dart';
import '../auth/auth_provider.dart';
import '../gameplay/transit/eta_toggle_provider.dart';
import 'active_game_shell_screen.dart';
import 'game_repository.dart';

/// Live multiplayer lobby room synced in real time via Firestore `games/{gameId}`.
class LobbyRoomScreen extends ConsumerStatefulWidget {
  const LobbyRoomScreen({super.key, required this.gameId});

  final String gameId;

  @override
  ConsumerState<LobbyRoomScreen> createState() => _LobbyRoomScreenState();
}

class _LobbyRoomScreenState extends ConsumerState<LobbyRoomScreen> {
  bool _busy = false;
  String? _actionError;

  Future<void> _runAction(
    String action, {
    String? targetUid,
    List<String>? rotationOrder,
  }) async {
    setState(() {
      _busy = true;
      _actionError = null;
    });
    try {
      await ref.read(gameRepositoryProvider).updateLobby(
        gameId: widget.gameId,
        action: action,
        targetUid: targetUid,
        rotationOrder: rotationOrder,
      );
      if (mounted && (action == 'leave_game' || action == 'abandon_game')) {
        context.go('/play/home');
      }
    } catch (e) {
      if (!mounted) return;
      final msg = e is FirebaseFunctionsException
          ? (e.message ?? 'Action failed (${e.code}).')
          : e.toString().replaceFirst('Exception: ', '');
      setState(() => _actionError = msg);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _moveRotation(GameSession session, String uid, int delta) {
    final order = List<String>.from(session.rotationOrder);
    final idx = order.indexOf(uid);
    final nextIdx = idx + delta;
    if (idx < 0 || nextIdx < 0 || nextIdx >= order.length) return;
    final moved = order.removeAt(idx);
    order.insert(nextIdx, moved);
    _runAction('reorder_rotation', rotationOrder: order);
  }

  @override
  Widget build(BuildContext context) {
    final sessionAsync = ref.watch(gameSessionProvider(widget.gameId));
    final currentUid = ref.watch(
      authControllerProvider.select((s) => s.profile?.uid ?? ''),
    );

    return sessionAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (err, _) => Scaffold(
        appBar: AppBar(title: const Text('Game Lobby')),
        body: Center(child: Text('Error loading room: $err')),
      ),
      data: (session) {
        if (session == null || session.status == GameStatus.abandoned) {
          return Scaffold(
            appBar: AppBar(title: const Text('Game Lobby')),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('This lobby is closed or no longer exists.'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => context.go('/play/home'),
                    child: const Text('Back to Home'),
                  ),
                ],
              ),
            ),
          );
        }

        if (session.status == GameStatus.active ||
            session.status == GameStatus.paused) {
          return ActiveGameShellScreen(gameId: session.gameId);
        }

        final isHost = session.isHost(currentUid);
        final playersById = {for (final p in session.players) p.uid: p};
        final orderedUids = [
          for (final id in session.rotationOrder)
            if (playersById.containsKey(id)) id,
          for (final p in session.players)
            if (!session.rotationOrder.contains(p.uid)) p.uid,
        ];

        return Scaffold(
          appBar: AppBar(
            title: Text('Lobby • ${session.roomCode}'),
            actions: [
              TextButton(
                onPressed: _busy
                    ? null
                    : () => _runAction(isHost ? 'abandon_game' : 'leave_game'),
                child: Text(
                  isHost ? 'ABANDON' : 'LEAVE',
                  style: GoogleFonts.montserrat(
                    color: JetLagColors.cardPureWhite,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: JetLagColors.midnightNavy,
                  borderRadius: BorderRadius.circular(
                    JetLagRadii.hudCardRadius,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ROOM CODE',
                            style: GoogleFonts.montserrat(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.0,
                              color: JetLagColors.warmMarigold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            session.roomCode,
                            style: GoogleFonts.montserrat(
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 5,
                              color: JetLagColors.cardPureWhite,
                            ),
                          ),
                          if (session.isDevMode) ...[
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: JetLagColors.expansionPurple,
                                borderRadius: BorderRadius.circular(
                                  JetLagRadii.tileRadius,
                                ),
                              ),
                              child: Text(
                                'DEV TEST MODE • SOLO START ALLOWED',
                                style: GoogleFonts.montserrat(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                  color: JetLagColors.cardPureWhite,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: session.roomCode),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Copied room code ${session.roomCode}'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy, size: 16),
                      label: const Text('Copy'),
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
                        'SNAPSHOTTED MATCH SETTINGS',
                        style: GoogleFonts.montserrat(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                          color: JetLagColors.midnightNavy,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Area: ${session.areaPackSummary.name} '
                        '(${session.areaPackSummary.stationCount} stops)',
                      ),
                      Text(
                        'Deck: ${session.cardPackSummary.name} '
                        '(${session.cardPackSummary.totalCardCopies} cards)',
                      ),
                      Text(
                        'Scale: ${session.scale.label} • '
                        '${session.unitSystem.toUpperCase()} • Transit-Only',
                      ),
                      Text(
                        'Answering: ${session.answeringPolicy.defaultMode.label} '
                        '(${session.answeringPolicy.autoSendGraceSec}s grace • Photos Manual)',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text(
                    'PLAYERS (${session.players.length}/4)',
                    style: GoogleFonts.montserrat(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: JetLagColors.midnightNavy,
                    ),
                  ),
                  const Spacer(),
                  if (isHost && session.players.length >= 2)
                    TextButton.icon(
                      onPressed:
                          _busy ? null : () => _runAction('randomize_roles'),
                      icon: const Icon(Icons.shuffle, size: 16),
                      label: const Text('Randomize Roles'),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              for (var i = 0; i < orderedUids.length; i++)
                Builder(
                  builder: (context) {
                    final p = playersById[orderedUids[i]]!;
                    final isHider = p.role == PlayerRole.hider;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: isHider
                              ? JetLagColors.signalRed
                              : JetLagColors.measuringGreen,
                          foregroundColor: JetLagColors.cardPureWhite,
                          child: Text(p.initials),
                        ),
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(
                                p.displayName,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.montserrat(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                            if (p.uid == session.hostUid) ...[
                              const SizedBox(width: 6),
                              const Chip(
                                label: Text('HOST'),
                                visualDensity: VisualDensity.compact,
                              ),
                            ],
                          ],
                        ),
                        subtitle: Text(
                          '${p.role.label} • Hiding Order #${i + 1}',
                          style: GoogleFonts.montserrat(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isHider
                                ? JetLagColors.signalRed
                                : JetLagColors.measuringGreen,
                          ),
                        ),
                        trailing: isHost
                            ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (!isHider)
                                    TextButton(
                                      onPressed: _busy
                                          ? null
                                          : () => _runAction(
                                                'set_hider',
                                                targetUid: p.uid,
                                              ),
                                      child: const Text('Make Hider'),
                                    ),
                                  IconButton(
                                    tooltip: 'Move up',
                                    onPressed: _busy || i == 0
                                        ? null
                                        : () => _moveRotation(session, p.uid, -1),
                                    icon: const Icon(Icons.arrow_upward, size: 18),
                                  ),
                                  IconButton(
                                    tooltip: 'Move down',
                                    onPressed:
                                        _busy || i == orderedUids.length - 1
                                            ? null
                                            : () => _moveRotation(
                                                  session,
                                                  p.uid,
                                                  1,
                                                ),
                                    icon: const Icon(
                                      Icons.arrow_downward,
                                      size: 18,
                                    ),
                                  ),
                                ],
                              )
                            : null,
                      ),
                    );
                  },
                ),
              if (_actionError != null) ...[
                const SizedBox(height: 8),
                Text(
                  _actionError!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: JetLagColors.signalRed,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              if (isHost) ...[
                SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: _busy || !session.canStart
                        ? null
                        : () {
                            ref.read(etaEnabledProvider.notifier).state =
                                session.etaDefaultEnabled;
                            _runAction('start_round');
                          },
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Start Round'),
                  ),
                ),
                if (!session.canStart) ...[
                  const SizedBox(height: 6),
                  Text(
                    session.isDevMode
                        ? 'Dev mode requires 1 Hider to start.'
                        : 'Need 2–4 players (1 Hider + 1–3 Seekers) to start.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ] else
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: JetLagColors.cardPureWhite,
                    borderRadius: BorderRadius.circular(
                      JetLagRadii.hudCardRadius,
                    ),
                  ),
                  child: const Text(
                    'Waiting for the host to start Round 1...',
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
