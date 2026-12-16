import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../app/design_tokens.dart';
import '../../core/models/game_session.dart';
import '../../core/models/round_state.dart';
import '../../core/models/transit_data.dart';
import '../../core/widgets/jetlag_hud/broadcast_timer_card.dart';
import '../../core/widgets/jetlag_hud/placeholder_card.dart';
import '../area_packs/region_repository.dart';
import '../auth/auth_provider.dart';
import '../gameplay/map/game_map_widget.dart';
import '../gameplay/map/gtfs_repository.dart';
import '../gameplay/map/hiding_zone_picker_sheet.dart';
import '../gameplay/map/map_dot_icons.dart';
import '../gameplay/map/station_viewport_filter.dart';
import '../gameplay/state/dev_tools_sheet.dart';
import '../gameplay/state/round_hud_bar.dart';
import '../gameplay/state/round_state_provider.dart';
import '../gameplay/transit/stop_details_sheet.dart';
import 'game_repository.dart';

/// Live Active Game Screen wired to Step 11's Round State Machine,
/// Server-Anchored Broadcast Timers, Pause/Rest & Private Hiding Zone Lock-In.
class ActiveGameShellScreen extends ConsumerStatefulWidget {
  const ActiveGameShellScreen({super.key, required this.gameId});

  final String gameId;

  @override
  ConsumerState<ActiveGameShellScreen> createState() =>
      _ActiveGameShellScreenState();
}

class _ActiveGameShellScreenState extends ConsumerState<ActiveGameShellScreen> {
  double _cameraZoom = kMetroVancouverDefaultZoom;
  LatLngBounds? _visibleRegion;
  bool _actionBusy = false;
  bool _autoLockInFlight = false;
  String? _autoLockedRoundId;
  bool _devPreviewAsSeeker = false;

  LatLng? _focusTarget;
  double _focusZoom = 14.4;
  int _focusNonce = 0;
  RoundPhase? _lastObservedPhase;
  String? _lastFocusedZoneKey;

  String _readableError(Object e) {
    if (e is FirebaseFunctionsException) {
      return e.message ?? e.code;
    }
    return e.toString();
  }

  Future<void> _runRoundAction(Future<void> Function() action) async {
    if (_actionBusy) return;
    setState(() => _actionBusy = true);
    try {
      await action();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Round update failed: ${_readableError(e)}')),
      );
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  void _panMapTo(LatLng target, {double zoom = 14.4}) {
    setState(() {
      _focusTarget = target;
      _focusZoom = zoom;
      _focusNonce++;
    });
  }

  Future<TransitHub?> _resolveFallbackStation(
    List<TransitHub> activeStations,
    LatLngBounds? bounds,
  ) async {
    if (activeStations.isEmpty) return null;
    LatLng? anchor;
    try {
      final pos = await Geolocator.getLastKnownPosition();
      if (pos != null) {
        anchor = LatLng(pos.latitude, pos.longitude);
      }
    } catch (_) {
      // Fall back to area pack center below.
    }
    anchor ??= bounds != null
        ? LatLng(
            (bounds.southwest.latitude + bounds.northeast.latitude) / 2.0,
            (bounds.southwest.longitude + bounds.northeast.longitude) / 2.0,
          )
        : activeStations.first.latLng;
    return findNearestStation(anchor, activeStations);
  }

  void _maybeAutoLockOnExpiry({
    required GameSession session,
    required RoundState round,
    required RoundClockSnapshot clockSnapshot,
    required bool isHider,
    required List<TransitHub> activeStations,
    required LatLngBounds? bounds,
  }) {
    if (!isHider) return;
    if (round.phase != RoundPhase.hiding) return;
    if (round.isPaused || !clockSnapshot.isExpired) return;
    if (_autoLockInFlight || _autoLockedRoundId == round.roundId) return;
    if (activeStations.isEmpty && !round.hidingZoneLocked) return;

    _autoLockInFlight = true;
    _autoLockedRoundId = round.roundId;

    Future<void>(() async {
      try {
        final repo = ref.read(roundRepositoryProvider);
        TransitHub? fallback;
        if (!round.hidingZoneLocked) {
          fallback = await _resolveFallbackStation(activeStations, bounds);
          if (fallback == null) return;
        }
        await repo.beginSeeking(
          gameId: session.gameId,
          fallbackStation: fallback,
        );
      } catch (_) {
        _autoLockedRoundId = null;
      } finally {
        _autoLockInFlight = false;
      }
    });
  }

  Future<void> _confirmAbandonGame(GameSession session) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('End / Abandon Game Early?'),
        content: const Text(
          'This ends the live round for all players and stops TransLink polling. Completed scores remain saved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: JetLagColors.signalRed,
              foregroundColor: JetLagColors.cardPureWhite,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Abandon Game'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runRoundAction(() async {
      await ref.read(roundRepositoryProvider).abandonGame(gameId: session.gameId);
      if (mounted) context.go('/play/home');
    });
  }

  @override
  Widget build(BuildContext context) {
    final sessionAsync = ref.watch(gameSessionProvider(widget.gameId));
    final currentUid = ref.watch(
      authControllerProvider.select((s) => s.profile?.uid ?? ''),
    );
    final region = ref.watch(lowerMainlandRegionProvider).valueOrNull;
    final gtfs = ref.watch(lowerMainlandGtfsProvider).valueOrNull;
    final dotIcons =
        ref.watch(mapDotIconsProvider).valueOrNull ?? MapDotIconSet.fallback();
    final serverOffsetMs =
        ref.watch(serverClockOffsetProvider).valueOrNull ?? 0;
    final localNowMs =
        ref.watch(clockTickEpochMsProvider).valueOrNull ??
        DateTime.now().millisecondsSinceEpoch;
    final serverNowMs = localNowMs + serverOffsetMs;

    return sessionAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (err, _) =>
          Scaffold(body: Center(child: Text('Error loading game: $err'))),
      data: (session) {
        if (session == null || session.status == GameStatus.abandoned) {
          return Scaffold(
            appBar: AppBar(title: const Text('Active Game')),
            body: Center(
              child: FilledButton(
                onPressed: () => context.go('/play/home'),
                child: const Text('Return to Home'),
              ),
            ),
          );
        }

        final areaPack = ref
            .watch(
              areaPackSnapshotProvider(session.snapshotPaths.areaPackPath),
            )
            .valueOrNull;
        final myRole = session.roleFor(currentUid) ?? PlayerRole.seeker;
        final isActuallyHider = myRole == PlayerRole.hider;
        final isHost = session.isHost(currentUid);
        final isDevHost = session.isDevMode && isHost;
        final previewAsSeeker =
            _devPreviewAsSeeker && isDevHost && isActuallyHider;
        final effectiveRole = previewAsSeeker ? PlayerRole.seeker : myRole;
        final isHider = effectiveRole == PlayerRole.hider;
        final roundId = session.effectiveRoundId;

        final round = ref
            .watch(roundStateProvider((gameId: session.gameId, roundId: roundId)))
            .valueOrNull;
        final hiderPrivate = isActuallyHider && round != null
            ? ref
                  .watch(
                    hiderPrivateStateProvider((
                      gameId: session.gameId,
                      roundId: roundId,
                      isHider: true,
                    )),
                  )
                  .valueOrNull
            : null;

        final initialBounds =
            areaPack?.cachedBounds?.toLatLngBounds() ??
            session.areaPackSummary.bounds?.toLatLngBounds();

        final activeStations = (areaPack != null && region != null && gtfs != null)
            ? areaPack.resolveActiveStations(region, gtfs)
            : const <TransitHub>[];

        var overlays = const AreaPackMapOverlays(
          polygons: <Polygon>{},
          polylines: <Polyline>{},
          markers: <Marker>{},
          renderedStationCount: 0,
        );
        if (areaPack != null && region != null) {
          overlays = buildAreaPackMapOverlays(
            pack: areaPack,
            region: region,
            gtfs: gtfs,
            activeStations: activeStations,
            zoom: _cameraZoom,
            visibleRegion: _visibleRegion,
            dotIcons: dotIcons,
            onHubTap: (hub) => showStopDetailsSheet(context, hub),
          );
        }

        final effectiveRound =
            round ??
            RoundState(
              roundId: roundId,
              roundNumber: session.roundNumber,
              hiderUid: session.currentHiderUid,
              seekerUids: session.seekers.map((p) => p.uid).toList(),
              phase: RoundPhase.fromWire(session.phase),
              scale: session.scale,
              unitSystem: session.unitSystem,
              zoneRadiusMeters: defaultZoneRadiusMeters(
                session.scale,
                session.unitSystem,
              ),
              timers: RoundTimers(
                prepStartedAtEpochMs:
                    session.roundStartedAtEpochMs ?? serverNowMs,
                prepEndsAtEpochMs:
                    (session.roundStartedAtEpochMs ?? serverNowMs) + 600000,
              ),
            );

        // Shared Starting Hub marker during Prep / Hiding when selected.
        final extraMarkers = <Marker>{...overlays.markers};
        if (effectiveRound.startStationId != null &&
            (effectiveRound.phase == RoundPhase.prep ||
                effectiveRound.phase == RoundPhase.hiding)) {
          for (final hub in activeStations) {
            if (hub.hubId == effectiveRound.startStationId) {
              extraMarkers.add(
                Marker(
                  markerId: const MarkerId('start_hub_marker'),
                  position: hub.latLng,
                  icon: BitmapDescriptor.defaultMarkerWithHue(
                    BitmapDescriptor.hueAzure,
                  ),
                  infoWindow: InfoWindow(
                    title: 'Starting Hub: ${hub.name}',
                    snippet: 'Shared team starting transit stop',
                  ),
                ),
              );
              break;
            }
          }
        }

        // Hiding Zone Circle drawn STRICTLY ONLY when showing Hider view.
        final extraCircles = <Circle>{};
        if (isHider && hiderPrivate != null && hiderPrivate.hasZone) {
          final center = hiderPrivate.zoneCenter!;
          final inEndgame = effectiveRound.phase == RoundPhase.endgame;
          extraCircles.add(
            Circle(
              circleId: const CircleId('hider_zone_circle'),
              center: center,
              radius: hiderPrivate.zoneRadiusMeters.toDouble(),
              fillColor: inEndgame
                  ? JetLagColors.menuBannerRed.withValues(alpha: 0.28)
                  : JetLagColors.signalRed.withValues(alpha: 0.16),
              strokeColor: inEndgame
                  ? JetLagColors.menuBannerRed
                  : JetLagColors.signalRed,
              strokeWidth: inEndgame ? 5 : 3,
              zIndex: 5,
            ),
          );
          extraMarkers.add(
            Marker(
              markerId: const MarkerId('hider_zone_center'),
              position: center,
              icon: BitmapDescriptor.defaultMarkerWithHue(
                BitmapDescriptor.hueRed,
              ),
              infoWindow: InfoWindow(
                title: 'Hiding Zone: ${hiderPrivate.chosenStationName ?? "Locked"}',
                snippet: '${effectiveRound.formattedZoneRadius} private radius',
              ),
            ),
          );

          final zoneKey =
              '${hiderPrivate.chosenStationId}_${hiderPrivate.lockedAtEpochMs ?? 0}';
          final enteredEndgame =
              _lastObservedPhase != RoundPhase.endgame &&
              effectiveRound.phase == RoundPhase.endgame;
          if (_lastFocusedZoneKey != zoneKey || enteredEndgame) {
            _lastFocusedZoneKey = zoneKey;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              _panMapTo(
                center,
                zoom: hiderPrivate.zoneRadiusMeters >= 900 ? 13.4 : 14.4,
              );
            });
          }
        }
        _lastObservedPhase = effectiveRound.phase;

        final clockSnapshot = computeRoundClock(
          round: effectiveRound,
          serverNowEpochMs: serverNowMs,
        );
        final standings = buildBroadcastStandings(
          session: session,
          round: effectiveRound,
          liveHidingSec: clockSnapshot.liveHidingSec,
        );

        if (round != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            _maybeAutoLockOnExpiry(
              session: session,
              round: round,
              clockSnapshot: clockSnapshot,
              isHider: isActuallyHider,
              activeStations: activeStations,
              bounds: initialBounds,
            );
          });
        }

        final repo = ref.read(roundRepositoryProvider);

        return Scaffold(
          appBar: AppBar(
            title: Text(
              'Round ${session.roundNumber} • ${session.roomCode}',
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Chip(
                  backgroundColor: isHider
                      ? JetLagColors.signalRed
                      : JetLagColors.measuringGreen,
                  label: Text(
                    effectiveRole.label,
                    style: GoogleFonts.montserrat(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: JetLagColors.cardPureWhite,
                    ),
                  ),
                ),
              ),
              if (isDevHost)
                IconButton(
                  tooltip: 'Dev Tools',
                  onPressed: _actionBusy
                      ? null
                      : () => showDevToolsSheet(
                            context,
                            session: session,
                            round: effectiveRound,
                            previewAsSeeker: previewAsSeeker,
                            isHostActuallyHider: isActuallyHider,
                            onTogglePreviewAsSeeker: () => setState(
                              () => _devPreviewAsSeeker = !_devPreviewAsSeeker,
                            ),
                            onSwapServerHider: (targetUid) => _runRoundAction(
                              () async {
                                await repo.devSwapRole(
                                  gameId: session.gameId,
                                  targetUid: targetUid,
                                );
                                _lastFocusedZoneKey = null;
                                if (mounted) {
                                  setState(() => _devPreviewAsSeeker = false);
                                }
                              },
                            ),
                            onJumpPhase: (phase, {devDurationSec}) =>
                                _runRoundAction(() async {
                              await repo.devSetPhase(
                                gameId: session.gameId,
                                targetPhase: phase,
                                devDurationSec: devDurationSec,
                              );
                            }),
                            onExpireTimer: () => _runRoundAction(
                              () => repo.devExpireTimer(gameId: session.gameId),
                            ),
                            onClearZone: () => _runRoundAction(() async {
                              await repo.devClearZone(gameId: session.gameId);
                              _lastFocusedZoneKey = null;
                            }),
                            onResetRound: () => _runRoundAction(() async {
                              await repo.devResetRound(gameId: session.gameId);
                              _lastFocusedZoneKey = null;
                            }),
                          ),
                  icon: const Icon(Icons.build_circle_outlined),
                ),
              if (isHost)
                IconButton(
                  tooltip: 'End / Abandon Game Early',
                  onPressed: _actionBusy
                      ? null
                      : () => _confirmAbandonGame(session),
                  icon: const Icon(Icons.flag_outlined),
                ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                flex: 3,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: GameMapWidget(
                        showHeader: false,
                        showEtaPlaceholder: true,
                        showTransitDebugToggle: false,
                        initialBounds: initialBounds,
                        extraPolygons: overlays.polygons,
                        extraPolylines: overlays.polylines,
                        extraMarkers: extraMarkers,
                        extraCircles: extraCircles,
                        focusTarget: _focusTarget,
                        focusZoom: _focusZoom,
                        focusRequestNonce: _focusNonce,
                        zoomHintText: overlays.zoomHintText,
                        statusBadgeText:
                            '${session.areaPackSummary.name.toUpperCase()} • ${session.scale.label.toUpperCase()}',
                        onCameraViewportChanged: (zoom, bounds) {
                          setState(() {
                            _cameraZoom = zoom;
                            _visibleRegion = bounds;
                          });
                        },
                      ),
                    ),
                    if (effectiveRound.phase == RoundPhase.endgame)
                      Positioned(
                        top: 12,
                        left: 12,
                        child: IgnorePointer(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: JetLagColors.menuBannerRed,
                              borderRadius: BorderRadius.circular(
                                JetLagRadii.tileRadius,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x38000000),
                                  blurRadius: 6,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.warning_amber_rounded,
                                  size: 14,
                                  color: JetLagColors.cardPureWhite,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  isHider
                                      ? 'ENDGAME — STAY INSIDE ZONE'
                                      : 'ENDGAME — SEARCH ZONE ON FOOT',
                                  style: GoogleFonts.montserrat(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                    color: JetLagColors.cardPureWhite,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      right: 12,
                      bottom: 64,
                      child: IgnorePointer(
                        child: BroadcastTimerCard(
                          clockSnapshot: clockSnapshot,
                          standings: standings,
                          activeHiderUid: session.currentHiderUid,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 2,
                child: ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    if (previewAsSeeker)
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: JetLagColors.warmMarigold.withValues(
                            alpha: 0.25,
                          ),
                          borderRadius: BorderRadius.circular(
                            JetLagRadii.tileRadius,
                          ),
                          border: Border.all(
                            color: JetLagColors.warmMarigold,
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.visibility_outlined,
                              size: 16,
                              color: JetLagColors.midnightNavy,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'PREVIEWING AS SEEKER (Local Only)',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: JetLagColors.midnightNavy,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () =>
                                  setState(() => _devPreviewAsSeeker = false),
                              child: const Text('Exit Preview'),
                            ),
                          ],
                        ),
                      ),
                    RoundHudBar(
                      session: session,
                      round: effectiveRound,
                      hiderPrivate: hiderPrivate,
                      clockSnapshot: clockSnapshot,
                      myRole: effectiveRole,
                      isHost: isHost,
                      isBusy: _actionBusy,
                      hasStationsLoaded: activeStations.isNotEmpty,
                      onDevJumpPhase: isDevHost
                          ? (phase) => _runRoundAction(
                              () => repo.devSetPhase(
                                gameId: session.gameId,
                                targetPhase: phase,
                              ),
                            )
                          : null,
                      onPickStartStation: () async {
                        final picked = await showStationPickerSheet(
                          context,
                          stations: activeStations,
                          title: 'Pick Starting Hub',
                          subtitle:
                              'Shared starting transit stop for all Seekers & the Hider.',
                          currentStationId: effectiveRound.startStationId,
                          confirmVerb: 'Set Start Hub',
                        );
                        if (picked == null) return;
                        await _runRoundAction(() async {
                          await repo.setStartStation(
                            gameId: session.gameId,
                            station: picked,
                          );
                          _panMapTo(picked.latLng, zoom: 13.6);
                        });
                      },
                      onStartHiding: (devSec) => _runRoundAction(
                        () => repo.startHiding(
                          gameId: session.gameId,
                          devDurationSec: devSec,
                        ),
                      ),
                      onPickHidingZone: () async {
                        final picked = await showStationPickerSheet(
                          context,
                          stations: activeStations,
                          title: 'Lock Private Hiding Zone',
                          subtitle:
                              'Center stop for your ${effectiveRound.formattedZoneRadius} Hiding Zone. Hidden from Seekers.',
                          currentStationId: hiderPrivate?.chosenStationId,
                          confirmVerb: 'Lock Hiding Zone',
                        );
                        if (picked == null) return;
                        await _runRoundAction(() async {
                          await repo.lockHidingZone(
                            gameId: session.gameId,
                            station: picked,
                          );
                          ref.invalidate(
                            hiderPrivateStateProvider((
                              gameId: session.gameId,
                              roundId: roundId,
                              isHider: true,
                            )),
                          );
                          _panMapTo(
                            picked.latLng,
                            zoom: effectiveRound.zoneRadiusMeters >= 900
                                ? 13.4
                                : 14.4,
                          );
                        });
                      },
                      onZoomToHidingZone:
                          (isHider && (hiderPrivate?.hasZone ?? false))
                          ? () => _panMapTo(
                              hiderPrivate!.zoneCenter!,
                              zoom: hiderPrivate.zoneRadiusMeters >= 900
                                  ? 13.4
                                  : 14.4,
                            )
                          : null,
                      onBeginSeeking: () => _runRoundAction(() async {
                        TransitHub? fallback;
                        if (!effectiveRound.hidingZoneLocked) {
                          fallback = await _resolveFallbackStation(
                            activeStations,
                            initialBounds,
                          );
                        }
                        await repo.beginSeeking(
                          gameId: session.gameId,
                          fallbackStation: fallback,
                        );
                        if (isHider) {
                          ref.invalidate(
                            hiderPrivateStateProvider((
                              gameId: session.gameId,
                              roundId: roundId,
                              isHider: true,
                            )),
                          );
                        }
                      }),
                      onTogglePause: () => _runRoundAction(
                        () => effectiveRound.isPaused
                            ? repo.resumeRound(gameId: session.gameId)
                            : repo.pauseRound(gameId: session.gameId),
                      ),
                      onTriggerEndgame: () => _runRoundAction(
                        () => repo.triggerEndgame(gameId: session.gameId),
                      ),
                      onMarkFound: () => _runRoundAction(
                        () => repo.markFound(gameId: session.gameId),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ROUND ${session.roundNumber} ROSTER & POLICY',
                              style: GoogleFonts.montserrat(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.7,
                                color: JetLagColors.midnightNavy,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: session.players
                                  .map(
                                    (p) => Chip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text(
                                        '${p.displayName} (${p.role.label})',
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Deck: ${session.cardPackSummary.name} • '
                              'Policy: ${session.answeringPolicy.defaultMode.label}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const StepPlaceholderCard(
                      title: 'Live GPS, Q&A & Hider Deck',
                      description:
                          'Live GPS Breadcrumbs arrive in Step 12, Question Workflow in Step 14, and Digital Deck in Step 17.',
                      stepBadge: 'Next: Step 12',
                      accentColor: JetLagColors.midnightNavy,
                      icon: Icons.gps_fixed_outlined,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
