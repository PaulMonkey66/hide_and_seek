import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/design_tokens.dart';
import '../../../core/models/game_session.dart';
import '../../../core/models/round_state.dart';

/// Live 5-Step Round Workflow, Pause / Rest & Hiding Zone Lock-In controls card.
class RoundHudBar extends StatelessWidget {
  const RoundHudBar({
    super.key,
    required this.session,
    required this.round,
    required this.hiderPrivate,
    required this.clockSnapshot,
    required this.myRole,
    required this.isHost,
    required this.isBusy,
    required this.hasStationsLoaded,
    this.onPickStartStation,
    this.onStartHiding,
    this.onPickHidingZone,
    this.onZoomToHidingZone,
    this.onBeginSeeking,
    this.onTogglePause,
    this.onTriggerEndgame,
    this.onMarkFound,
    this.onDevJumpPhase,
  });

  final GameSession session;
  final RoundState round;
  final HiderPrivateState? hiderPrivate;
  final RoundClockSnapshot clockSnapshot;
  final PlayerRole myRole;
  final bool isHost;
  final bool isBusy;
  final bool hasStationsLoaded;

  final VoidCallback? onPickStartStation;
  final void Function(int? devDurationSec)? onStartHiding;
  final VoidCallback? onPickHidingZone;
  final VoidCallback? onZoomToHidingZone;
  final VoidCallback? onBeginSeeking;
  final VoidCallback? onTogglePause;
  final VoidCallback? onTriggerEndgame;
  final VoidCallback? onMarkFound;
  final void Function(RoundPhase targetPhase)? onDevJumpPhase;

  bool get _isHider => myRole == PlayerRole.hider;
  bool get _canControlStart => isHost || _isHider;

  int get _stepIndex {
    switch (round.phase) {
      case RoundPhase.prep:
        return 1;
      case RoundPhase.hiding:
        return 2;
      case RoundPhase.seeking:
        return 3;
      case RoundPhase.endgame:
        return 4;
      case RoundPhase.found:
        return 5;
    }
  }

  Color _phaseColor() {
    if (clockSnapshot.isPaused) return JetLagColors.warmMarigold;
    switch (round.phase) {
      case RoundPhase.prep:
        return JetLagColors.photosSkyBlue;
      case RoundPhase.hiding:
        return JetLagColors.radarOrange;
      case RoundPhase.seeking:
        return JetLagColors.measuringGreen;
      case RoundPhase.endgame:
        return JetLagColors.signalRed;
      case RoundPhase.found:
        return JetLagColors.midnightNavy;
    }
  }

  String _scaleHideMinutesLabel() {
    switch (session.scale.wireValue) {
      case 'medium':
        return '60m';
      case 'large':
        return '180m';
      case 'small':
      default:
        return '30m';
    }
  }

  String _roleGuidanceText() {
    switch (round.phase) {
      case RoundPhase.prep:
        return _isHider
            ? 'Step 1 (Prep): Agree on your Starting Hub, then start the Hiding Period to head out.'
            : 'Step 1 (Prep): Meet at the Starting Hub while Host/Hider starts the Hiding Period.';
      case RoundPhase.hiding:
        if (_isHider) {
          return round.hidingZoneLocked
              ? 'Step 2 (Hiding): Private ${round.formattedZoneRadius} zone locked. Head inside before Seeking starts.'
              : 'Step 2 (Hiding): Travel on transit & tap Lock Hiding Zone before the countdown hits 00:00:00.';
        }
        return round.hidingZoneLocked
            ? 'Step 2 (Hiding): Hider locked their private stop. Wait for the countdown to start Seeking.'
            : 'Step 2 (Hiding): Stay put while the Hider rides transit to pick a station.';
      case RoundPhase.seeking:
        return _isHider
            ? 'Step 3 (Seeking): Seekers are hunting. Stay inside your ${round.formattedZoneRadius} circle! (Q&A + Deck arrive in Steps 14–17.)'
            : 'Step 3 (Seeking): Ride transit to narrow down the Hider\'s station. (Q&A + Cutdown arrive in Steps 14–16.)';
      case RoundPhase.endgame:
        return _isHider
            ? 'Step 4 (ENDGAME ACTIVE): Seekers reached your zone. Stay put in your hiding spot until tagged!'
            : 'Step 4 (ENDGAME ACTIVE): Search on foot inside the station zone until you spot the Hider.';
      case RoundPhase.found:
        return 'Step 5 (Found): Hiding clock locked at ${clockSnapshot.formattedClock}. Multi-round rotation arrives in Step 19.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final phaseColor = _phaseColor();
    final isPaused = clockSnapshot.isPaused;
    final hasLockedZone = _isHider && (hiderPrivate?.hasZone ?? false);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: phaseColor,
                    borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                  ),
                  child: Text(
                    isPaused
                        ? 'PAUSED • ${round.phase.badgeLabel}'
                        : round.phase.label.toUpperCase(),
                    style: GoogleFonts.montserrat(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                      color: isPaused
                          ? JetLagColors.midnightNavy
                          : JetLagColors.cardPureWhite,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    clockSnapshot.isCountdown
                        ? 'COUNTDOWN ON MAP'
                        : 'HIDING CLOCK ON MAP',
                    style: GoogleFonts.montserrat(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                      color: JetLagColors.midnightNavy.withValues(alpha: 0.68),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: JetLagColors.trayOffWhite,
                    borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                    border: Border.all(
                      color: JetLagColors.midnightNavy.withValues(alpha: 0.16),
                    ),
                  ),
                  child: Text(
                    'STEP $_stepIndex/5',
                    style: GoogleFonts.montserrat(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: JetLagColors.midnightNavy,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _PhaseStepperStrip(
              activeStep: _stepIndex,
              onStepTap: isBusy ? null : onDevJumpPhase,
            ),
            const SizedBox(height: 8),
            Text(
              _roleGuidanceText(),
              style: TextStyle(
                fontSize: 12,
                height: 1.3,
                fontWeight: FontWeight.w600,
                color: round.phase == RoundPhase.endgame
                    ? JetLagColors.signalRed
                    : JetLagColors.midnightNavy,
              ),
            ),
            if (isPaused || clockSnapshot.totalPausedSec > 0) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: isPaused
                      ? JetLagColors.warmMarigold.withValues(alpha: 0.25)
                      : JetLagColors.trayOffWhite,
                  borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                  border: Border.all(
                    color: isPaused
                        ? JetLagColors.warmMarigold
                        : JetLagColors.midnightNavy.withValues(alpha: 0.14),
                  ),
                ),
                child: Text(
                  isPaused
                      ? 'Rest / Pause active (${formatBroadcastClock(Duration(seconds: clockSnapshot.totalPausedSec))} total paused). Map clock is frozen for all players.'
                      : 'Cumulative rest / pause time: ${formatBroadcastClock(Duration(seconds: clockSnapshot.totalPausedSec))}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: JetLagColors.midnightNavy,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            if (round.phase == RoundPhase.prep) ...[
              Text(
                round.startStationName != null &&
                        round.startStationName!.isNotEmpty
                    ? 'Starting Hub: ${round.startStationName}'
                    : 'Starting Hub: Not picked (optional)',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: JetLagColors.midnightNavy,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (_canControlStart)
                    OutlinedButton.icon(
                      onPressed: isBusy || !hasStationsLoaded
                          ? null
                          : onPickStartStation,
                      icon: const Icon(Icons.place_outlined, size: 17),
                      label: Text(
                        round.startStationName == null
                            ? 'Set Start Hub'
                            : 'Change Hub',
                      ),
                    ),
                  if (_canControlStart)
                    FilledButton.icon(
                      onPressed: isBusy ? null : () => onStartHiding?.call(null),
                      style: FilledButton.styleFrom(
                        backgroundColor: JetLagColors.signalRed,
                        foregroundColor: JetLagColors.cardPureWhite,
                      ),
                      icon: const Icon(Icons.play_arrow, size: 18),
                      label: Text('Start Hiding (${_scaleHideMinutesLabel()})'),
                    ),
                  if (_canControlStart)
                    ActionChip(
                      avatar: const Icon(Icons.timer_outlined, size: 15),
                      label: const Text('Quick Test: 1m Hide'),
                      onPressed: isBusy ? null : () => onStartHiding?.call(60),
                    ),
                ],
              ),
            ] else if (round.phase == RoundPhase.hiding) ...[
              if (_isHider) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: round.hidingZoneLocked
                        ? JetLagColors.measuringGreen.withValues(alpha: 0.12)
                        : JetLagColors.signalRed.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                    border: Border.all(
                      color: round.hidingZoneLocked
                          ? JetLagColors.measuringGreen
                          : JetLagColors.signalRed,
                    ),
                  ),
                  child: Text(
                    round.hidingZoneLocked &&
                            hiderPrivate?.chosenStationName != null
                        ? 'LOCKED ZONE: ${hiderPrivate!.chosenStationName} (${round.formattedZoneRadius})'
                        : round.hidingZoneLocked
                            ? 'Zone Locked (${round.formattedZoneRadius}) — syncing center...'
                            : 'No Hiding Zone locked yet (${round.formattedZoneRadius} circle on your map only).',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: JetLagColors.midnightNavy,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: isBusy || !hasStationsLoaded
                          ? null
                          : onPickHidingZone,
                      style: FilledButton.styleFrom(
                        backgroundColor: JetLagColors.midnightNavy,
                        foregroundColor: JetLagColors.cardPureWhite,
                      ),
                      icon: const Icon(Icons.my_location, size: 17),
                      label: Text(
                        round.hidingZoneLocked
                            ? 'Change Zone'
                            : 'Lock Hiding Zone',
                      ),
                    ),
                    if (hasLockedZone)
                      OutlinedButton.icon(
                        onPressed: onZoomToHidingZone,
                        icon: const Icon(Icons.zoom_in, size: 17),
                        label: const Text('Zoom to Zone'),
                      ),
                    if (round.hidingZoneLocked || clockSnapshot.isExpired)
                      FilledButton.icon(
                        onPressed: isBusy ? null : onBeginSeeking,
                        style: FilledButton.styleFrom(
                          backgroundColor: JetLagColors.measuringGreen,
                          foregroundColor: JetLagColors.cardPureWhite,
                        ),
                        icon: const Icon(Icons.directions_run, size: 17),
                        label: const Text('End Hiding → Start Seeking'),
                      ),
                  ],
                ),
              ] else ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: JetLagColors.trayOffWhite,
                    borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                    border: Border.all(
                      color: JetLagColors.midnightNavy.withValues(alpha: 0.15),
                    ),
                  ),
                  child: Text(
                    round.hidingZoneLocked
                        ? 'Hiding Zone Locked (private to Hider).'
                        : 'Hider is travelling to a station...',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: JetLagColors.midnightNavy,
                    ),
                  ),
                ),
                if (clockSnapshot.isExpired) ...[
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: isBusy ? null : onBeginSeeking,
                    style: FilledButton.styleFrom(
                      backgroundColor: JetLagColors.measuringGreen,
                      foregroundColor: JetLagColors.cardPureWhite,
                    ),
                    icon: const Icon(Icons.search, size: 17),
                    label: const Text('Begin Seeking'),
                  ),
                ],
              ],
            ] else if (round.phase == RoundPhase.seeking ||
                round.phase == RoundPhase.endgame) ...[
              if (_isHider && hiderPrivate?.chosenStationName != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Private Zone: ${hiderPrivate!.chosenStationName} (${round.formattedZoneRadius})',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: round.phase == RoundPhase.endgame
                          ? JetLagColors.signalRed
                          : JetLagColors.measuringGreen,
                    ),
                  ),
                ),
              if (_isHider && round.phase == RoundPhase.endgame)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: JetLagColors.signalRed.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                    border: Border.all(
                      color: JetLagColors.signalRed,
                      width: 1.4,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ENDGAME ACTIVE (Private to Hider)',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: JetLagColors.signalRed,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${hiderPrivate?.endgameTriggerSource == 'auto_gps' ? 'Auto GPS (Seekers off-transit in zone)' : 'Manual override'} — Seekers see no Endgame alert.',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: JetLagColors.midnightNavy,
                        ),
                      ),
                    ],
                  ),
                ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (hasLockedZone)
                    OutlinedButton.icon(
                      onPressed: onZoomToHidingZone,
                      icon: const Icon(Icons.zoom_in, size: 17),
                      label: const Text('Zoom to Zone'),
                    ),
                  if (round.phase == RoundPhase.seeking && _isHider)
                    OutlinedButton.icon(
                      onPressed: isBusy ? null : onTriggerEndgame,
                      icon: const Icon(Icons.center_focus_strong, size: 16),
                      label: const Text('Seekers Entered Zone (Start Endgame)'),
                    ),
                  FilledButton.icon(
                    onPressed: isBusy ? null : onMarkFound,
                    style: FilledButton.styleFrom(
                      backgroundColor: JetLagColors.signalRed,
                      foregroundColor: JetLagColors.cardPureWhite,
                    ),
                    icon: const Icon(Icons.check_circle_outline, size: 17),
                    label: const Text('Mark Found (Step 19 Preview)'),
                  ),
                ],
              ),
            ] else if (round.phase == RoundPhase.found) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: JetLagColors.measuringGreen.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                  border: Border.all(color: JetLagColors.measuringGreen),
                ),
                child: Text(
                  'Hider Found! Final Raw Hiding Time: ${clockSnapshot.formattedClock}.',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: JetLagColors.midnightNavy,
                  ),
                ),
              ),
            ],
            if (round.phase != RoundPhase.found) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: isBusy ? null : onTogglePause,
                icon: Icon(
                  isPaused ? Icons.play_arrow : Icons.pause,
                  size: 17,
                ),
                label: Text(isPaused ? 'Resume Round' : 'Pause / Rest'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PhaseStepperStrip extends StatelessWidget {
  const _PhaseStepperStrip({required this.activeStep, this.onStepTap});

  final int activeStep;
  final void Function(RoundPhase phase)? onStepTap;

  static const _labels = <String>[
    '1 Prep',
    '2 Hide',
    '3 Seek',
    '4 Endgame',
    '5 Found',
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < _labels.length; i++) ...[
          Expanded(
            child: InkWell(
              onTap: onStepTap == null
                  ? null
                  : () => onStepTap!(RoundPhase.values[i]),
              borderRadius: BorderRadius.circular(3),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 4),
                decoration: BoxDecoration(
                  color: (i + 1) == activeStep
                      ? JetLagColors.midnightNavy
                      : (i + 1) < activeStep
                      ? JetLagColors.measuringGreen.withValues(alpha: 0.16)
                      : JetLagColors.trayOffWhite,
                  borderRadius: BorderRadius.circular(3),
                  border: Border.all(
                    color: (i + 1) == activeStep
                        ? JetLagColors.midnightNavy
                        : JetLagColors.midnightNavy.withValues(alpha: 0.12),
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  _labels[i],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.montserrat(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w800,
                    color: (i + 1) == activeStep
                        ? JetLagColors.cardPureWhite
                        : JetLagColors.midnightNavy.withValues(
                            alpha: (i + 1) < activeStep ? 0.9 : 0.55,
                          ),
                  ),
                ),
              ),
            ),
          ),
          if (i < _labels.length - 1) const SizedBox(width: 4),
        ],
      ],
    );
  }
}
