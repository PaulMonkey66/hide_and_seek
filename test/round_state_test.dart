import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:hide_and_seek/core/models/area_pack.dart';
import 'package:hide_and_seek/core/models/game_session.dart';
import 'package:hide_and_seek/core/models/region_data.dart';
import 'package:hide_and_seek/core/models/round_question.dart';
import 'package:hide_and_seek/core/models/round_state.dart';
import 'package:hide_and_seek/core/models/transit_data.dart';
import 'package:hide_and_seek/core/models/user_profile.dart';
import 'package:hide_and_seek/core/utils/geo_polygon_utils.dart';
import 'package:hide_and_seek/core/widgets/jetlag_hud/broadcast_timer_card.dart';
import 'package:hide_and_seek/features/area_packs/region_repository.dart';
import 'package:hide_and_seek/features/auth/auth_provider.dart';
import 'package:hide_and_seek/features/game_lobby/active_game_shell_screen.dart';
import 'package:hide_and_seek/features/game_lobby/game_repository.dart';
import 'package:hide_and_seek/features/gameplay/location/location_service.dart';
import 'package:hide_and_seek/features/gameplay/location/offline_breadcrumb_queue.dart';
import 'package:hide_and_seek/features/gameplay/map/game_map_widget.dart';
import 'package:hide_and_seek/features/gameplay/map/gtfs_repository.dart';
import 'package:hide_and_seek/features/gameplay/questions/question_repository.dart';
import 'package:hide_and_seek/features/gameplay/state/round_state_provider.dart';

class _TestRoundGameRepo implements GameRepository {
  _TestRoundGameRepo(this._session, this._areaPack);

  final GameSession _session;
  final AreaPack _areaPack;

  @override
  Stream<List<GameSession>> watchActiveGamesForUser(String uid) =>
      Stream.value([_session]);

  @override
  Stream<GameSession?> watchGame(String gameId) => Stream.value(_session);

  @override
  Future<({String gameId, String roomCode})> createGame({
    required AreaPack areaPack,
    required dynamic cardPack,
    required GameScale scale,
    required String unitSystem,
    required AnsweringPolicy answeringPolicy,
    required bool etaDefaultEnabled,
    bool isDevMode = false,
    required String hostDisplayName,
    String? hostPhotoUrl,
  }) => throw UnimplementedError();

  @override
  Future<({String gameId, String roomCode, bool alreadyJoined})> joinGame({
    required String roomCode,
    required String displayName,
    String? photoUrl,
  }) => throw UnimplementedError();

  @override
  Future<void> updateLobby({
    required String gameId,
    required String action,
    String? targetUid,
    List<String>? rotationOrder,
  }) async {}

  @override
  Future<void> deleteGames(List<String> gameIds) async {}

  @override
  Future<AreaPack?> loadAreaPackSnapshot(String storagePath) async => _areaPack;
}

class _NullLiveLocationRepo implements LiveLocationRepository {
  @override
  Stream<Map<String, LivePlayerLocation>> watchSeekerLocations(String gameId) =>
      Stream.value(const <String, LivePlayerLocation>{});

  @override
  Stream<LivePlayerLocation?> watchHiderPrivateLocation(
    String gameId,
    String hiderUid,
  ) => Stream.value(null);

  @override
  Stream<bool> watchConnected() => Stream.value(true);

  @override
  Future<void> ensureLiveMetaSynced(String gameId) async {}

  @override
  Future<void> setPresenceOnline({
    required String gameId,
    required String uid,
  }) async {}

  @override
  Future<void> publishLiveLocation({
    required String gameId,
    required String roundId,
    required String uid,
    required bool isHider,
    required LocationBreadcrumb breadcrumb,
    bool writeBreadcrumb = true,
  }) async {}

  @override
  Future<void> flushBreadcrumbs({
    required String gameId,
    required String roundId,
    required String uid,
    required bool isHider,
    required List<LocationBreadcrumb> batch,
  }) async {}
}

class _InMemoryRoundRepo implements RoundRepository {
  _InMemoryRoundRepo({
    required this.round,
    this.hiderPrivate,
  });

  RoundState round;
  HiderPrivateState? hiderPrivate;
  final int nowMs = 1_000_000;

  final _roundCtrl = StreamController<RoundState?>.broadcast();
  final _privateCtrl = StreamController<HiderPrivateState?>.broadcast();
  bool seekerSubscribedToPrivate = false;

  @override
  Stream<RoundState?> watchRound(String gameId, String roundId) async* {
    yield round;
    yield* _roundCtrl.stream;
  }

  @override
  Stream<HiderPrivateState?> watchHiderPrivate(
    String gameId,
    String roundId,
  ) async* {
    seekerSubscribedToPrivate = true;
    yield hiderPrivate;
    yield* _privateCtrl.stream;
  }

  @override
  Future<void> setStartStation({
    required String gameId,
    required TransitHub station,
  }) async {
    round = RoundState(
      roundId: round.roundId,
      roundNumber: round.roundNumber,
      hiderUid: round.hiderUid,
      seekerUids: round.seekerUids,
      phase: round.phase,
      scale: round.scale,
      unitSystem: round.unitSystem,
      zoneRadiusMeters: round.zoneRadiusMeters,
      startStationId: station.hubId,
      startStationName: station.name,
      hidingZoneLocked: round.hidingZoneLocked,
      timers: round.timers,
    );
    _roundCtrl.add(round);
  }

  @override
  Future<void> startHiding({required String gameId, int? devDurationSec}) async {}

  @override
  Future<void> lockHidingZone({
    required String gameId,
    required TransitHub station,
    bool autoLocked = false,
  }) async {}

  @override
  Future<void> beginSeeking({
    required String gameId,
    TransitHub? fallbackStation,
  }) async {}

  @override
  Future<void> pauseRound({required String gameId}) async {
    round = RoundState(
      roundId: round.roundId,
      roundNumber: round.roundNumber,
      hiderUid: round.hiderUid,
      seekerUids: round.seekerUids,
      phase: round.phase,
      scale: round.scale,
      unitSystem: round.unitSystem,
      zoneRadiusMeters: round.zoneRadiusMeters,
      startStationId: round.startStationId,
      startStationName: round.startStationName,
      hidingZoneLocked: round.hidingZoneLocked,
      timers: RoundTimers(
        prepStartedAtEpochMs: round.timers.prepStartedAtEpochMs,
        prepEndsAtEpochMs: round.timers.prepEndsAtEpochMs,
        hidingStartedAtEpochMs: round.timers.hidingStartedAtEpochMs,
        hidingEndsAtEpochMs: round.timers.hidingEndsAtEpochMs,
        seekingStartedAtEpochMs: round.timers.seekingStartedAtEpochMs,
        pausedAtEpochMs: nowMs,
        totalPausedSec: round.timers.totalPausedSec,
        seekingPausedSec: round.timers.seekingPausedSec,
      ),
    );
    _roundCtrl.add(round);
  }

  @override
  Future<void> resumeRound({required String gameId}) async {
    round = RoundState(
      roundId: round.roundId,
      roundNumber: round.roundNumber,
      hiderUid: round.hiderUid,
      seekerUids: round.seekerUids,
      phase: round.phase,
      scale: round.scale,
      unitSystem: round.unitSystem,
      zoneRadiusMeters: round.zoneRadiusMeters,
      startStationId: round.startStationId,
      startStationName: round.startStationName,
      hidingZoneLocked: round.hidingZoneLocked,
      timers: RoundTimers(
        prepStartedAtEpochMs: round.timers.prepStartedAtEpochMs,
        prepEndsAtEpochMs: round.timers.prepEndsAtEpochMs,
        hidingStartedAtEpochMs: round.timers.hidingStartedAtEpochMs,
        hidingEndsAtEpochMs: round.timers.hidingEndsAtEpochMs,
        seekingStartedAtEpochMs: round.timers.seekingStartedAtEpochMs,
        pausedAtEpochMs: null,
        totalPausedSec: round.timers.totalPausedSec + 30,
        seekingPausedSec: round.timers.seekingPausedSec + 30,
      ),
    );
    _roundCtrl.add(round);
  }

  @override
  Future<void> triggerEndgame({required String gameId}) async {
    round = RoundState(
      roundId: round.roundId,
      roundNumber: round.roundNumber,
      hiderUid: round.hiderUid,
      seekerUids: round.seekerUids,
      phase: RoundPhase.endgame,
      scale: round.scale,
      unitSystem: round.unitSystem,
      zoneRadiusMeters: round.zoneRadiusMeters,
      startStationId: round.startStationId,
      startStationName: round.startStationName,
      hidingZoneLocked: round.hidingZoneLocked,
      timers: RoundTimers(
        prepStartedAtEpochMs: round.timers.prepStartedAtEpochMs,
        prepEndsAtEpochMs: round.timers.prepEndsAtEpochMs,
        hidingStartedAtEpochMs: round.timers.hidingStartedAtEpochMs,
        hidingEndsAtEpochMs: round.timers.hidingEndsAtEpochMs,
        seekingStartedAtEpochMs: round.timers.seekingStartedAtEpochMs,
        endgameStartedAtEpochMs: nowMs,
        totalPausedSec: round.timers.totalPausedSec,
        seekingPausedSec: round.timers.seekingPausedSec,
      ),
    );
    _roundCtrl.add(round);
  }

  @override
  Future<void> markFound({required String gameId}) async {}

  @override
  Future<void> abandonGame({required String gameId}) async {}

  @override
  Future<void> devSetPhase({
    required String gameId,
    required RoundPhase targetPhase,
    int? devDurationSec,
  }) async {
    round = RoundState(
      roundId: round.roundId,
      roundNumber: round.roundNumber,
      hiderUid: round.hiderUid,
      seekerUids: round.seekerUids,
      phase: targetPhase,
      scale: round.scale,
      unitSystem: round.unitSystem,
      zoneRadiusMeters: round.zoneRadiusMeters,
      startStationId: round.startStationId,
      startStationName: round.startStationName,
      hidingZoneLocked: round.hidingZoneLocked,
      timers: RoundTimers(
        prepStartedAtEpochMs: nowMs,
        prepEndsAtEpochMs: nowMs + 600_000,
        hidingStartedAtEpochMs: targetPhase == RoundPhase.prep ? null : nowMs,
        hidingEndsAtEpochMs:
            targetPhase == RoundPhase.hiding ? nowMs + (devDurationSec ?? 60) * 1000 : null,
        seekingStartedAtEpochMs:
            (targetPhase == RoundPhase.seeking ||
                    targetPhase == RoundPhase.endgame ||
                    targetPhase == RoundPhase.found)
                ? nowMs
                : null,
        totalPausedSec: 0,
        seekingPausedSec: 0,
      ),
    );
    _roundCtrl.add(round);
  }

  @override
  Future<void> devSwapRole({
    required String gameId,
    required String targetUid,
  }) async {}

  @override
  Future<void> devExpireTimer({required String gameId}) async {}

  @override
  Future<void> devClearZone({required String gameId}) async {}

  @override
  Future<void> devResetRound({required String gameId}) async {}

  @override
  Future<void> devTestPush({required String gameId, int delaySec = 0}) async {}

  Future<void> dispose() async {
    await _roundCtrl.close();
    await _privateCtrl.close();
  }
}

class _FakeRegionRepo implements RegionRepository {
  @override
  Future<RegionData?> loadRegion(String regionId) async => const RegionData(
    regionId: 'lower_mainland_bc',
    name: 'Lower Mainland, BC',
    country: 'CA',
    storagePath: 'regions/lower_mainland_bc/gtfs_normalized.json',
    updatedAtUtc: '2026-12-15T00:00:00Z',
    elevationGrid: ElevationGrid(
      minLat: 49.0,
      maxLat: 49.5,
      minLng: -123.3,
      maxLng: -122.4,
      rows: 2,
      cols: 2,
      valuesM: [0, 10, 20, 30],
    ),
    municipalities: [
      AdminBoundary(
        id: 'muni_north_vancouver',
        name: 'North Vancouver',
        adminLevel: 8,
        center: LatLng(49.32, -123.07),
        bbox: GeoBounds(minLat: 49.30, maxLat: 49.34, minLng: -123.10, maxLng: -123.04),
        rings: [
          GeoRing(
            points: [
              LatLng(49.30, -123.10),
              LatLng(49.34, -123.10),
              LatLng(49.34, -123.04),
              LatLng(49.30, -123.04),
            ],
          ),
        ],
      ),
    ],
    neighborhoods: [],
    landmasses: [],
    defaultPois: [],
  );
}

class _FakeGtfsRepo implements GtfsRepository {
  @override
  Future<GtfsDataset> loadLowerMainland() async => const GtfsDataset(
    regionId: 'lower_mainland_bc',
    displayName: 'Lower Mainland, BC',
    attribution: 'TransLink',
    generatedAtUtc: '2026-12-15T00:00:00Z',
    routes: [],
    hubs: [
      TransitHub(
        hubId: 'hub_lonsdale',
        name: 'Lonsdale Quay',
        lat: 49.3105,
        lng: -123.0835,
        primaryTier: TransitTier.railFerry,
        tiers: [TransitTier.railFerry],
        routeIds: ['r_seabus'],
        routeShortNames: ['SeaBus'],
        childStopIds: ['54471'],
        peakOnly: false,
        nameLength: 13,
        elevationM: 5.0,
      ),
    ],
  );
}

class _StaticAuthRepo implements AuthRepository {
  _StaticAuthRepo(this.profile);

  final UserProfile profile;

  @override
  Stream<UserProfile?> watchSignedInUser() => Stream.value(profile);

  @override
  Future<UserProfile> signInWithGoogle() => throw UnimplementedError();

  @override
  Future<UserProfile> signInWithApple() => throw UnimplementedError();

  @override
  Future<void> signOut() async {}
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('computeRoundClock & helpers', () {
    test('formats HH:MM:SS cleanly including >24h runs', () {
      expect(formatBroadcastClock(const Duration(seconds: 0)), '00:00:00');
      expect(
        formatBroadcastClock(const Duration(hours: 1, minutes: 5, seconds: 9)),
        '01:05:09',
      );
      expect(
        formatBroadcastClock(const Duration(hours: 13, minutes: 9, seconds: 28)),
        '13:09:28',
      );
    });

    test('computes metric & imperial whole-number zone radii', () {
      expect(defaultZoneRadiusMeters(GameScale.small, 'metric'), 500);
      expect(defaultZoneRadiusMeters(GameScale.medium, 'metric'), 500);
      expect(defaultZoneRadiusMeters(GameScale.large, 'metric'), 1000);
      expect(defaultZoneRadiusMeters(GameScale.small, 'imperial'), 402);
      expect(defaultZoneRadiusMeters(GameScale.large, 'imperial'), 805);
    });

    test('freezes hiding countdown during pause and subtracts seekingPausedSec', () {
      const hidingRound = RoundState(
        roundId: 'round_1',
        roundNumber: 1,
        hiderUid: 'u_hider',
        seekerUids: ['u_seeker'],
        phase: RoundPhase.hiding,
        scale: GameScale.small,
        unitSystem: 'metric',
        zoneRadiusMeters: 500,
        timers: RoundTimers(
          prepStartedAtEpochMs: 900_000,
          prepEndsAtEpochMs: 1_500_000,
          hidingStartedAtEpochMs: 1_000_000,
          hidingEndsAtEpochMs: 1_060_000,
          pausedAtEpochMs: 1_020_000,
          totalPausedSec: 15,
        ),
      );

      final pausedSnap = computeRoundClock(
        round: hidingRound,
        serverNowEpochMs: 1_055_000,
      );
      expect(pausedSnap.isPaused, isTrue);
      // Remaining frozen at 1,060,000 - 1,020,000 = 40s even though serverNow is 1,055,000.
      expect(pausedSnap.formattedClock, '00:00:40');
      expect(pausedSnap.totalPausedSec, 15 + 35);

      const seekingRound = RoundState(
        roundId: 'round_1',
        roundNumber: 1,
        hiderUid: 'u_hider',
        seekerUids: ['u_seeker'],
        phase: RoundPhase.seeking,
        scale: GameScale.small,
        unitSystem: 'metric',
        zoneRadiusMeters: 500,
        timers: RoundTimers(
          prepStartedAtEpochMs: 900_000,
          prepEndsAtEpochMs: 1_500_000,
          seekingStartedAtEpochMs: 1_000_000,
          totalPausedSec: 120,
          seekingPausedSec: 120,
        ),
      );

      final seekingSnap = computeRoundClock(
        round: seekingRound,
        serverNowEpochMs: 1_480_000,
      );
      // Elapsed 480s minus 120s seeking pause = 360s = 00:06:00
      expect(seekingSnap.formattedClock, '00:06:00');
      expect(seekingSnap.liveHidingSec, 360);
    });

    test('findNearestStation picks closest hub', () {
      const hubs = [
        TransitHub(
          hubId: 'a',
          name: 'Far',
          lat: 49.40,
          lng: -123.20,
          primaryTier: TransitTier.railFerry,
          tiers: [TransitTier.railFerry],
          routeIds: [],
          routeShortNames: [],
          childStopIds: ['1'],
          peakOnly: false,
          nameLength: 3,
        ),
        TransitHub(
          hubId: 'b',
          name: 'Near',
          lat: 49.3105,
          lng: -123.0835,
          primaryTier: TransitTier.railFerry,
          tiers: [TransitTier.railFerry],
          routeIds: [],
          routeShortNames: [],
          childStopIds: ['2'],
          peakOnly: false,
          nameLength: 4,
        ),
      ];
      final picked = findNearestStation(const LatLng(49.3100, -123.0830), hubs);
      expect(picked?.hubId, 'b');
    });
  });

  group('BroadcastTimerCard & ActiveGameShellScreen Step 11 widgets', () {
    testWidgets('BroadcastTimerCard displays tabular HH:MM:SS and 1st/2nd/3rd badges', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: BroadcastTimerCard(
                clockSnapshot: RoundClockSnapshot(
                  phase: RoundPhase.seeking,
                  primaryDuration: Duration(hours: 8, minutes: 56, seconds: 35),
                  formattedClock: '08:56:35',
                  isCountdown: false,
                  isPaused: false,
                  isExpired: false,
                  liveHidingSec: 32195,
                  pausedThisSessionSec: 0,
                  totalPausedSec: 0,
                ),
                activeHiderUid: 'u_hider',
                standings: [
                  BroadcastStandingRow(
                    rank: 1,
                    uid: 'u_1',
                    displayName: 'Sam',
                    totalSec: 47368,
                    isLiveHider: false,
                  ),
                  BroadcastStandingRow(
                    rank: 2,
                    uid: 'u_2',
                    displayName: 'Adam',
                    totalSec: 40892,
                    isLiveHider: false,
                  ),
                  BroadcastStandingRow(
                    rank: 3,
                    uid: 'u_hider',
                    displayName: 'Ben',
                    totalSec: 32195,
                    isLiveHider: true,
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      // Main clock shows active Hider once; only other completed runs stack below.
      expect(find.text('08:56:35'), findsOneWidget);
      expect(find.text('13:09:28'), findsOneWidget);
      expect(find.text('11:21:32'), findsOneWidget);

      final mainText = tester.widget<Text>(find.text('08:56:35'));
      expect(
        mainText.style?.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
    });

    GameSession buildSession() => const GameSession(
      gameId: 'g_1',
      roomCode: 'H9M2K7',
      hostUid: 'u_hider',
      status: GameStatus.active,
      phase: 'hiding',
      roundNumber: 1,
      currentRoundId: 'round_1',
      scale: GameScale.small,
      unitSystem: 'metric',
      etaDefaultEnabled: false,
      answeringPolicy: AnsweringPolicy(),
      currentHiderUid: 'u_hider',
      playerUids: ['u_hider', 'u_seeker'],
      rotationOrder: ['u_hider', 'u_seeker'],
      players: [
        GamePlayer(
          uid: 'u_hider',
          displayName: 'Scott',
          role: PlayerRole.hider,
          joinedAtEpochMs: 1,
        ),
        GamePlayer(
          uid: 'u_seeker',
          displayName: 'Sarah',
          role: PlayerRole.seeker,
          joinedAtEpochMs: 2,
        ),
      ],
      areaPackSummary: AreaPackSummary(
        sourcePackId: 'pack_ns',
        name: 'North Shore Only',
        regionId: 'lower_mainland_bc',
        stationCount: 1,
        areaSqKm: 120,
        municipalityCount: 1,
        poiCount: 0,
      ),
      cardPackSummary: CardPackSummary(
        sourcePackId: 'cards_1',
        name: 'Base + Expansion 1',
        includesExpansion1: true,
        totalCardCopies: 180,
      ),
      snapshotPaths: GameSnapshotPaths(
        areaPackPath: 'games/g_1/snapshots/area_pack.json',
        cardPackPath: 'games/g_1/snapshots/card_pack.json',
      ),
    );

    testWidgets(
      'Hider sees private Hiding Zone circle and locked station; Pause/Resume toggles cleanly',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(412, 915));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final region = (await _FakeRegionRepo().loadRegion('lower_mainland_bc'))!;
        final areaPack = AreaPackTemplates.northShoreOnly(
          ownerUid: 'u_hider',
          region: region,
        );
        final roundRepo = _InMemoryRoundRepo(
          round: const RoundState(
            roundId: 'round_1',
            roundNumber: 1,
            hiderUid: 'u_hider',
            seekerUids: ['u_seeker'],
            phase: RoundPhase.hiding,
            scale: GameScale.small,
            unitSystem: 'metric',
            zoneRadiusMeters: 500,
            hidingZoneLocked: true,
            timers: RoundTimers(
              prepStartedAtEpochMs: 900_000,
              prepEndsAtEpochMs: 1_500_000,
              hidingStartedAtEpochMs: 990_000,
              hidingEndsAtEpochMs: 1_050_000,
            ),
          ),
          hiderPrivate: const HiderPrivateState(
            hiderUid: 'u_hider',
            chosenStationId: 'hub_lonsdale',
            chosenStationName: 'Lonsdale Quay',
            zoneCenterLat: 49.3105,
            zoneCenterLng: -123.0835,
            zoneRadiusMeters: 500,
          ),
        );
        addTearDown(roundRepo.dispose);

        GameMapSurfaceConfig? capturedConfig;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authRepositoryProvider.overrideWithValue(
                _StaticAuthRepo(
                  const UserProfile(
                    uid: 'u_hider',
                    displayName: 'Scott',
                    email: 'scott@example.com',
                    providerIds: ['google.com'],
                  ),
                ),
              ),
              gameRepositoryProvider.overrideWithValue(
                _TestRoundGameRepo(buildSession(), areaPack),
              ),
              regionRepositoryProvider.overrideWithValue(_FakeRegionRepo()),
              gtfsRepositoryProvider.overrideWithValue(_FakeGtfsRepo()),
              roundRepositoryProvider.overrideWithValue(roundRepo),
              roundQuestionsProvider.overrideWith(
                (ref, k) => Stream.value(const <RoundQuestion>[]),
              ),
              hiderVaultProvider.overrideWith(
                (ref, k) => Stream.value(const <VaultPhotoItem>[]),
              ),
              liveLocationRepositoryProvider.overrideWithValue(
                _NullLiveLocationRepo(),
              ),
              serverClockOffsetProvider.overrideWith((ref) => Stream.value(0)),
              clockTickEpochMsProvider.overrideWith(
                (ref) => Stream.value(1_000_000),
              ),
              unclutteredMapStyleProvider.overrideWith((ref) => '[]'),
              gameMapSurfaceBuilderProvider.overrideWithValue((context, cfg) {
                capturedConfig = cfg;
                return const ColoredBox(color: Color(0xFF9EC6DC));
              }),
            ],
            child: const MaterialApp(
              home: ActiveGameShellScreen(gameId: 'g_1'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(capturedConfig, isNotNull);
        expect(capturedConfig!.circles.length, 1);
        expect(
          capturedConfig!.circles.first.circleId.value,
          'hider_zone_circle',
        );
        expect(capturedConfig!.circles.first.radius, 500);
        expect(capturedConfig!.circles.first.strokeWidth, 3);
        expect(find.textContaining('Lonsdale Quay'), findsWidgets);
        // Single active broadcast clock on screen (not duplicated inside RoundHudBar).
        expect(find.text('00:00:50'), findsOneWidget);
        expect(find.text('HIDING'), findsOneWidget);

        await tester.tap(find.byKey(const Key('dock_expand_toggle')));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Pause / Rest'),
          150,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.ensureVisible(find.text('Pause / Rest'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Pause / Rest'));
        await tester.pumpAndSettle();

        expect(find.text('Resume Round'), findsOneWidget);
      },
    );

    testWidgets(
      'Endgame highlights Hiding Zone circle and shows ENDGAME map banner for Hider',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(412, 915));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final region = (await _FakeRegionRepo().loadRegion('lower_mainland_bc'))!;
        final areaPack = AreaPackTemplates.northShoreOnly(
          ownerUid: 'u_hider',
          region: region,
        );
        final roundRepo = _InMemoryRoundRepo(
          round: const RoundState(
            roundId: 'round_1',
            roundNumber: 1,
            hiderUid: 'u_hider',
            seekerUids: ['u_seeker'],
            phase: RoundPhase.seeking,
            scale: GameScale.small,
            unitSystem: 'metric',
            zoneRadiusMeters: 500,
            hidingZoneLocked: true,
            timers: RoundTimers(
              prepStartedAtEpochMs: 900_000,
              prepEndsAtEpochMs: 1_500_000,
              seekingStartedAtEpochMs: 970_000,
            ),
          ),
          hiderPrivate: const HiderPrivateState(
            hiderUid: 'u_hider',
            chosenStationId: 'hub_lonsdale',
            chosenStationName: 'Lonsdale Quay',
            zoneCenterLat: 49.3105,
            zoneCenterLng: -123.0835,
            zoneRadiusMeters: 500,
          ),
        );
        addTearDown(roundRepo.dispose);

        GameMapSurfaceConfig? capturedConfig;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authRepositoryProvider.overrideWithValue(
                _StaticAuthRepo(
                  const UserProfile(
                    uid: 'u_hider',
                    displayName: 'Scott',
                    email: 'scott@example.com',
                    providerIds: ['google.com'],
                  ),
                ),
              ),
              gameRepositoryProvider.overrideWithValue(
                _TestRoundGameRepo(buildSession(), areaPack),
              ),
              regionRepositoryProvider.overrideWithValue(_FakeRegionRepo()),
              gtfsRepositoryProvider.overrideWithValue(_FakeGtfsRepo()),
              roundRepositoryProvider.overrideWithValue(roundRepo),
              roundQuestionsProvider.overrideWith(
                (ref, k) => Stream.value(const <RoundQuestion>[]),
              ),
              hiderVaultProvider.overrideWith(
                (ref, k) => Stream.value(const <VaultPhotoItem>[]),
              ),
              liveLocationRepositoryProvider.overrideWithValue(
                _NullLiveLocationRepo(),
              ),
              serverClockOffsetProvider.overrideWith((ref) => Stream.value(0)),
              clockTickEpochMsProvider.overrideWith(
                (ref) => Stream.value(1_000_000),
              ),
              unclutteredMapStyleProvider.overrideWith((ref) => '[]'),
              gameMapSurfaceBuilderProvider.overrideWithValue((context, cfg) {
                capturedConfig = cfg;
                return const ColoredBox(color: Color(0xFF9EC6DC));
              }),
            ],
            child: const MaterialApp(
              home: ActiveGameShellScreen(gameId: 'g_1'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(capturedConfig!.circles.first.strokeWidth, 3);
        expect(find.text('SEEKING'), findsOneWidget);

        await tester.tap(find.byKey(const Key('dock_expand_toggle')));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Seekers Entered Zone (Start Endgame)'),
          150,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.ensureVisible(
          find.text('Seekers Entered Zone (Start Endgame)'),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Seekers Entered Zone (Start Endgame)'));
        await tester.pumpAndSettle();

        expect(capturedConfig!.circles.first.strokeWidth, 5);
        expect(find.text('ENDGAME — STAY INSIDE ZONE'), findsOneWidget);
        expect(find.text('ENDGAME'), findsWidgets);
      },
    );

    testWidgets(
      'Seeker view never renders Hiding Zone circle or leaks locked station name',
      (tester) async {
        final region = (await _FakeRegionRepo().loadRegion('lower_mainland_bc'))!;
        final areaPack = AreaPackTemplates.northShoreOnly(
          ownerUid: 'u_hider',
          region: region,
        );
        final roundRepo = _InMemoryRoundRepo(
          round: const RoundState(
            roundId: 'round_1',
            roundNumber: 1,
            hiderUid: 'u_hider',
            seekerUids: ['u_seeker'],
            phase: RoundPhase.hiding,
            scale: GameScale.small,
            unitSystem: 'metric',
            zoneRadiusMeters: 500,
            hidingZoneLocked: true,
            timers: RoundTimers(
              prepStartedAtEpochMs: 900_000,
              prepEndsAtEpochMs: 1_500_000,
              hidingStartedAtEpochMs: 990_000,
              hidingEndsAtEpochMs: 1_050_000,
            ),
          ),
          hiderPrivate: const HiderPrivateState(
            hiderUid: 'u_hider',
            chosenStationId: 'hub_lonsdale',
            chosenStationName: 'Lonsdale Quay',
            zoneCenterLat: 49.3105,
            zoneCenterLng: -123.0835,
            zoneRadiusMeters: 500,
          ),
        );
        addTearDown(roundRepo.dispose);

        GameMapSurfaceConfig? capturedConfig;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authRepositoryProvider.overrideWithValue(
                _StaticAuthRepo(
                  const UserProfile(
                    uid: 'u_seeker',
                    displayName: 'Sarah',
                    email: 'sarah@example.com',
                    providerIds: ['apple.com'],
                  ),
                ),
              ),
              gameRepositoryProvider.overrideWithValue(
                _TestRoundGameRepo(buildSession(), areaPack),
              ),
              regionRepositoryProvider.overrideWithValue(_FakeRegionRepo()),
              gtfsRepositoryProvider.overrideWithValue(_FakeGtfsRepo()),
              roundRepositoryProvider.overrideWithValue(roundRepo),
              roundQuestionsProvider.overrideWith(
                (ref, k) => Stream.value(const <RoundQuestion>[]),
              ),
              hiderVaultProvider.overrideWith(
                (ref, k) => Stream.value(const <VaultPhotoItem>[]),
              ),
              liveLocationRepositoryProvider.overrideWithValue(
                _NullLiveLocationRepo(),
              ),
              serverClockOffsetProvider.overrideWith((ref) => Stream.value(0)),
              clockTickEpochMsProvider.overrideWith(
                (ref) => Stream.value(1_000_000),
              ),
              unclutteredMapStyleProvider.overrideWith((ref) => '[]'),
              gameMapSurfaceBuilderProvider.overrideWithValue((context, cfg) {
                capturedConfig = cfg;
                return const ColoredBox(color: Color(0xFF9EC6DC));
              }),
            ],
            child: const MaterialApp(
              home: ActiveGameShellScreen(gameId: 'g_1'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(roundRepo.seekerSubscribedToPrivate, isFalse);
        expect(capturedConfig!.circles, isEmpty);
        expect(find.textContaining('Lonsdale Quay'), findsNothing);
        expect(find.byIcon(Icons.build_circle_outlined), findsNothing);
        expect(
          find.text('Hiding Zone Locked (private to Hider).'),
          findsOneWidget,
        );
      },
    );

    test('GameSession enforces 24h lobby expiry and solo dev start rules', () {
      const nowMs = 10_000_000_000;
      const baseSummary = AreaPackSummary(
        sourcePackId: 'ns',
        name: 'North Shore',
        regionId: 'lower_mainland_bc',
        stationCount: 1,
        areaSqKm: 100,
        municipalityCount: 1,
        poiCount: 0,
      );
      const cardSummary = CardPackSummary(
        sourcePackId: 'c1',
        name: 'Base',
        includesExpansion1: false,
        totalCardCopies: 100,
      );
      const paths = GameSnapshotPaths(areaPackPath: 'a', cardPackPath: 'c');
      const soloPlayer = [
        GamePlayer(
          uid: 'u_host',
          displayName: 'Scott',
          role: PlayerRole.hider,
          joinedAtEpochMs: 1,
        ),
      ];

      final normalSolo = GameSession(
        gameId: 'g_norm',
        roomCode: 'AAAAAA',
        hostUid: 'u_host',
        status: GameStatus.lobby,
        phase: 'lobby',
        roundNumber: 1,
        scale: GameScale.small,
        unitSystem: 'metric',
        etaDefaultEnabled: false,
        isDevMode: false,
        answeringPolicy: AnsweringPolicy(),
        currentHiderUid: 'u_host',
        playerUids: ['u_host'],
        rotationOrder: ['u_host'],
        players: soloPlayer,
        areaPackSummary: baseSummary,
        cardPackSummary: cardSummary,
        snapshotPaths: paths,
        updatedAtEpochMs: nowMs - const Duration(hours: 25).inMilliseconds,
      );
      expect(normalSolo.canStart, isFalse);
      expect(normalSolo.isVisibleOnHome(nowEpochMs: nowMs), isFalse);

      final devSolo = GameSession(
        gameId: 'g_dev',
        roomCode: 'BBBBBB',
        hostUid: 'u_host',
        status: GameStatus.lobby,
        phase: 'lobby',
        roundNumber: 1,
        scale: GameScale.small,
        unitSystem: 'metric',
        etaDefaultEnabled: false,
        isDevMode: true,
        answeringPolicy: AnsweringPolicy(),
        currentHiderUid: 'u_host',
        playerUids: ['u_host'],
        rotationOrder: ['u_host'],
        players: soloPlayer,
        areaPackSummary: baseSummary,
        cardPackSummary: cardSummary,
        snapshotPaths: paths,
        updatedAtEpochMs: nowMs - const Duration(hours: 2).inMilliseconds,
      );
      expect(devSolo.canStart, isTrue);
      expect(devSolo.isVisibleOnHome(nowEpochMs: nowMs), isTrue);
    });

    testWidgets(
      'Host Dev Tools toggles Preview as Seeker and rewinds step cleanly',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(412, 915));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final region = (await _FakeRegionRepo().loadRegion('lower_mainland_bc'))!;
        final areaPack = AreaPackTemplates.northShoreOnly(
          ownerUid: 'u_hider',
          region: region,
        );
        final roundRepo = _InMemoryRoundRepo(
          round: const RoundState(
            roundId: 'round_1',
            roundNumber: 1,
            hiderUid: 'u_hider',
            seekerUids: ['u_seeker'],
            phase: RoundPhase.seeking,
            scale: GameScale.small,
            unitSystem: 'metric',
            zoneRadiusMeters: 500,
            hidingZoneLocked: true,
            timers: RoundTimers(
              prepStartedAtEpochMs: 900_000,
              prepEndsAtEpochMs: 1_500_000,
              seekingStartedAtEpochMs: 970_000,
            ),
          ),
          hiderPrivate: const HiderPrivateState(
            hiderUid: 'u_hider',
            chosenStationId: 'hub_lonsdale',
            chosenStationName: 'Lonsdale Quay',
            zoneCenterLat: 49.3105,
            zoneCenterLng: -123.0835,
            zoneRadiusMeters: 500,
          ),
        );
        addTearDown(roundRepo.dispose);

        final devSession = GameSession(
          gameId: 'g_dev_1',
          roomCode: 'DEV123',
          hostUid: 'u_hider',
          status: GameStatus.active,
          phase: 'seeking',
          roundNumber: 1,
          currentRoundId: 'round_1',
          scale: GameScale.small,
          unitSystem: 'metric',
          etaDefaultEnabled: false,
          isDevMode: true,
          answeringPolicy: const AnsweringPolicy(),
          currentHiderUid: 'u_hider',
          playerUids: const ['u_hider', 'u_seeker'],
          rotationOrder: const ['u_hider', 'u_seeker'],
          players: buildSession().players,
          areaPackSummary: buildSession().areaPackSummary,
          cardPackSummary: buildSession().cardPackSummary,
          snapshotPaths: buildSession().snapshotPaths,
        );

        GameMapSurfaceConfig? capturedConfig;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authRepositoryProvider.overrideWithValue(
                _StaticAuthRepo(
                  const UserProfile(
                    uid: 'u_hider',
                    displayName: 'Scott',
                    email: 'scott@example.com',
                    providerIds: ['google.com'],
                  ),
                ),
              ),
              gameRepositoryProvider.overrideWithValue(
                _TestRoundGameRepo(devSession, areaPack),
              ),
              regionRepositoryProvider.overrideWithValue(_FakeRegionRepo()),
              gtfsRepositoryProvider.overrideWithValue(_FakeGtfsRepo()),
              roundRepositoryProvider.overrideWithValue(roundRepo),
              roundQuestionsProvider.overrideWith(
                (ref, k) => Stream.value(const <RoundQuestion>[]),
              ),
              hiderVaultProvider.overrideWith(
                (ref, k) => Stream.value(const <VaultPhotoItem>[]),
              ),
              liveLocationRepositoryProvider.overrideWithValue(
                _NullLiveLocationRepo(),
              ),
              serverClockOffsetProvider.overrideWith((ref) => Stream.value(0)),
              clockTickEpochMsProvider.overrideWith(
                (ref) => Stream.value(1_000_000),
              ),
              unclutteredMapStyleProvider.overrideWith((ref) => '[]'),
              gameMapSurfaceBuilderProvider.overrideWithValue((context, cfg) {
                capturedConfig = cfg;
                return const ColoredBox(color: Color(0xFF9EC6DC));
              }),
            ],
            child: const MaterialApp(
              home: ActiveGameShellScreen(gameId: 'g_dev_1'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(capturedConfig!.circles.length, 1);
        expect(find.byIcon(Icons.build_circle_outlined), findsOneWidget);

        // Open Host Dev Tools and toggle Preview as Seeker.
        await tester.tap(find.byIcon(Icons.build_circle_outlined));
        await tester.pumpAndSettle();
        expect(find.text('HOST DEV TOOLS'), findsOneWidget);
        await tester.tap(find.text('Preview as Seeker (Local Only)'));
        await tester.pumpAndSettle();

        expect(capturedConfig!.circles, isEmpty);
        expect(find.textContaining('Lonsdale Quay'), findsNothing);
        expect(find.text('PREVIEWING AS SEEKER (Local Only)'), findsOneWidget);

        // Reopen Host Dev Tools and tap 1 Prep pill to rewind back to Prep.
        await tester.tap(find.byIcon(Icons.build_circle_outlined));
        await tester.pumpAndSettle();
        await tester.tap(find.text('1 Prep'));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.text('PREP'),
          ),
          findsOneWidget,
        );
      },
    );
  });
}
