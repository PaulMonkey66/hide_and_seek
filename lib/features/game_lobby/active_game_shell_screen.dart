import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/design_tokens.dart';
import '../../core/models/game_session.dart';
import '../../core/models/round_question.dart';
import '../../core/models/round_state.dart';
import '../../core/models/transit_data.dart';
import '../../core/services/push_notification_service.dart';
import '../../core/widgets/jetlag_hud/avatar_teardrop_pin.dart';
import '../../core/widgets/jetlag_hud/broadcast_timer_card.dart';
import '../../core/widgets/jetlag_hud/placeholder_card.dart';
import '../area_packs/region_repository.dart';
import '../auth/auth_provider.dart';
import '../gameplay/location/location_service.dart';
import '../gameplay/map/fog_of_war_layer.dart';
import '../gameplay/map/game_map_widget.dart';
import '../gameplay/map/gtfs_repository.dart';
import '../gameplay/map/hiding_zone_picker_sheet.dart';
import '../gameplay/map/map_dot_icons.dart';
import '../gameplay/map/remaining_stations_drawer.dart';
import '../gameplay/map/station_viewport_filter.dart';
import '../gameplay/map/what_if_preview_overlay.dart';
import '../gameplay/questions/hider_answer_sheet.dart';
import '../gameplay/questions/investigation_book_screen.dart';
import '../gameplay/questions/photo_vault_sheet.dart';
import '../gameplay/questions/question_repository.dart';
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

class _ActiveGameShellScreenState extends ConsumerState<ActiveGameShellScreen>
    with WidgetsBindingObserver {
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
  final AvatarTeardropPinCache _teardropPins = AvatarTeardropPinCache();
  int _simPingCounter = 0;
  bool _userStoppedGps = false;
  String? _autoStartedGameId;
  String? _checkedTimeoutQuestionId;
  String? _autoCommittedQuestionId;
  String? _requestedInitialCutdownRoundId;
  bool _showHatchOverlay = true;
  bool _showWhatIfPreview = false;
  WhatIfMode _whatIfMode = WhatIfMode.radar;
  double _whatIfRadarMeters = 2000;
  LatLng? _whatIfThermStart;
  LatLng? _whatIfThermEnd;
  Set<String> _manualStruckStationIds = <String>{};
  String? _loadedStrikeKey;
  String? _clearedEndedAlertsKey;
  bool _dockExpanded = false;

  Future<void> _loadManualStrikes(String gameId, String roundId) async {
    final key = 'manual_struck_${gameId}_$roundId';
    if (_loadedStrikeKey == key) return;
    _loadedStrikeKey = key;
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(key) ?? const <String>[];
    if (!mounted) return;
    setState(() => _manualStruckStationIds = saved.toSet());
  }

  Future<void> _toggleManualStrike(
    String gameId,
    String roundId,
    String hubId,
  ) async {
    final next = Set<String>.from(_manualStruckStationIds);
    if (!next.add(hubId)) {
      next.remove(hubId);
    }
    setState(() => _manualStruckStationIds = next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('manual_struck_${gameId}_$roundId', next.toList());
  }

  void _handleWhatIfThermMapTap(LatLng pt) {
    setState(() {
      if (_whatIfThermStart == null) {
        _whatIfThermStart = pt;
      } else if (_whatIfThermEnd == null) {
        _whatIfThermEnd = pt;
      } else {
        _whatIfThermStart = pt;
        _whatIfThermEnd = null;
      }
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() {
      if (mounted) {
        ref.read(locationTrackingControllerProvider.notifier).refreshPermissionStatus();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(
        ref
            .read(locationTrackingControllerProvider.notifier)
            .refreshPermissionStatus(),
      );
      if (!_userStoppedGps &&
          !ref.read(locationTrackingControllerProvider).isTracking) {
        setState(() {
          _autoStartedGameId = null;
        });
      }
    }
  }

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
          if (session != null && session.status == GameStatus.abandoned) {
            final endedKey = '${session.gameId}:abandoned';
            if (_clearedEndedAlertsKey != endedKey) {
              _clearedEndedAlertsKey = endedKey;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                unawaited(
                  ref
                      .read(pushNotificationControllerProvider.notifier)
                      .clearAlertsForGame(session.gameId),
                );
              });
            }
          }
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
        final questions =
            ref
                .watch(
                  roundQuestionsProvider((
                    gameId: session.gameId,
                    roundId: roundId,
                  )),
                )
                .valueOrNull ??
            const <RoundQuestion>[];
        final vaultItems = isActuallyHider
            ? (ref
                      .watch(
                        hiderVaultProvider((
                          gameId: session.gameId,
                          roundId: roundId,
                          isHider: true,
                        )),
                      )
                      .valueOrNull ??
                  const <VaultPhotoItem>[])
            : const <VaultPhotoItem>[];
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
        final viewerRound = effectiveRound.forViewer(
          isHider: isHider,
          hiderPrivate: hiderPrivate,
        );
        final isRoundLiveForQuestions =
            session.status != GameStatus.abandoned &&
            session.status != GameStatus.completed &&
            (viewerRound.phase == RoundPhase.seeking ||
                viewerRound.phase == RoundPhase.endgame);

        if (!isRoundLiveForQuestions &&
            (viewerRound.phase == RoundPhase.found ||
                session.status == GameStatus.completed)) {
          final endedKey =
              '${session.gameId}:$roundId:${viewerRound.phase.wireValue}:${session.status.wireValue}';
          if (_clearedEndedAlertsKey != endedKey) {
            _clearedEndedAlertsKey = endedKey;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              unawaited(
                ref
                    .read(pushNotificationControllerProvider.notifier)
                    .clearAlertsForGame(session.gameId),
              );
            });
          }
        }

        RoundQuestion? activeQuestion;
        if (isRoundLiveForQuestions) {
          for (final q in questions) {
            if (q.isPending) {
              activeQuestion = q;
              break;
            }
          }
        }
        final activeEval = (isActuallyHider && activeQuestion != null)
            ? ref
                  .watch(
                    hiderQuestionEvalProvider((
                      gameId: session.gameId,
                      roundId: roundId,
                      questionId: activeQuestion.questionId,
                      isHider: true,
                    )),
                  )
                  .valueOrNull
            : null;

        unawaited(_loadManualStrikes(session.gameId, roundId));
        if (round != null &&
            round.cutdownState == null &&
            questions.any((q) => q.status == RoundQuestionStatus.answered) &&
            _requestedInitialCutdownRoundId != roundId) {
          _requestedInitialCutdownRoundId = roundId;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            unawaited(
              ref
                  .read(questionRepositoryProvider)
                  .recomputeCutdown(gameId: session.gameId)
                  .catchError((_) {}),
            );
          });
        }

        final cutdown = viewerRound.cutdownState;
        final hasActiveCutdown =
            cutdown != null && cutdown.appliedQuestionCount > 0;
        final remainingStationIdSet = hasActiveCutdown
            ? cutdown.remainingStationIdSet
            : null;
        final remainingStations = activeStations
            .where(
              (s) =>
                  (remainingStationIdSet == null ||
                      remainingStationIdSet.contains(s.hubId)) &&
                  !_manualStruckStationIds.contains(s.hubId),
            )
            .toList();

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
            suppressPackFogMask: hasActiveCutdown,
            remainingStationIds: remainingStationIdSet,
            manualStruckStationIds: _manualStruckStationIds,
            onHubTap: (hub) {
              if (_showWhatIfPreview &&
                  _whatIfMode == WhatIfMode.thermometer) {
                _handleWhatIfThermMapTap(hub.latLng);
                return;
              }
              final canLockHidingHere =
                  isActuallyHider &&
                  !previewAsSeeker &&
                  viewerRound.phase == RoundPhase.hiding;
              final canSetStartHere =
                  (isHost || isActuallyHider) &&
                  !previewAsSeeker &&
                  viewerRound.phase == RoundPhase.prep;
              final repo = ref.read(roundRepositoryProvider);
              showStopDetailsSheet(
                context,
                hub,
                primaryActionLabel: canLockHidingHere
                    ? (viewerRound.hidingZoneLocked
                          ? 'Move Hiding Zone Here (${viewerRound.formattedZoneRadius})'
                          : 'Lock as Hiding Zone (${viewerRound.formattedZoneRadius})')
                    : canSetStartHere
                    ? 'Set as Shared Start Hub'
                    : null,
                primaryActionIcon: canLockHidingHere
                    ? Icons.lock_outline
                    : Icons.flag_outlined,
                onPrimaryAction: canLockHidingHere
                    ? () => unawaited(
                        _runRoundAction(() async {
                          await repo.lockHidingZone(
                            gameId: session.gameId,
                            station: hub,
                          );
                          ref.invalidate(
                            hiderPrivateStateProvider((
                              gameId: session.gameId,
                              roundId: roundId,
                              isHider: true,
                            )),
                          );
                          _panMapTo(
                            hub.latLng,
                            zoom: viewerRound.zoneRadiusMeters >= 900
                                ? 13.4
                                : 14.4,
                          );
                        }),
                      )
                    : canSetStartHere
                    ? () => unawaited(
                        _runRoundAction(
                          () => repo.setStartStation(
                            gameId: session.gameId,
                            station: hub,
                          ),
                        ),
                      )
                    : null,
              );
            },
          );
        }

        final fogLayer = hasActiveCutdown
            ? buildFogOfWarLayer(
                cutdown: cutdown,
                showHatchOverlay: _showHatchOverlay,
              )
            : null;
        final mapPolygons = <Polygon>{
          ...overlays.polygons,
          ...?fogLayer?.polygons,
        };
        final mapPolylines = <Polyline>{
          ...overlays.polylines,
          ...?fogLayer?.polylines,
        };
        final mapTileOverlays = <TileOverlay>{
          ...?fogLayer?.tileOverlays,
        };

        // Shared Starting Hub marker during Prep / Hiding when selected.
        final extraMarkers = <Marker>{...overlays.markers};
        if (viewerRound.startStationId != null &&
            (viewerRound.phase == RoundPhase.prep ||
                viewerRound.phase == RoundPhase.hiding)) {
          for (final hub in activeStations) {
            if (hub.hubId == viewerRound.startStationId) {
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
          final inEndgame = viewerRound.phase == RoundPhase.endgame;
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
                snippet: '${viewerRound.formattedZoneRadius} private radius',
              ),
            ),
          );

          final zoneKey =
              '${hiderPrivate.chosenStationId}_${hiderPrivate.lockedAtEpochMs ?? 0}';
          final enteredEndgame =
              _lastObservedPhase != RoundPhase.endgame &&
              viewerRound.phase == RoundPhase.endgame;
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
        _lastObservedPhase = viewerRound.phase;

        final clockSnapshot = computeRoundClock(
          round: viewerRound,
          serverNowEpochMs: serverNowMs,
        );
        final standings = buildBroadcastStandings(
          session: session,
          round: viewerRound,
          liveHidingSec: clockSnapshot.liveHidingSec,
        );

        // Step 12: Role-based live GPS pins (Seekers visible to all; Hider private).
        final seekerLocs = Map<String, LivePlayerLocation>.from(
          ref.watch(seekerLocationsProvider(session.gameId)).valueOrNull ??
              const <String, LivePlayerLocation>{},
        );
        final hiderLocFromRtdb = isHider
            ? ref
                  .watch(
                    hiderPrivateLocationProvider((
                      gameId: session.gameId,
                      hiderUid: session.currentHiderUid,
                      canSeeHider: true,
                    )),
                  )
                  .valueOrNull
            : null;
        final trackingState = ref.watch(locationTrackingControllerProvider);
        final lastOwn = trackingState.lastPublished;

        // Optimistic immediate own-pin fallback before RTDB echoes back.
        final hiderLoc =
            hiderLocFromRtdb ??
            (isHider &&
                    isActuallyHider &&
                    lastOwn != null &&
                    lastOwn.role == 'hider'
                ? lastOwn
                : null);
        if (!isActuallyHider &&
            !seekerLocs.containsKey(currentUid) &&
            lastOwn != null &&
            lastOwn.role == 'seeker') {
          seekerLocs[currentUid] = lastOwn;
        }

        final playersByUid = {for (final p in session.players) p.uid: p};

        for (final entry in seekerLocs.entries) {
          final loc = entry.value;
          final isMockSeeker = entry.key == 'dev_mock_seeker';
          final player = playersByUid[entry.key];
          final firstName = isMockSeeker
              ? 'Mock Seeker'
              : (player?.displayName ?? 'Seeker').trim().split(' ').first;
          final ageSec = loc.ageSeconds(localNowMs);
          final pin = _teardropPins.resolvePin(
            cacheKey: 'seeker_${entry.key}_${player?.photoUrl ?? ""}',
            initials: isMockSeeker ? 'MS' : (player?.initials ?? 'SK'),
            ribbonLabel: 'SEEKER',
            isHider: false,
            photoUrl: player?.photoUrl,
            onReady: () {
              if (mounted) setState(() {});
            },
          );
          extraMarkers.add(
            Marker(
              markerId: MarkerId('live_seeker_${entry.key}'),
              position: loc.latLng,
              anchor: const Offset(0.5, 1.0),
              zIndexInt: 10,
              icon: pin,
              infoWindow: InfoWindow(
                title: '$firstName (SEEKER)',
                snippet:
                    '${loc.speedKmh.toStringAsFixed(1)} km/h • Updated ${ageSec}s ago',
              ),
            ),
          );
        }

        if (isHider && hiderLoc != null) {
          final player = playersByUid[session.currentHiderUid];
          final ageSec = hiderLoc.ageSeconds(localNowMs);
          final pin = _teardropPins.resolvePin(
            cacheKey:
                'hider_${session.currentHiderUid}_${player?.photoUrl ?? ""}',
            initials: player?.initials ?? 'HD',
            ribbonLabel: 'HIDER',
            isHider: true,
            photoUrl: player?.photoUrl,
            onReady: () {
              if (mounted) setState(() {});
            },
          );
          extraMarkers.add(
            Marker(
              markerId: MarkerId('live_hider_${session.currentHiderUid}'),
              position: hiderLoc.latLng,
              anchor: const Offset(0.5, 1.0),
              zIndexInt: 11,
              icon: pin,
              infoWindow: InfoWindow(
                title: '${player?.displayName ?? "Hider"} (HIDER PRIVATE)',
                snippet:
                    '${hiderLoc.speedKmh.toStringAsFixed(1)} km/h • Updated ${ageSec}s ago',
              ),
            ),
          );
        }

        final locationCtrl = ref.read(
          locationTrackingControllerProvider.notifier,
        );
        final pushState = ref.watch(pushNotificationControllerProvider);
        final pushCtrl = ref.read(pushNotificationControllerProvider.notifier);
        final shouldAutoStartGps =
            !_userStoppedGps &&
            _autoStartedGameId != session.gameId &&
            !trackingState.isTracking &&
            !trackingState.isBusy &&
            currentUid.isNotEmpty;
        if (shouldAutoStartGps) {
          _autoStartedGameId = session.gameId;
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          locationCtrl.updateSessionContext(
            gameId: session.gameId,
            roundId: roundId,
            uid: currentUid,
            isHider: isActuallyHider,
            isEndgame: viewerRound.phase == RoundPhase.endgame,
          );
          if (shouldAutoStartGps) {
            unawaited(
              locationCtrl.startTrackingIfPermitted(
                gameId: session.gameId,
                roundId: roundId,
                uid: currentUid,
                isHider: isActuallyHider,
                isEndgame: viewerRound.phase == RoundPhase.endgame,
              ),
            );
          }
        });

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

        if (activeQuestion != null &&
            serverNowMs >= activeQuestion.dueAtEpochMs &&
            !activeQuestion.isLate &&
            _checkedTimeoutQuestionId != activeQuestion.questionId) {
          _checkedTimeoutQuestionId = activeQuestion.questionId;
          final overdueId = activeQuestion.questionId;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            unawaited(
              ref
                  .read(questionRepositoryProvider)
                  .checkTimeout(gameId: session.gameId, questionId: overdueId)
                  .catchError((_) => false),
            );
          });
        }

        if (activeQuestion != null &&
            activeEval != null &&
            activeEval.isAutoSendDue(serverNowMs) &&
            _autoCommittedQuestionId != activeQuestion.questionId) {
          _autoCommittedQuestionId = activeQuestion.questionId;
          final autoId = activeQuestion.questionId;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            unawaited(
              ref
                  .read(questionRepositoryProvider)
                  .commitAutoSend(gameId: session.gameId, questionId: autoId)
                  .catchError((_) => false),
            );
          });
        }

        final liveSeekerLatLng =
            seekerLocs[currentUid]?.latLng ??
            (seekerLocs.isNotEmpty ? seekerLocs.values.first.latLng : null) ??
            trackingState.lastPublished?.latLng;

        final whatIfOverlays = _showWhatIfPreview
            ? buildWhatIfMapOverlays(
                seekerPin: liveSeekerLatLng ?? kMetroVancouverCenter,
                radarRadiusMeters:
                    _whatIfMode == WhatIfMode.radar ? _whatIfRadarMeters : null,
                thermStart:
                    _whatIfMode == WhatIfMode.thermometer ? _whatIfThermStart : null,
                thermEnd:
                    _whatIfMode == WhatIfMode.thermometer ? _whatIfThermEnd : null,
              )
            : null;
        if (whatIfOverlays != null) {
          extraCircles.addAll(whatIfOverlays.circles);
          mapPolylines.addAll(whatIfOverlays.polylines);
          extraMarkers.addAll(whatIfOverlays.markers);
        }

        final repo = ref.read(roundRepositoryProvider);
        final canAnswerQuestion = isActuallyHider || isDevHost;

        Future<void> lockStationAsHidingZone(TransitHub hub) async {
          await _runRoundAction(() async {
            await repo.lockHidingZone(
              gameId: session.gameId,
              station: hub,
            );
            ref.invalidate(
              hiderPrivateStateProvider((
                gameId: session.gameId,
                roundId: roundId,
                isHider: true,
              )),
            );
            _panMapTo(
              hub.latLng,
              zoom: viewerRound.zoneRadiusMeters >= 900 ? 13.4 : 14.4,
            );
          });
        }

        Future<void> pickAndLockHidingZone() async {
          final picked = await showStationPickerSheet(
            context,
            stations: activeStations,
            title: 'Lock Private Hiding Zone',
            subtitle:
                'Center stop for your ${viewerRound.formattedZoneRadius} Hiding Zone. Hidden from Seekers.',
            currentStationId: hiderPrivate?.chosenStationId,
            confirmVerb: 'Lock Hiding Zone',
          );
          if (picked == null) return;
          await lockStationAsHidingZone(picked);
        }

        void openActiveOrBook({String? preferredQuestionId, int bookTab = 0}) {
          RoundQuestion? target = activeQuestion;
          if (preferredQuestionId != null && preferredQuestionId.isNotEmpty) {
            for (final q in questions) {
              if (q.questionId == preferredQuestionId && q.isPending) {
                target = q;
                break;
              }
            }
          }
          if (target != null && canAnswerQuestion) {
            showHiderAnswerSheet(
              context,
              gameId: session.gameId,
              question: target,
            );
            return;
          }
          openInvestigationBookScreen(
            context,
            session: session,
            round: viewerRound,
            effectiveRole: effectiveRole,
            isDevHost: isDevHost,
            liveSeekerLatLng: liveSeekerLatLng,
            remainingStations: remainingStations,
            initialTabIndex: bookTab,
          );
        }

        void handleAlertTap(String type, String? qId) {
          if (type == 'question_asked' || type == 'question_timed_out') {
            openActiveOrBook(preferredQuestionId: qId, bookTab: 1);
          } else if (type == 'question_answered') {
            openInvestigationBookScreen(
              context,
              session: session,
              round: viewerRound,
              effectiveRole: effectiveRole,
              isDevHost: isDevHost,
              liveSeekerLatLng: liveSeekerLatLng,
              remainingStations: remainingStations,
              initialTabIndex: 1,
            );
          } else if (type == 'endgame' &&
              isHider &&
              (hiderPrivate?.hasZone ?? false)) {
            _panMapTo(hiderPrivate!.zoneCenter!, zoom: 14.4);
          }
        }

        if (pushState.pendingOpenGameId == session.gameId) {
          final openType = pushState.pendingOpenAlertType ?? '';
          final openQId = pushState.pendingOpenQuestionId;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            pushCtrl.consumePendingOpenAction();
            handleAlertTap(openType, openQId);
          });
        }

        final rawActiveAlert = pushState.activeAlert;
        final suppressEndedAlert =
            rawActiveAlert != null &&
            !isRoundLiveForQuestions &&
            (rawActiveAlert.gameId == null ||
                rawActiveAlert.gameId == session.gameId) &&
            (rawActiveAlert.type == 'question_asked' ||
                rawActiveAlert.type == 'question_timed_out' ||
                rawActiveAlert.type == 'question_answered' ||
                rawActiveAlert.type == 'endgame');
        final visiblePushAlert = suppressEndedAlert ? null : rawActiveAlert;

        final hasGpsOrPushAttention =
            !trackingState.isTracking ||
            !trackingState.isOnline ||
            trackingState.pendingBufferedCount > 0 ||
            (trackingState.isTracking && trackingState.needsBackgroundUpgrade) ||
            (!kIsWeb && pushState.permissionDenied) ||
            trackingState.errorMessage != null;

        final Color phasePillBg = clockSnapshot.isPaused
            ? JetLagColors.warmMarigold
            : switch (viewerRound.phase) {
                RoundPhase.prep => JetLagColors.photosSkyBlue,
                RoundPhase.hiding => JetLagColors.radarOrange,
                RoundPhase.seeking => JetLagColors.measuringGreen,
                RoundPhase.endgame => JetLagColors.signalRed,
                RoundPhase.found => JetLagColors.midnightNavy,
              };
        final String phasePillLabel = clockSnapshot.isPaused
            ? 'PAUSED'
            : (viewerRound.phase == RoundPhase.hiding
                  ? 'HIDING'
                  : viewerRound.phase.label.toUpperCase());

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 8,
            title: Row(
              children: [
                Text(
                  'R${session.roundNumber}',
                  style: GoogleFonts.montserrat(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: phasePillBg,
                    borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                  ),
                  child: Text(
                    phasePillLabel,
                    style: GoogleFonts.montserrat(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: clockSnapshot.isPaused
                          ? JetLagColors.midnightNavy
                          : JetLagColors.cardPureWhite,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: _GpsAppBarBadge(
                  trackingState: trackingState,
                  pushPermissionDenied: !kIsWeb && pushState.permissionDenied,
                  onTap: () => setState(() => _dockExpanded = true),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isHider
                        ? JetLagColors.signalRed
                        : JetLagColors.measuringGreen,
                    borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                  ),
                  child: Text(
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
                            round: viewerRound,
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
                            onSimulateHiderGps: () => _runRoundAction(() async {
                              _simPingCounter++;
                              final anchor =
                                  hiderPrivate?.zoneCenter ??
                                  (initialBounds != null
                                      ? LatLng(
                                          (initialBounds.southwest.latitude +
                                                  initialBounds
                                                      .northeast
                                                      .latitude) /
                                              2.0,
                                          (initialBounds.southwest.longitude +
                                                  initialBounds
                                                      .northeast
                                                      .longitude) /
                                              2.0,
                                        )
                                      : kMetroVancouverCenter);
                              final lat =
                                  anchor.latitude + (_simPingCounter * 0.0012);
                              final lng =
                                  anchor.longitude + (_simPingCounter * 0.0015);
                              await locationCtrl.pushSimulatedFix(
                                gameId: session.gameId,
                                roundId: roundId,
                                uid: currentUid,
                                targetUid: session.currentHiderUid,
                                isHider: true,
                                lat: lat,
                                lng: lng,
                              );
                              _panMapTo(LatLng(lat, lng), zoom: 14.0);
                            }),
                            onSimulateSeekerGps: () => _runRoundAction(() async {
                              _simPingCounter++;
                              final anchor =
                                  hiderPrivate?.zoneCenter ??
                                  (initialBounds != null
                                      ? LatLng(
                                          (initialBounds.southwest.latitude +
                                                  initialBounds
                                                      .northeast
                                                      .latitude) /
                                              2.0,
                                          (initialBounds.southwest.longitude +
                                                  initialBounds
                                                      .northeast
                                                      .longitude) /
                                              2.0,
                                        )
                                      : kMetroVancouverCenter);
                              final lat =
                                  anchor.latitude - (_simPingCounter * 0.0014);
                              final lng =
                                  anchor.longitude - (_simPingCounter * 0.0016);
                              final seekerTargetUid =
                                  session.seekers.isNotEmpty
                                      ? session.seekers.first.uid
                                      : (isActuallyHider
                                          ? 'dev_mock_seeker'
                                          : currentUid);
                              await locationCtrl.pushSimulatedFix(
                                gameId: session.gameId,
                                roundId: roundId,
                                uid: currentUid,
                                targetUid: seekerTargetUid,
                                isHider: false,
                                lat: lat,
                                lng: lng,
                              );
                              _panMapTo(LatLng(lat, lng), zoom: 14.0);
                            }),
                            onSimulateSeekerTransitInZone: () =>
                                _runRoundAction(() async {
                              final messenger = ScaffoldMessenger.of(context);
                              final zone = hiderPrivate?.zoneCenter;
                              if (zone == null) return;
                              final seekerTargetUid =
                                  session.seekers.isNotEmpty
                                      ? session.seekers.first.uid
                                      : (isActuallyHider
                                          ? 'dev_mock_seeker'
                                          : currentUid);
                              await locationCtrl.pushSimulatedFix(
                                gameId: session.gameId,
                                roundId: roundId,
                                uid: currentUid,
                                targetUid: seekerTargetUid,
                                isHider: false,
                                lat: zone.latitude + 0.0004,
                                lng: zone.longitude + 0.0004,
                                speedMps: 19.4,
                              );
                              _panMapTo(zone, zoom: 14.4);
                              if (!mounted) return;
                              messenger.showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Sent 70 km/h Seeker pass inside zone — should NOT trigger Endgame.',
                                  ),
                                ),
                              );
                            }),
                            onSimulateSeekerWalkInZone: () =>
                                _runRoundAction(() async {
                              final messenger = ScaffoldMessenger.of(context);
                              final zone = hiderPrivate?.zoneCenter;
                              if (zone == null) return;
                              final seekerTargetUid =
                                  session.seekers.isNotEmpty
                                      ? session.seekers.first.uid
                                      : (isActuallyHider
                                          ? 'dev_mock_seeker'
                                          : currentUid);
                              await locationCtrl.pushSimulatedFix(
                                gameId: session.gameId,
                                roundId: roundId,
                                uid: currentUid,
                                targetUid: seekerTargetUid,
                                isHider: false,
                                lat: zone.latitude + 0.0003,
                                lng: zone.longitude + 0.0003,
                                speedMps: 1.2,
                              );
                              _panMapTo(zone, zoom: 14.4);
                              if (!mounted) return;
                              messenger.showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Sent walking Seeker (1.2 m/s) inside zone. Tap again after 20s to trigger Auto-Endgame + Push!',
                                  ),
                                ),
                              );
                            }),
                            onSendTestPush: () => _runRoundAction(() async {
                              final messenger = ScaffoldMessenger.of(context);
                              await repo.devTestPush(
                                gameId: session.gameId,
                                delaySec: 5,
                              );
                              if (!mounted) return;
                              messenger.showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Test push queued (5s) — lock your screen now to verify alert!',
                                  ),
                                ),
                              );
                            }),
                            tricksterCharges:
                                hiderPrivate?.tricksterChargesRemaining ?? 0,
                            onToggleTrickster: () => _runRoundAction(() async {
                              final next =
                                  (hiderPrivate?.tricksterChargesRemaining ?? 0) >
                                          0
                                      ? 0
                                      : 1;
                              await ref
                                  .read(questionRepositoryProvider)
                                  .devSetTricksterCharges(
                                    gameId: session.gameId,
                                    charges: next,
                                  );
                            }),
                          ),
                  icon: const Icon(Icons.build_circle_outlined),
                ),
            ],
          ),
          body: Column(
            children: [
              if (visiblePushAlert != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
                  child: _ForegroundPushBanner(
                    alert: visiblePushAlert,
                    onTap: () {
                      final alert = visiblePushAlert;
                      pushCtrl.dismissActiveAlert();
                      handleAlertTap(alert.type, alert.questionId);
                    },
                    onDismiss: pushCtrl.dismissActiveAlert,
                  ),
                ),
              if (activeQuestion != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
                  child: _ActiveQuestionBannerCard(
                    question: activeQuestion,
                    eval: isHider ? activeEval : null,
                    nowEpochMs: serverNowMs,
                    canAnswer: canAnswerQuestion,
                    onTapAnswer: () => openActiveOrBook(
                      preferredQuestionId: activeQuestion!.questionId,
                      bookTab: 1,
                    ),
                    onSendNow: canAnswerQuestion
                        ? () => _runRoundAction(
                            () => ref
                                .read(questionRepositoryProvider)
                                .commitAutoSend(
                                  gameId: session.gameId,
                                  questionId: activeQuestion!.questionId,
                                ),
                          )
                        : null,
                    onHoldAutoSend: canAnswerQuestion
                        ? () => _runRoundAction(
                            () => ref
                                .read(questionRepositoryProvider)
                                .holdAutoSend(
                                  gameId: session.gameId,
                                  questionId: activeQuestion!.questionId,
                                ),
                          )
                        : null,
                  ),
                ),
              if (previewAsSeeker)
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 4, 10, 2),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: JetLagColors.warmMarigold.withValues(alpha: 0.28),
                      borderRadius: BorderRadius.circular(
                        JetLagRadii.tileRadius,
                      ),
                      border: Border.all(color: JetLagColors.warmMarigold),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.visibility_outlined,
                          size: 15,
                          color: JetLagColors.midnightNavy,
                        ),
                        const SizedBox(width: 6),
                        const Expanded(
                          child: Text(
                            'PREVIEWING AS SEEKER (Local Only)',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: JetLagColors.midnightNavy,
                            ),
                          ),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () =>
                              setState(() => _devPreviewAsSeeker = false),
                          child: const Text('Exit Preview'),
                        ),
                      ],
                    ),
                  ),
                ),
              if (hasGpsOrPushAttention)
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
                  child: _AttentionBanner(
                    trackingState: trackingState,
                    pushPermissionDenied: !kIsWeb && pushState.permissionDenied,
                    onStartGps: () {
                      setState(() => _userStoppedGps = false);
                      locationCtrl.startTracking(
                        gameId: session.gameId,
                        roundId: roundId,
                        uid: currentUid,
                        isHider: isActuallyHider,
                        isEndgame: viewerRound.phase == RoundPhase.endgame,
                      );
                    },
                    onUpgradeBackground: () =>
                        locationCtrl.requestBackgroundUpgrade(),
                    onEnablePushAlerts: () =>
                        pushCtrl.requestPermissionAndSync(currentUid),
                    onFlushOffline: () => locationCtrl.flushPending(),
                  ),
                ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    const collapsedDockHeight = 114.0;
                    final expandedDockHeight = (constraints.maxHeight * 0.58)
                        .clamp(280.0, 540.0);

                    return Stack(
                      children: [
                        Positioned.fill(
                          child: GameMapWidget(
                            showHeader: false,
                            showEtaPlaceholder: true,
                            showTransitDebugToggle: false,
                            initialBounds: initialBounds,
                            extraPolygons: mapPolygons,
                            extraPolylines: mapPolylines,
                            extraMarkers: extraMarkers,
                            extraCircles: extraCircles,
                            extraTileOverlays: mapTileOverlays,
                            focusTarget: _focusTarget,
                            focusZoom: _focusZoom,
                            focusRequestNonce: _focusNonce,
                            zoomHintText: overlays.zoomHintText,
                            statusBadgeText:
                                '${session.areaPackSummary.name.toUpperCase()} • ${session.scale.label.toUpperCase()}',
                            bottomOverlayOffset: collapsedDockHeight,
                            onTap:
                                (_showWhatIfPreview &&
                                    _whatIfMode == WhatIfMode.thermometer)
                                ? _handleWhatIfThermMapTap
                                : null,
                            onCameraViewportChanged: (zoom, bounds) {
                              setState(() {
                                _cameraZoom = zoom;
                                _visibleRegion = bounds;
                              });
                            },
                          ),
                        ),
                        Positioned(
                          top: viewerRound.phase == RoundPhase.endgame
                              ? 48
                              : 12,
                          left: 12,
                          child: Material(
                            color: JetLagColors.midnightNavy.withValues(
                              alpha: 0.90,
                            ),
                            borderRadius: BorderRadius.circular(
                              JetLagRadii.tileRadius,
                            ),
                            elevation: 3,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(
                                JetLagRadii.tileRadius,
                              ),
                              onTap: () => showRemainingStationsDrawer(
                                context,
                                allStations: activeStations,
                                cutdown: cutdown,
                                manualStruckIds: _manualStruckStationIds,
                                onToggleManualStrike: (hubId) =>
                                    _toggleManualStrike(
                                      session.gameId,
                                      roundId,
                                      hubId,
                                    ),
                                onZoomToStation: (hub) =>
                                    _panMapTo(hub.latLng, zoom: 15.0),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                child: Text(
                                  '${remainingStations.length} / ${activeStations.length} STATIONS',
                                  style: GoogleFonts.montserrat(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                    color: JetLagColors.cardPureWhite,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (viewerRound.phase == RoundPhase.endgame)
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
                          bottom: collapsedDockHeight + 66,
                          child: IgnorePointer(
                            child: BroadcastTimerCard(
                              clockSnapshot: clockSnapshot,
                              standings: standings,
                              activeHiderUid: session.currentHiderUid,
                            ),
                          ),
                        ),
                        if (_showWhatIfPreview &&
                            _whatIfMode == WhatIfMode.thermometer)
                          Positioned(
                            top: viewerRound.phase == RoundPhase.endgame
                                ? 84
                                : 46,
                            left: 12,
                            right: 12,
                            child: _WhatIfThermMapBanner(
                              unitSystem: session.unitSystem,
                              remainingStations: remainingStations,
                              thermStart: _whatIfThermStart,
                              thermEnd: _whatIfThermEnd,
                              onReset: () => setState(() {
                                _whatIfThermStart = null;
                                _whatIfThermEnd = null;
                              }),
                              onClose: () => setState(() {
                                _showWhatIfPreview = false;
                              }),
                            ),
                          ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: _ExpandableGameDock(
                            expanded: _dockExpanded,
                            collapsedHeight: collapsedDockHeight,
                            expandedHeight: expandedDockHeight,
                            onToggleExpanded: () => setState(
                              () => _dockExpanded = !_dockExpanded,
                            ),
                            onSetExpanded: (v) {
                              if (_dockExpanded != v) {
                                setState(() => _dockExpanded = v);
                              }
                            },
                            session: session,
                            round: viewerRound,
                            hiderPrivate: hiderPrivate,
                            clockSnapshot: clockSnapshot,
                            effectiveRole: effectiveRole,
                            isHost: isHost,
                            isActuallyHider: isActuallyHider,
                            isDevHost: isDevHost,
                            isBusy: _actionBusy,
                            activeQuestion: activeQuestion,
                            activeStations: activeStations,
                            remainingStations: remainingStations,
                            vaultCount: vaultItems.length,
                            hasActiveCutdown: hasActiveCutdown,
                            showHatchOverlay: _showHatchOverlay,
                            onToggleHatchOverlay: (v) =>
                                setState(() => _showHatchOverlay = v),
                            onRecomputeCutdown: () => _runRoundAction(
                              () => ref
                                  .read(questionRepositoryProvider)
                                  .recomputeCutdown(gameId: session.gameId),
                            ),
                            onPickStartStation: () async {
                              final picked = await showStationPickerSheet(
                                context,
                                stations: activeStations,
                                title: 'Pick Starting Hub',
                                subtitle:
                                    'Shared starting transit stop for all Seekers & the Hider.',
                                currentStationId: viewerRound.startStationId,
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
                            onPickHidingZone: pickAndLockHidingZone,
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
                              if (!viewerRound.hidingZoneLocked) {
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
                            onOpenBook: () => openActiveOrBook(bookTab: 0),
                            onOpenAnswerDirect: activeQuestion != null
                                ? () => openActiveOrBook(
                                    preferredQuestionId:
                                        activeQuestion!.questionId,
                                    bookTab: 1,
                                  )
                                : null,
                            onOpenStations: () => showRemainingStationsDrawer(
                              context,
                              allStations: activeStations,
                              cutdown: cutdown,
                              manualStruckIds: _manualStruckStationIds,
                              onToggleManualStrike: (hubId) =>
                                  _toggleManualStrike(
                                    session.gameId,
                                    roundId,
                                    hubId,
                                  ),
                              onZoomToStation: (hub) =>
                                  _panMapTo(hub.latLng, zoom: 15.0),
                            ),
                            onOpenVault: () => showPhotoVaultSheet(
                              context,
                              gameId: session.gameId,
                              roundId: roundId,
                            ),
                            onToggleWhatIf: () => setState(() {
                              _showWhatIfPreview = !_showWhatIfPreview;
                              if (_showWhatIfPreview) _dockExpanded = true;
                            }),
                            showWhatIfPreview: _showWhatIfPreview,
                            whatIfCard: _showWhatIfPreview
                                ? WhatIfPreviewCard(
                                    mode: _whatIfMode,
                                    unitSystem: session.unitSystem,
                                    selectedRadarMeters: _whatIfRadarMeters,
                                    remainingStations: remainingStations,
                                    seekerPin:
                                        liveSeekerLatLng ??
                                        kMetroVancouverCenter,
                                    thermStart: _whatIfThermStart,
                                    thermEnd: _whatIfThermEnd,
                                    onModeChanged: (m) => setState(() {
                                      _whatIfMode = m;
                                      if (m == WhatIfMode.thermometer) {
                                        _dockExpanded = false;
                                      }
                                    }),
                                    onRadarRadiusChanged: (r) =>
                                        setState(() => _whatIfRadarMeters = r),
                                    onSetThermStart: () => setState(() {
                                      _whatIfThermStart =
                                          liveSeekerLatLng ??
                                          kMetroVancouverCenter;
                                      _whatIfThermEnd = null;
                                    }),
                                    onSetThermEnd: () => setState(() {
                                      _whatIfThermEnd =
                                          liveSeekerLatLng ??
                                          kMetroVancouverCenter;
                                    }),
                                    onClearThermPins: () => setState(() {
                                      _whatIfThermStart = null;
                                      _whatIfThermEnd = null;
                                    }),
                                    onPickThermOnMap: () => setState(() {
                                      _dockExpanded = false;
                                    }),
                                    onClose: () => setState(() {
                                      _showWhatIfPreview = false;
                                      _dockExpanded = false;
                                    }),
                                  )
                                : null,
                            onTogglePause: () => _runRoundAction(
                              () => viewerRound.isPaused
                                  ? repo.resumeRound(gameId: session.gameId)
                                  : repo.pauseRound(gameId: session.gameId),
                            ),
                            onTriggerEndgame: () => _runRoundAction(
                              () => repo.triggerEndgame(gameId: session.gameId),
                            ),
                            onMarkFound: () => _runRoundAction(
                              () => repo.markFound(gameId: session.gameId),
                            ),
                            onAbandonGame: () => _confirmAbandonGame(session),
                            gpsStrip: _LiveGpsStatusStrip(
                              trackingState: trackingState,
                              nowEpochMs: localNowMs,
                              pushPermissionDenied:
                                  !kIsWeb && pushState.permissionDenied,
                              onEnablePushAlerts: () => pushCtrl
                                  .requestPermissionAndSync(currentUid),
                              onStart: () {
                                setState(() => _userStoppedGps = false);
                                locationCtrl.startTracking(
                                  gameId: session.gameId,
                                  roundId: roundId,
                                  uid: currentUid,
                                  isHider: isActuallyHider,
                                  isEndgame:
                                      viewerRound.phase == RoundPhase.endgame,
                                );
                              },
                              onStop: () {
                                setState(() => _userStoppedGps = true);
                                locationCtrl.stopTracking();
                              },
                              onUpgradeBackground: () =>
                                  locationCtrl.requestBackgroundUpgrade(),
                              onFlushOffline: () =>
                                  locationCtrl.flushPending(),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _GpsAppBarBadge extends StatelessWidget {
  const _GpsAppBarBadge({
    required this.trackingState,
    required this.pushPermissionDenied,
    required this.onTap,
  });

  final LocationTrackingState trackingState;
  final bool pushPermissionDenied;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color dotColor;
    final String label;
    if (!trackingState.isTracking) {
      dotColor = JetLagColors.warmMarigold;
      label = 'GPS OFF';
    } else if (!trackingState.isOnline ||
        trackingState.pendingBufferedCount > 0 ||
        trackingState.needsBackgroundUpgrade ||
        pushPermissionDenied) {
      dotColor = JetLagColors.warmMarigold;
      label = 'GPS !';
    } else {
      dotColor = JetLagColors.measuringGreen;
      label = 'GPS';
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(
          color: JetLagColors.cardPureWhite.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: GoogleFonts.montserrat(
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                color: JetLagColors.cardPureWhite,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AttentionBanner extends StatelessWidget {
  const _AttentionBanner({
    required this.trackingState,
    required this.pushPermissionDenied,
    required this.onStartGps,
    required this.onUpgradeBackground,
    required this.onEnablePushAlerts,
    required this.onFlushOffline,
  });

  final LocationTrackingState trackingState;
  final bool pushPermissionDenied;
  final VoidCallback onStartGps;
  final VoidCallback onUpgradeBackground;
  final VoidCallback onEnablePushAlerts;
  final VoidCallback onFlushOffline;

  @override
  Widget build(BuildContext context) {
    String message;
    String actionLabel;
    VoidCallback action;

    if (!trackingState.isTracking) {
      message = 'Live GPS is paused — enable to share position.';
      actionLabel = 'Start GPS';
      action = onStartGps;
    } else if (trackingState.needsBackgroundUpgrade) {
      message = 'Set location to "Allow all the time" for locked-screen play.';
      actionLabel = 'Allow All Time';
      action = onUpgradeBackground;
    } else if (pushPermissionDenied) {
      message = 'Push notifications off — enable to get question alerts.';
      actionLabel = 'Enable Alerts';
      action = onEnablePushAlerts;
    } else if (!trackingState.isOnline) {
      message =
          'Offline / Tunnel — ${trackingState.pendingBufferedCount} pings buffered.';
      actionLabel = 'Offline';
      action = () {};
    } else if (trackingState.pendingBufferedCount > 0) {
      message = 'Syncing ${trackingState.pendingBufferedCount} buffered GPS pings.';
      actionLabel = 'Flush';
      action = onFlushOffline;
    } else {
      message = trackingState.errorMessage ?? 'GPS status warning.';
      actionLabel = 'Retry';
      action = onStartGps;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: JetLagColors.warmMarigold.withValues(alpha: 0.24),
        borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
        border: Border.all(color: JetLagColors.warmMarigold),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.info_outline,
            size: 15,
            color: JetLagColors.midnightNavy,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              message,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: JetLagColors.midnightNavy,
              ),
            ),
          ),
          TextButton(
            onPressed: trackingState.isOnline || !trackingState.isTracking
                ? action
                : null,
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: Text(actionLabel, style: const TextStyle(fontSize: 11)),
          ),
        ],
      ),
    );
  }
}

class _ExpandableGameDock extends StatelessWidget {
  const _ExpandableGameDock({
    required this.expanded,
    required this.collapsedHeight,
    required this.expandedHeight,
    required this.onToggleExpanded,
    required this.onSetExpanded,
    required this.session,
    required this.round,
    required this.hiderPrivate,
    required this.clockSnapshot,
    required this.effectiveRole,
    required this.isHost,
    required this.isActuallyHider,
    required this.isDevHost,
    required this.isBusy,
    required this.activeQuestion,
    required this.activeStations,
    required this.remainingStations,
    required this.vaultCount,
    required this.hasActiveCutdown,
    required this.showHatchOverlay,
    required this.onToggleHatchOverlay,
    required this.onRecomputeCutdown,
    required this.onPickStartStation,
    required this.onStartHiding,
    required this.onPickHidingZone,
    required this.onZoomToHidingZone,
    required this.onBeginSeeking,
    required this.onOpenBook,
    required this.onOpenAnswerDirect,
    required this.onOpenStations,
    required this.onOpenVault,
    required this.onToggleWhatIf,
    required this.showWhatIfPreview,
    required this.whatIfCard,
    required this.onTogglePause,
    required this.onTriggerEndgame,
    required this.onMarkFound,
    required this.onAbandonGame,
    required this.gpsStrip,
  });

  final bool expanded;
  final double collapsedHeight;
  final double expandedHeight;
  final VoidCallback onToggleExpanded;
  final ValueChanged<bool> onSetExpanded;
  final GameSession session;
  final RoundState round;
  final HiderPrivateState? hiderPrivate;
  final RoundClockSnapshot clockSnapshot;
  final PlayerRole effectiveRole;
  final bool isHost;
  final bool isActuallyHider;
  final bool isDevHost;
  final bool isBusy;
  final RoundQuestion? activeQuestion;
  final List<TransitHub> activeStations;
  final List<TransitHub> remainingStations;
  final int vaultCount;
  final bool hasActiveCutdown;
  final bool showHatchOverlay;
  final ValueChanged<bool> onToggleHatchOverlay;
  final VoidCallback onRecomputeCutdown;
  final VoidCallback onPickStartStation;
  final void Function(int? devSec) onStartHiding;
  final VoidCallback onPickHidingZone;
  final VoidCallback? onZoomToHidingZone;
  final VoidCallback onBeginSeeking;
  final VoidCallback onOpenBook;
  final VoidCallback? onOpenAnswerDirect;
  final VoidCallback onOpenStations;
  final VoidCallback onOpenVault;
  final VoidCallback onToggleWhatIf;
  final bool showWhatIfPreview;
  final Widget? whatIfCard;
  final VoidCallback onTogglePause;
  final VoidCallback onTriggerEndgame;
  final VoidCallback onMarkFound;
  final VoidCallback onAbandonGame;
  final Widget gpsStrip;

  String _summaryLine() {
    final isHider = effectiveRole == PlayerRole.hider;
    if (round.phase == RoundPhase.prep) {
      return round.startStationName != null
          ? 'Start Hub: ${round.startStationName}'
          : 'Pick a shared Start Hub & begin hiding';
    }
    if (round.phase == RoundPhase.hiding) {
      if (isHider) {
        return (hiderPrivate?.chosenStationName != null)
            ? 'Private Zone: ${hiderPrivate!.chosenStationName} (${round.formattedZoneRadius})'
            : 'Lock your private ${round.formattedZoneRadius} Hiding Zone before 00:00';
      }
      return round.hidingZoneLocked
          ? 'Hiding Zone Locked (private to Hider).'
          : 'Hider is travelling on transit...';
    }
    if (round.phase == RoundPhase.endgame && isHider) {
      return 'ENDGAME ACTIVE — Stay put inside your zone!';
    }
    if (round.phase == RoundPhase.found) {
      return 'Hider Found • Raw Time ${clockSnapshot.formattedClock}';
    }
    if (isHider && hiderPrivate?.chosenStationName != null) {
      return 'Zone: ${hiderPrivate!.chosenStationName} • ${remainingStations.length}/${activeStations.length} left';
    }
    final lastCut = round.cutdownState?.lastCutSummary;
    if (lastCut != null && lastCut.isNotEmpty) {
      return '${remainingStations.length}/${activeStations.length} left • $lastCut';
    }
    return '${remainingStations.length} of ${activeStations.length} stations remaining';
  }

  List<Widget> _buildPrimaryButtons(BuildContext context) {
    final isHider = effectiveRole == PlayerRole.hider;
    final canControlStart = isHost || isHider;

    if (round.phase == RoundPhase.prep) {
      if (!canControlStart) {
        return [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: onOpenStations,
              icon: const Icon(Icons.format_list_bulleted, size: 17),
              label: Text('Stations (${remainingStations.length})'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton.tonalIcon(
              onPressed: onToggleExpanded,
              icon: Icon(
                expanded ? Icons.expand_more : Icons.tune,
                size: 17,
              ),
              label: Text(expanded ? 'Collapse' : 'Round Info'),
            ),
          ),
        ];
      }
      return [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: isBusy ? null : onPickStartStation,
            icon: const Icon(Icons.place_outlined, size: 17),
            label: Text(
              round.startStationName == null ? 'Start Hub' : 'Change Hub',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FilledButton.icon(
            onPressed: isBusy ? null : () => onStartHiding(null),
            style: FilledButton.styleFrom(
              backgroundColor: JetLagColors.signalRed,
              foregroundColor: JetLagColors.cardPureWhite,
            ),
            icon: const Icon(Icons.play_arrow, size: 18),
            label: const Text('Start Hiding'),
          ),
        ),
      ];
    }

    if (round.phase == RoundPhase.hiding) {
      if (isHider) {
        return [
          Expanded(
            child: FilledButton.icon(
              onPressed: isBusy ? null : onPickHidingZone,
              style: FilledButton.styleFrom(
                backgroundColor: JetLagColors.midnightNavy,
                foregroundColor: JetLagColors.cardPureWhite,
              ),
              icon: const Icon(Icons.my_location, size: 16),
              label: Text(
                round.hidingZoneLocked ? 'Zone' : 'Lock Zone',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          if (round.hidingZoneLocked || clockSnapshot.isExpired) ...[
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.icon(
                onPressed: isBusy ? null : onBeginSeeking,
                style: FilledButton.styleFrom(
                  backgroundColor: JetLagColors.measuringGreen,
                  foregroundColor: JetLagColors.cardPureWhite,
                ),
                icon: const Icon(Icons.directions_run, size: 16),
                label: const Text('Seek Now', overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: onOpenVault,
            icon: const Icon(Icons.photo_library_outlined, size: 16),
            label: Text(vaultCount > 0 ? 'Vault ($vaultCount)' : 'Vault'),
          ),
        ];
      }
      return [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onOpenStations,
            icon: const Icon(Icons.format_list_bulleted, size: 17),
            label: Text('Stations (${remainingStations.length})'),
          ),
        ),
        if (clockSnapshot.isExpired) ...[
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton.icon(
              onPressed: isBusy ? null : onBeginSeeking,
              style: FilledButton.styleFrom(
                backgroundColor: JetLagColors.measuringGreen,
                foregroundColor: JetLagColors.cardPureWhite,
              ),
              icon: const Icon(Icons.search, size: 17),
              label: const Text('Begin Seeking'),
            ),
          ),
        ],
      ];
    }

    if (round.phase == RoundPhase.found) {
      return [
        Expanded(
          child: FilledButton.icon(
            onPressed: onOpenBook,
            style: FilledButton.styleFrom(
              backgroundColor: JetLagColors.midnightNavy,
              foregroundColor: JetLagColors.cardPureWhite,
            ),
            icon: const Icon(Icons.menu_book_outlined, size: 17),
            label: const Text('Q&A Log'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onToggleExpanded,
            icon: Icon(expanded ? Icons.expand_more : Icons.tune, size: 17),
            label: Text(expanded ? 'Collapse' : 'Round Details'),
          ),
        ),
      ];
    }

    // Seeking & Endgame primary 3-button dock
    if (isHider) {
      return [
        Expanded(
          child: FilledButton.icon(
            onPressed:
                (activeQuestion != null && onOpenAnswerDirect != null)
                ? onOpenAnswerDirect
                : onOpenBook,
            style: FilledButton.styleFrom(
              backgroundColor: activeQuestion != null
                  ? JetLagColors.signalRed
                  : JetLagColors.midnightNavy,
              foregroundColor: JetLagColors.cardPureWhite,
            ),
            icon: Icon(
              activeQuestion != null
                  ? Icons.mark_chat_unread_outlined
                  : Icons.menu_book_outlined,
              size: 16,
            ),
            label: Text(
              activeQuestion != null ? 'Answer' : 'Questions',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton.icon(
          onPressed: onOpenVault,
          icon: const Icon(Icons.collections_bookmark_outlined, size: 16),
          label: Text(vaultCount > 0 ? 'Vault ($vaultCount)' : 'Vault'),
        ),
        if (onZoomToHidingZone != null) ...[
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: onZoomToHidingZone,
            icon: const Icon(Icons.my_location, size: 16),
            label: const Text('Zone'),
          ),
        ],
      ];
    }

    return [
      Expanded(
        child: FilledButton.icon(
          onPressed: onOpenBook,
          style: FilledButton.styleFrom(
            backgroundColor: JetLagColors.signalRed,
            foregroundColor: JetLagColors.cardPureWhite,
          ),
          icon: const Icon(Icons.menu_book_outlined, size: 16),
          label: const Text('Questions', overflow: TextOverflow.ellipsis),
        ),
      ),
      const SizedBox(width: 8),
      OutlinedButton.icon(
        onPressed: onToggleWhatIf,
        icon: Icon(
          showWhatIfPreview ? Icons.close : Icons.pie_chart_outline,
          size: 16,
        ),
        label: Text(showWhatIfPreview ? 'Hide Split' : 'What-If'),
      ),
      const SizedBox(width: 8),
      OutlinedButton.icon(
        onPressed: onOpenStations,
        icon: const Icon(Icons.format_list_bulleted, size: 16),
        label: Text('${remainingStations.length}'),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final targetHeight = expanded ? expandedHeight : collapsedHeight;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      height: targetHeight,
      decoration: const BoxDecoration(
        color: JetLagColors.trayOffWhite,
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        boxShadow: [
          BoxShadow(
            color: Color(0x2E000000),
            blurRadius: 12,
            offset: Offset(0, -3),
          ),
        ],
      ),
      child: Column(
        children: [
          GestureDetector(
            key: const Key('dock_expand_toggle'),
            behavior: HitTestBehavior.opaque,
            onTap: onToggleExpanded,
            onVerticalDragEnd: (details) {
              final v = details.primaryVelocity ?? 0;
              if (v < -180) onSetExpanded(true);
              if (v > 180) onSetExpanded(false);
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 7, 14, 4),
              child: Column(
                children: [
                  Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: JetLagColors.midnightNavy.withValues(alpha: 0.24),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _summaryLine(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: JetLagColors.midnightNavy,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        expanded ? 'Hide' : 'More',
                        style: GoogleFonts.montserrat(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: JetLagColors.midnightNavy.withValues(alpha: 0.7),
                        ),
                      ),
                      Icon(
                        expanded
                            ? Icons.keyboard_arrow_down
                            : Icons.keyboard_arrow_up,
                        size: 18,
                        color: JetLagColors.midnightNavy,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
            child: Row(children: _buildPrimaryButtons(context)),
          ),
          if (expanded)
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 2, 12, 16),
                children: [
                  ?whatIfCard,
                  RoundHudBar(
                    session: session,
                    round: round,
                    hiderPrivate: hiderPrivate,
                    clockSnapshot: clockSnapshot,
                    myRole: effectiveRole,
                    isHost: isHost,
                    isBusy: isBusy,
                    hasStationsLoaded: activeStations.isNotEmpty,
                    onPickStartStation: onPickStartStation,
                    onStartHiding: onStartHiding,
                    onPickHidingZone: onPickHidingZone,
                    onZoomToHidingZone: onZoomToHidingZone,
                    onBeginSeeking: onBeginSeeking,
                    onTogglePause: onTogglePause,
                    onTriggerEndgame: onTriggerEndgame,
                    onMarkFound: onMarkFound,
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.layers_outlined,
                                size: 17,
                                color: JetLagColors.midnightNavy,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  hasActiveCutdown
                                      ? 'Fog-of-War Diagonal Hatch'
                                      : 'Fog-of-War Ready (updates on answer)',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (hasActiveCutdown)
                                Switch(
                                  value: showHatchOverlay,
                                  onChanged: onToggleHatchOverlay,
                                ),
                            ],
                          ),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              OutlinedButton.icon(
                                onPressed: onOpenStations,
                                icon: const Icon(
                                  Icons.format_list_bulleted,
                                  size: 16,
                                ),
                                label: Text(
                                  'Stations (${remainingStations.length}/${activeStations.length})',
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: isBusy ? null : onRecomputeCutdown,
                                icon: const Icon(Icons.refresh, size: 16),
                                label: const Text('Refresh Fog'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  gpsStrip,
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
                          if (isHost) ...[
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              onPressed: isBusy ? null : onAbandonGame,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: JetLagColors.signalRed,
                              ),
                              icon: const Icon(Icons.flag_outlined, size: 16),
                              label: const Text('End / Abandon Game Early'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const StepPlaceholderCard(
                    title: 'Hunch Pins & Hider Deck',
                    description:
                        'Hunch Marking & Team Scratchpad arrive in Step 16B, Digital Hider Deck in Step 17, and 74 Curses in Step 18.',
                    stepBadge: 'Next: Step 16B',
                    accentColor: JetLagColors.midnightNavy,
                    icon: Icons.style_outlined,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ActiveQuestionBannerCard extends StatelessWidget {
  const _ActiveQuestionBannerCard({
    required this.question,
    this.eval,
    required this.nowEpochMs,
    required this.canAnswer,
    required this.onTapAnswer,
    this.onSendNow,
    this.onHoldAutoSend,
  });

  final RoundQuestion question;
  final HiderQuestionEval? eval;
  final int nowEpochMs;
  final bool canAnswer;
  final VoidCallback onTapAnswer;
  final VoidCallback? onSendNow;
  final VoidCallback? onHoldAutoSend;

  @override
  Widget build(BuildContext context) {
    final isOverdue = question.isOverdue(nowEpochMs);
    final accent = isOverdue
        ? JetLagColors.signalRed
        : question.category.accentColor;

    final isReaction =
        canAnswer &&
        eval != null &&
        eval!.status == HiderEvalStatus.pendingReaction;
    final isTrickster =
        canAnswer &&
        eval != null &&
        eval!.status == HiderEvalStatus.tricksterPaused;
    final isConfirm =
        canAnswer &&
        eval != null &&
        eval!.status == HiderEvalStatus.pendingConfirm;

    return Material(
      color: isOverdue
          ? JetLagColors.signalRed.withValues(alpha: 0.14)
          : JetLagColors.cardPureWhite,
      borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
      elevation: 2,
      child: InkWell(
        key: const Key('pinned_active_question_banner'),
        onTap: onTapAnswer,
        borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
            border: Border.all(color: accent, width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      isOverdue
                          ? 'OVERDUE'
                          : question.formattedRemaining(nowEpochMs),
                      style: GoogleFonts.montserrat(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: !isOverdue &&
                                question.category.accentColor ==
                                    JetLagColors.thermometerYellow
                            ? JetLagColors.midnightNavy
                            : JetLagColors.cardPureWhite,
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${question.category.displayName} (${question.askCountForDef}×)',
                          style: GoogleFonts.montserrat(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: JetLagColors.midnightNavy.withValues(
                              alpha: 0.7,
                            ),
                          ),
                        ),
                        Text(
                          isOverdue
                              ? '${question.title} — Tap to answer'
                              : question.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (canAnswer)
                    FilledButton(
                      onPressed: onTapAnswer,
                      style: FilledButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        backgroundColor: isOverdue
                            ? JetLagColors.signalRed
                            : JetLagColors.midnightNavy,
                        foregroundColor: JetLagColors.cardPureWhite,
                      ),
                      child: Text(
                        isTrickster
                            ? 'Confirm/Lie'
                            : (isReaction || isConfirm ? 'Review' : 'Answer'),
                      ),
                    )
                  else
                    const Text(
                      'Waiting...',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
              if (!isOverdue && (isReaction || isTrickster || isConfirm)) ...[
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: (isTrickster
                            ? JetLagColors.expansionPurple
                            : JetLagColors.measuringGreen)
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isTrickster
                            ? 'TRICKSTER PAUSED • Calc: ${eval!.calculatedAnswer ?? "..."}'
                            : isReaction
                            ? 'Calculated: ${eval!.calculatedAnswer ?? "..."} — ${eval!.isHeldByHider ? "Held" : "Auto-sending"} in ${eval!.formattedAutoSendRemaining(nowEpochMs)}'
                            : 'Suggested: ${eval!.calculatedAnswer ?? "..."}',
                        style: GoogleFonts.montserrat(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: isTrickster
                              ? JetLagColors.expansionPurple
                              : JetLagColors.midnightNavy,
                        ),
                      ),
                      if (isReaction) ...[
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            if (onSendNow != null)
                              ActionChip(
                                avatar: const Icon(Icons.send, size: 14),
                                label: const Text('Send Now'),
                                onPressed: onSendNow,
                              ),
                            if (!eval!.isHeldByHider && onHoldAutoSend != null)
                              ActionChip(
                                avatar: const Icon(
                                  Icons.pause_circle_outline,
                                  size: 14,
                                ),
                                label: const Text('Hold (4:55)'),
                                onPressed: onHoldAutoSend,
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ForegroundPushBanner extends StatelessWidget {
  const _ForegroundPushBanner({
    required this.alert,
    required this.onTap,
    required this.onDismiss,
  });

  final IncomingPushAlert alert;
  final VoidCallback onTap;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final isEndgame = alert.isEndgame;
    final bgColor = isEndgame
        ? JetLagColors.signalRed
        : JetLagColors.midnightNavy;
    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
      elevation: 3,
      child: InkWell(
        key: const Key('clickable_foreground_push_banner'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            children: [
              Icon(
                isEndgame
                    ? Icons.warning_amber_rounded
                    : Icons.notifications_active_outlined,
                color: JetLagColors.cardPureWhite,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      alert.title,
                      style: GoogleFonts.montserrat(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                        color: JetLagColors.cardPureWhite,
                      ),
                    ),
                    if (alert.body.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        alert.body,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: JetLagColors.cardPureWhite,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Text(
                'Open',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: JetLagColors.warmMarigold,
                ),
              ),
              IconButton(
                tooltip: 'Dismiss Alert',
                onPressed: onDismiss,
                icon: const Icon(
                  Icons.close,
                  size: 18,
                  color: JetLagColors.cardPureWhite,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LiveGpsStatusStrip extends StatelessWidget {
  const _LiveGpsStatusStrip({
    required this.trackingState,
    required this.nowEpochMs,
    this.pushPermissionDenied = false,
    this.onEnablePushAlerts,
    required this.onStart,
    required this.onStop,
    required this.onUpgradeBackground,
    required this.onFlushOffline,
  });

  final LocationTrackingState trackingState;
  final int nowEpochMs;
  final bool pushPermissionDenied;
  final VoidCallback? onEnablePushAlerts;
  final VoidCallback onStart;
  final VoidCallback onStop;
  final VoidCallback onUpgradeBackground;
  final VoidCallback onFlushOffline;

  @override
  Widget build(BuildContext context) {
    final last = trackingState.lastPublished;
    final ageSec = last?.ageSeconds(nowEpochMs);
    final isOffline = !trackingState.isOnline;

    final Color bgColor;
    final Color borderColor;
    final String statusTitle;
    if (!trackingState.isTracking) {
      bgColor = JetLagColors.cardPureWhite;
      borderColor = JetLagColors.midnightNavy.withValues(alpha: 0.16);
      statusTitle = 'LIVE GPS PAUSED (Tap to stream position)';
    } else if (isOffline || trackingState.pendingBufferedCount > 0) {
      bgColor = JetLagColors.warmMarigold.withValues(alpha: 0.22);
      borderColor = JetLagColors.warmMarigold;
      statusTitle = isOffline
          ? 'TUNNEL / OFFLINE • ${trackingState.pendingBufferedCount} buffered'
          : 'BACKFILLING ${trackingState.pendingBufferedCount} BUFFERED PINGS';
    } else {
      bgColor = JetLagColors.measuringGreen.withValues(alpha: 0.12);
      borderColor = JetLagColors.measuringGreen;
      statusTitle = ageSec != null
          ? 'LIVE GPS ON • Updated ${ageSec}s ago'
          : 'LIVE GPS ON • Waiting for fix...';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                trackingState.isTracking
                    ? Icons.gps_fixed
                    : Icons.gps_not_fixed,
                size: 16,
                color: trackingState.isTracking
                    ? JetLagColors.measuringGreen
                    : JetLagColors.midnightNavy,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  statusTitle,
                  style: GoogleFonts.montserrat(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: JetLagColors.midnightNavy,
                  ),
                ),
              ),
              if (trackingState.isBusy)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else if (!trackingState.isTracking)
                FilledButton.tonal(
                  onPressed: onStart,
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  child: const Text('Start GPS'),
                )
              else ...[
                if (trackingState.pendingBufferedCount > 0 && !isOffline)
                  TextButton(
                    onPressed: onFlushOffline,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Flush'),
                  ),
                TextButton(
                  onPressed: onStop,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Stop'),
                ),
              ],
            ],
          ),
          if (trackingState.isTracking && trackingState.needsBackgroundUpgrade)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Set location permission to "Allow all the time" for locked-screen tracking.',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: JetLagColors.signalRed,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: onUpgradeBackground,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Allow All Time'),
                  ),
                ],
              ),
            ),
          if (pushPermissionDenied && onEnablePushAlerts != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Push alerts are off — enable notifications to wake on Endgame.',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: JetLagColors.signalRed,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: onEnablePushAlerts,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Enable Push Alerts'),
                  ),
                ],
              ),
            ),
          if (trackingState.errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                trackingState.errorMessage!,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: JetLagColors.signalRed,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _WhatIfThermMapBanner extends StatelessWidget {
  const _WhatIfThermMapBanner({
    required this.unitSystem,
    required this.remainingStations,
    required this.thermStart,
    required this.thermEnd,
    required this.onReset,
    required this.onClose,
  });

  final String unitSystem;
  final List<TransitHub> remainingStations;
  final LatLng? thermStart;
  final LatLng? thermEnd;
  final VoidCallback onReset;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final split = (thermStart != null && thermEnd != null)
        ? computeThermometerWhatIfSplit(
            remainingStations: remainingStations,
            start: thermStart!,
            end: thermEnd!,
          )
        : null;
    final distText = (thermStart != null && thermEnd != null)
        ? formatWhatIfThermDistance(thermStart!, thermEnd!, unitSystem)
        : null;

    final String promptText;
    if (thermStart == null) {
      promptText = 'THERMOMETER WHAT-IF: Tap map to drop Start (A)';
    } else if (thermEnd == null) {
      promptText = 'Start (A) set • Tap map to drop End (B)';
    } else {
      promptText = '$distText • ${split!.summaryText}';
    }

    return Material(
      color: JetLagColors.midnightNavy.withValues(alpha: 0.94),
      borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        child: Row(
          children: [
            const Icon(
              Icons.thermostat,
              size: 16,
              color: JetLagColors.thermometerYellow,
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                promptText,
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: JetLagColors.cardPureWhite,
                ),
              ),
            ),
            if (thermStart != null)
              TextButton(
                onPressed: onReset,
                style: TextButton.styleFrom(
                  foregroundColor: JetLagColors.thermometerYellow,
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                child: const Text('Reset'),
              ),
            IconButton(
              tooltip: 'Close Thermometer Preview',
              visualDensity: VisualDensity.compact,
              onPressed: onClose,
              icon: const Icon(
                Icons.close,
                size: 16,
                color: JetLagColors.cardPureWhite,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
