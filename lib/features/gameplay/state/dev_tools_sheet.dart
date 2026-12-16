import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/design_tokens.dart';
import '../../../core/models/game_session.dart';
import '../../../core/models/round_state.dart';

/// Host-only Developer Test Mode controls drawer (`isDevMode == true`).
/// Never shown to Seekers or in non-dev games.
Future<void> showDevToolsSheet(
  BuildContext context, {
  required GameSession session,
  required RoundState round,
  required bool previewAsSeeker,
  required bool isHostActuallyHider,
  required VoidCallback onTogglePreviewAsSeeker,
  required void Function(String targetUid) onSwapServerHider,
  required void Function(RoundPhase targetPhase, {int? devDurationSec})
  onJumpPhase,
  required VoidCallback onExpireTimer,
  required VoidCallback onClearZone,
  required VoidCallback onResetRound,
  VoidCallback? onSimulateHiderGps,
  VoidCallback? onSimulateSeekerGps,
  VoidCallback? onSimulateSeekerTransitInZone,
  VoidCallback? onSimulateSeekerWalkInZone,
  VoidCallback? onSendTestPush,
  int tricksterCharges = 0,
  VoidCallback? onToggleTrickster,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: JetLagColors.trayOffWhite,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (sheetCtx) => SafeArea(
      top: false,
      left: false,
      right: false,
      bottom: true,
      child: _DevToolsSheetBody(
        session: session,
        round: round,
        previewAsSeeker: previewAsSeeker,
        isHostActuallyHider: isHostActuallyHider,
        onTogglePreviewAsSeeker: () {
          Navigator.of(sheetCtx).pop();
          onTogglePreviewAsSeeker();
        },
        onSwapServerHider: (uid) {
          Navigator.of(sheetCtx).pop();
          onSwapServerHider(uid);
        },
        onJumpPhase: (phase, {devDurationSec}) {
          Navigator.of(sheetCtx).pop();
          onJumpPhase(phase, devDurationSec: devDurationSec);
        },
        onExpireTimer: () {
          Navigator.of(sheetCtx).pop();
          onExpireTimer();
        },
        onClearZone: () {
          Navigator.of(sheetCtx).pop();
          onClearZone();
        },
        onResetRound: () {
          Navigator.of(sheetCtx).pop();
          onResetRound();
        },
        onSimulateHiderGps: onSimulateHiderGps == null
            ? null
            : () {
                Navigator.of(sheetCtx).pop();
                onSimulateHiderGps();
              },
        onSimulateSeekerGps: onSimulateSeekerGps == null
            ? null
            : () {
                Navigator.of(sheetCtx).pop();
                onSimulateSeekerGps();
              },
        onSimulateSeekerTransitInZone: onSimulateSeekerTransitInZone == null
            ? null
            : () {
                Navigator.of(sheetCtx).pop();
                onSimulateSeekerTransitInZone();
              },
        onSimulateSeekerWalkInZone: onSimulateSeekerWalkInZone == null
            ? null
            : () {
                Navigator.of(sheetCtx).pop();
                onSimulateSeekerWalkInZone();
              },
        onSendTestPush: onSendTestPush == null
            ? null
            : () {
                Navigator.of(sheetCtx).pop();
                onSendTestPush();
              },
        tricksterCharges: tricksterCharges,
        onToggleTrickster: onToggleTrickster == null
            ? null
            : () {
                Navigator.of(sheetCtx).pop();
                onToggleTrickster();
              },
      ),
    ),
  );
}

class _DevToolsSheetBody extends StatelessWidget {
  const _DevToolsSheetBody({
    required this.session,
    required this.round,
    required this.previewAsSeeker,
    required this.isHostActuallyHider,
    required this.onTogglePreviewAsSeeker,
    required this.onSwapServerHider,
    required this.onJumpPhase,
    required this.onExpireTimer,
    required this.onClearZone,
    required this.onResetRound,
    this.onSimulateHiderGps,
    this.onSimulateSeekerGps,
    this.onSimulateSeekerTransitInZone,
    this.onSimulateSeekerWalkInZone,
    this.onSendTestPush,
    this.tricksterCharges = 0,
    this.onToggleTrickster,
  });

  final GameSession session;
  final RoundState round;
  final bool previewAsSeeker;
  final bool isHostActuallyHider;
  final VoidCallback onTogglePreviewAsSeeker;
  final void Function(String targetUid) onSwapServerHider;
  final void Function(RoundPhase targetPhase, {int? devDurationSec})
  onJumpPhase;
  final VoidCallback onExpireTimer;
  final VoidCallback onClearZone;
  final VoidCallback onResetRound;
  final VoidCallback? onSimulateHiderGps;
  final VoidCallback? onSimulateSeekerGps;
  final VoidCallback? onSimulateSeekerTransitInZone;
  final VoidCallback? onSimulateSeekerWalkInZone;
  final VoidCallback? onSendTestPush;
  final int tricksterCharges;
  final VoidCallback? onToggleTrickster;

  static const _orderedPhases = RoundPhase.values;

  @override
  Widget build(BuildContext context) {
    final currentIdx = _orderedPhases.indexOf(round.phase);
    final prevPhase = currentIdx > 0 ? _orderedPhases[currentIdx - 1] : null;
    final nextPhase = currentIdx < _orderedPhases.length - 1
        ? _orderedPhases[currentIdx + 1]
        : null;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: JetLagColors.expansionPurple,
                  borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                ),
                child: Text(
                  'HOST DEV TOOLS',
                  style: GoogleFonts.montserrat(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: JetLagColors.cardPureWhite,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Room ${session.roomCode} • ${round.phase.label}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'STEP REWIND & JUMP',
            style: GoogleFonts.montserrat(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
              color: JetLagColors.midnightNavy,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: prevPhase == null
                      ? null
                      : () => onJumpPhase(prevPhase),
                  icon: const Icon(Icons.arrow_back, size: 16),
                  label: Text(
                    prevPhase == null
                        ? 'At Step 1'
                        : 'Back: ${prevPhase.label}',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: nextPhase == null
                      ? null
                      : () => onJumpPhase(nextPhase),
                  icon: const Icon(Icons.arrow_forward, size: 16),
                  label: Text(
                    nextPhase == null
                        ? 'At Found'
                        : 'Next: ${nextPhase.label}',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < _orderedPhases.length; i++)
                ChoiceChip(
                  label: Text('${i + 1} ${_orderedPhases[i].label}'),
                  selected: round.phase == _orderedPhases[i],
                  onSelected: (_) => onJumpPhase(_orderedPhases[i]),
                ),
            ],
          ),
          const Divider(height: 22),
          Text(
            'ROLE SWITCHING & SEEKER PREVIEW',
            style: GoogleFonts.montserrat(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
              color: JetLagColors.midnightNavy,
            ),
          ),
          const SizedBox(height: 6),
          if (isHostActuallyHider)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: SwitchListTile(
                dense: true,
                value: previewAsSeeker,
                onChanged: (_) => onTogglePreviewAsSeeker(),
                title: const Text('Preview as Seeker (Local Only)'),
                subtitle: const Text(
                  'Flips your screen to Seeker view without changing Firestore.',
                ),
              ),
            ),
          Text(
            'Assign Server Hider (updates Pixel + Tablet live):',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final p in session.players)
                ChoiceChip(
                  label: Text('${p.displayName} (${p.role.label})'),
                  selected: p.uid == session.currentHiderUid,
                  onSelected: (_) => onSwapServerHider(p.uid),
                ),
            ],
          ),
          const Divider(height: 22),
          Text(
            'TIMER & ZONE SHORTCUTS',
            style: GoogleFonts.montserrat(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
              color: JetLagColors.midnightNavy,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                avatar: const Icon(Icons.timer_outlined, size: 15),
                label: const Text('Start 1m Hide'),
                onPressed: () =>
                    onJumpPhase(RoundPhase.hiding, devDurationSec: 60),
              ),
              ActionChip(
                avatar: const Icon(Icons.fast_forward, size: 15),
                label: const Text('Expire Timer Now'),
                onPressed: (round.phase == RoundPhase.prep ||
                        round.phase == RoundPhase.hiding)
                    ? onExpireTimer
                    : null,
              ),
              ActionChip(
                avatar: const Icon(Icons.layers_clear_outlined, size: 15),
                label: const Text('Clear Hiding Zone'),
                onPressed: round.hidingZoneLocked ? onClearZone : null,
              ),
              ActionChip(
                avatar: const Icon(Icons.restart_alt, size: 15),
                label: const Text('Reset Round to Prep'),
                onPressed: onResetRound,
              ),
              if (onSimulateHiderGps != null)
                ActionChip(
                  avatar: const Icon(Icons.person_pin_circle, size: 15),
                  label: const Text('Simulate Hider GPS'),
                  onPressed: onSimulateHiderGps,
                ),
              if (onSimulateSeekerGps != null)
                ActionChip(
                  avatar: const Icon(Icons.directions_run, size: 15),
                  label: const Text('Simulate Seeker GPS'),
                  onPressed: onSimulateSeekerGps,
                ),
              if (onSimulateSeekerTransitInZone != null)
                ActionChip(
                  avatar: const Icon(Icons.train, size: 15),
                  label: const Text('Sim Seeker: Transit (70 km/h)'),
                  onPressed: round.hidingZoneLocked
                      ? onSimulateSeekerTransitInZone
                      : null,
                ),
              if (onSimulateSeekerWalkInZone != null)
                ActionChip(
                  avatar: const Icon(Icons.directions_walk, size: 15),
                  label: const Text('Sim Seeker: Walk in Zone'),
                  onPressed: round.hidingZoneLocked
                      ? onSimulateSeekerWalkInZone
                      : null,
                ),
              if (onSendTestPush != null)
                ActionChip(
                  avatar: const Icon(Icons.notifications_active, size: 15),
                  label: const Text('Test Push (5s Delay)'),
                  onPressed: onSendTestPush,
                ),
              if (onToggleTrickster != null)
                ActionChip(
                  avatar: const Icon(Icons.theater_comedy_outlined, size: 15),
                  label: Text(
                    tricksterCharges > 0
                        ? 'Trickster Guard: ON ($tricksterCharges)'
                        : 'Trickster Guard: OFF',
                  ),
                  onPressed: onToggleTrickster,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
