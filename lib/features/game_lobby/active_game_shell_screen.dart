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
        RoundQuestion? activeQuestion;
        for (final q in questions) {
          if (q.isPending) {
            activeQuestion = q;
            break;
          }
        }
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
            onHubTap: (hub) => showStopDetailsSheet(context, hub),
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
              if (pushState.activeAlert != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                  child: _ForegroundPushBanner(
                    alert: pushState.activeAlert!,
                    onDismiss: pushCtrl.dismissActiveAlert,
                  ),
                ),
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
                        onCameraViewportChanged: (zoom, bounds) {
                          setState(() {
                            _cameraZoom = zoom;
                            _visibleRegion = bounds;
                          });
                        },
                      ),
                    ),
                    Positioned(
                      top: viewerRound.phase == RoundPhase.endgame ? 48 : 12,
                      left: 12,
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          Material(
                            color: JetLagColors.midnightNavy.withValues(alpha: 0.90),
                            borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                            elevation: 3,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                              onTap: () => showRemainingStationsDrawer(
                                context,
                                allStations: activeStations,
                                cutdown: cutdown,
                                manualStruckIds: _manualStruckStationIds,
                                onToggleManualStrike: (hubId) =>
                                    _toggleManualStrike(session.gameId, roundId, hubId),
                                onZoomToStation: (hub) => _panMapTo(hub.latLng, zoom: 15.0),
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
                          if (hasActiveCutdown)
                            Material(
                              color: _showHatchOverlay
                                  ? JetLagColors.fogOfWarSlate.withValues(alpha: 0.92)
                                  : JetLagColors.midnightNavy.withValues(alpha: 0.78),
                              borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                              elevation: 3,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
                                onTap: () => setState(
                                  () => _showHatchOverlay = !_showHatchOverlay,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 6,
                                  ),
                                  child: Text(
                                    _showHatchOverlay ? 'HATCH: ON' : 'HATCH: OFF',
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
                        ],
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
                    _LiveGpsStatusStrip(
                      trackingState: trackingState,
                      nowEpochMs: localNowMs,
                      pushPermissionDenied:
                          !kIsWeb && pushState.permissionDenied,
                      onEnablePushAlerts: () =>
                          pushCtrl.requestPermissionAndSync(currentUid),
                      onStart: () {
                        setState(() => _userStoppedGps = false);
                        locationCtrl.startTracking(
                          gameId: session.gameId,
                          roundId: roundId,
                          uid: currentUid,
                          isHider: isActuallyHider,
                          isEndgame: viewerRound.phase == RoundPhase.endgame,
                        );
                      },
                      onStop: () {
                        setState(() => _userStoppedGps = true);
                        locationCtrl.stopTracking();
                      },
                      onUpgradeBackground: () =>
                          locationCtrl.requestBackgroundUpgrade(),
                      onFlushOffline: () => locationCtrl.flushPending(),
                    ),
                    const SizedBox(height: 8),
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
                    if (activeQuestion != null) ...[
                      _ActiveQuestionBannerCard(
                        question: activeQuestion,
                        eval: isHider ? activeEval : null,
                        nowEpochMs: serverNowMs,
                        canAnswer: isActuallyHider || isDevHost,
                        onTapAnswer: () => showHiderAnswerSheet(
                          context,
                          gameId: session.gameId,
                          question: activeQuestion!,
                        ),
                        onSendNow: (isActuallyHider || isDevHost)
                            ? () => _runRoundAction(
                                () => ref
                                    .read(questionRepositoryProvider)
                                    .commitAutoSend(
                                      gameId: session.gameId,
                                      questionId: activeQuestion!.questionId,
                                    ),
                              )
                            : null,
                        onHoldAutoSend: (isActuallyHider || isDevHost)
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
                      const SizedBox(height: 8),
                    ],
                    if (_showWhatIfPreview)
                      WhatIfPreviewCard(
                        mode: _whatIfMode,
                        unitSystem: session.unitSystem,
                        selectedRadarMeters: _whatIfRadarMeters,
                        remainingStations: remainingStations,
                        seekerPin: liveSeekerLatLng ?? kMetroVancouverCenter,
                        thermStart: _whatIfThermStart,
                        thermEnd: _whatIfThermEnd,
                        onModeChanged: (m) => setState(() => _whatIfMode = m),
                        onRadarRadiusChanged: (r) =>
                            setState(() => _whatIfRadarMeters = r),
                        onSetThermStart: () => setState(() {
                          _whatIfThermStart =
                              liveSeekerLatLng ?? kMetroVancouverCenter;
                          _whatIfThermEnd = null;
                        }),
                        onSetThermEnd: () => setState(() {
                          _whatIfThermEnd =
                              liveSeekerLatLng ?? kMetroVancouverCenter;
                        }),
                        onClose: () => setState(() => _showWhatIfPreview = false),
                      ),
                    RoundHudBar(
                      session: session,
                      round: viewerRound,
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
                      onPickHidingZone: () async {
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
                            zoom: viewerRound.zoneRadiusMeters >= 900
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
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: () => openInvestigationBookScreen(
                            context,
                            session: session,
                            round: viewerRound,
                            effectiveRole: effectiveRole,
                            isDevHost: isDevHost,
                            liveSeekerLatLng: liveSeekerLatLng,
                            remainingStations: remainingStations,
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: JetLagColors.signalRed,
                            foregroundColor: JetLagColors.cardPureWhite,
                          ),
                          icon: const Icon(Icons.menu_book_outlined, size: 17),
                          label: Text(
                            questions.isEmpty
                                ? 'Investigation Book (Q&A)'
                                : 'Investigation Book (${questions.length})',
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => showRemainingStationsDrawer(
                            context,
                            allStations: activeStations,
                            cutdown: cutdown,
                            manualStruckIds: _manualStruckStationIds,
                            onToggleManualStrike: (hubId) =>
                                _toggleManualStrike(session.gameId, roundId, hubId),
                            onZoomToStation: (hub) => _panMapTo(hub.latLng, zoom: 15.0),
                          ),
                          icon: const Icon(Icons.format_list_bulleted, size: 17),
                          label: Text(
                            'Stations (${remainingStations.length}/${activeStations.length})',
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => setState(
                            () => _showWhatIfPreview = !_showWhatIfPreview,
                          ),
                          icon: const Icon(Icons.pie_chart_outline, size: 17),
                          label: Text(
                            _showWhatIfPreview ? 'Hide What-If' : 'What-If Split',
                          ),
                        ),
                        if (isActuallyHider || isDevHost)
                          OutlinedButton.icon(
                            onPressed: () => showPhotoVaultSheet(
                              context,
                              gameId: session.gameId,
                              roundId: roundId,
                            ),
                            icon: const Icon(
                              Icons.collections_bookmark_outlined,
                              size: 17,
                            ),
                            label: Text(
                              vaultItems.isEmpty
                                  ? 'Photo Vault'
                                  : 'Photo Vault (${vaultItems.length})',
                            ),
                          ),
                      ],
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
      },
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

    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: isOverdue
            ? JetLagColors.signalRed.withValues(alpha: 0.12)
            : JetLagColors.cardPureWhite,
        borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
        border: Border.all(color: accent, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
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
                      'ACTIVE ${question.category.displayName} (${question.askCountForDef}×)',
                      style: GoogleFonts.montserrat(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: JetLagColors.midnightNavy.withValues(alpha: 0.7),
                      ),
                    ),
                    Text(
                      isOverdue
                          ? '${question.title} — Clock Paused (0 Cards)'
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
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                ),
            ],
          ),
          if (!isOverdue && (isReaction || isTrickster || isConfirm)) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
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
                    const SizedBox(height: 6),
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
                            avatar: const Icon(Icons.pause_circle_outline, size: 14),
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
    );
  }
}

class _ForegroundPushBanner extends StatelessWidget {
  const _ForegroundPushBanner({required this.alert, required this.onDismiss});

  final IncomingPushAlert alert;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final isEndgame = alert.isEndgame;
    final bgColor = isEndgame
        ? JetLagColors.signalRed
        : JetLagColors.midnightNavy;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(JetLagRadii.tileRadius),
        boxShadow: const [
          BoxShadow(
            color: Color(0x28000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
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
