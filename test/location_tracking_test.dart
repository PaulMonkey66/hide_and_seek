import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hide_and_seek/core/models/area_pack.dart';
import 'package:hide_and_seek/core/models/game_session.dart';
import 'package:hide_and_seek/core/models/region_data.dart';
import 'package:hide_and_seek/core/models/round_question.dart';
import 'package:hide_and_seek/core/models/round_state.dart';
import 'package:hide_and_seek/core/models/transit_data.dart';
import 'package:hide_and_seek/core/models/user_profile.dart';
import 'package:hide_and_seek/core/utils/geo_polygon_utils.dart';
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
import 'package:google_maps_flutter/google_maps_flutter.dart';

class _FakeLiveLocationRepo implements LiveLocationRepository {
  _FakeLiveLocationRepo({
    this.seekers = const <String, LivePlayerLocation>{},
    this.hiderLoc,
  });

  final Map<String, LivePlayerLocation> seekers;
  final LivePlayerLocation? hiderLoc;
  bool subscribedToHiderPrivate = false;
  final List<List<LocationBreadcrumb>> flushedBatches = [];
  final List<
      ({String uid, bool isHider, LocationBreadcrumb crumb, bool writeBreadcrumb})
  >
  publishedPings = [];

  @override
  Stream<Map<String, LivePlayerLocation>> watchSeekerLocations(
    String gameId,
  ) => Stream.value(seekers);

  @override
  Stream<LivePlayerLocation?> watchHiderPrivateLocation(
    String gameId,
    String hiderUid,
  ) {
    subscribedToHiderPrivate = true;
    return Stream.value(hiderLoc);
  }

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
  }) async {
    publishedPings.add((
      uid: uid,
      isHider: isHider,
      crumb: breadcrumb,
      writeBreadcrumb: writeBreadcrumb,
    ));
  }

  @override
  Future<void> flushBreadcrumbs({
    required String gameId,
    required String roundId,
    required String uid,
    required bool isHider,
    required List<LocationBreadcrumb> batch,
  }) async {
    flushedBatches.add(batch);
  }
}

class _FakeGameRepo implements GameRepository {
  _FakeGameRepo(this._session, this._areaPack);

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

class _FakeRoundRepo implements RoundRepository {
  _FakeRoundRepo(this.round);

  final RoundState round;

  @override
  Stream<RoundState?> watchRound(String gameId, String roundId) =>
      Stream.value(round);

  @override
  Stream<HiderPrivateState?> watchHiderPrivate(String gameId, String roundId) =>
      Stream.value(null);

  @override
  Future<void> setStartStation({
    required String gameId,
    required TransitHub station,
  }) async {}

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
  Future<void> pauseRound({required String gameId}) async {}

  @override
  Future<void> resumeRound({required String gameId}) async {}

  @override
  Future<void> triggerEndgame({required String gameId}) async {}

  @override
  Future<void> markFound({required String gameId}) async {}

  @override
  Future<void> abandonGame({required String gameId}) async {}

  @override
  Future<void> devSetPhase({
    required String gameId,
    required RoundPhase targetPhase,
    int? devDurationSec,
  }) async {}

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
}

class _FakeAuthRepo implements AuthRepository {
  _FakeAuthRepo(this.profile);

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
        id: 'muni_nv',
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
    hubs: [],
  );
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Step 12 Live GPS throttling & OfflineBreadcrumbQueue', () {
    test('throttles real-time live pins (2s/3m normal, 1s/2m Endgame) separately from replay breadcrumbs (10s/25m, 5s/10m)', () {
      const last = LivePlayerLocation(
        uid: 'u1',
        lat: 49.2827,
        lng: -123.1207,
        speedMps: 1.4,
        heading: 0,
        accuracyM: 5,
        updatedAtEpochMs: 100_000,
        role: 'seeker',
      );

      // Live pin: < 2s & < 3m in normal mode -> skipped.
      expect(
        shouldPublishLocationPing(
          lastSent: last,
          lat: 49.28271,
          lng: -123.12071,
          nowEpochMs: 101_200,
          isEndgame: false,
        ),
        isFalse,
      );

      // Live pin: >= 1s (1.2s) in Endgame -> publishes!
      expect(
        shouldPublishLocationPing(
          lastSent: last,
          lat: 49.28271,
          lng: -123.12071,
          nowEpochMs: 101_200,
          isEndgame: true,
        ),
        isTrue,
      );

      // Live pin: >= 2s (2.2s) in normal mode -> publishes!
      expect(
        shouldPublishLocationPing(
          lastSent: last,
          lat: 49.28271,
          lng: -123.12071,
          nowEpochMs: 102_200,
          isEndgame: false,
        ),
        isTrue,
      );

      // Live pin: moved ~11m (< 25m) within 500ms in normal mode -> publishes (> 3m)!
      expect(
        shouldPublishLocationPing(
          lastSent: last,
          lat: 49.2828,
          lng: -123.1207,
          nowEpochMs: 100_500,
          isEndgame: false,
        ),
        isTrue,
      );

      // Replay breadcrumb: 6s elapsed & moved ~11m in normal mode (< 10s, < 25m) -> skipped.
      expect(
        shouldRecordBreadcrumb(
          lastRecorded: last,
          lat: 49.2828,
          lng: -123.1207,
          nowEpochMs: 106_000,
          isEndgame: false,
        ),
        isFalse,
      );

      // Replay breadcrumb: 6s elapsed in Endgame (>= 5s) -> recorded!
      expect(
        shouldRecordBreadcrumb(
          lastRecorded: last,
          lat: 49.28271,
          lng: -123.12071,
          nowEpochMs: 106_000,
          isEndgame: true,
        ),
        isTrue,
      );

      // Replay breadcrumb: moved > 25m (~33m) in normal mode within 2s -> recorded!
      expect(
        shouldRecordBreadcrumb(
          lastRecorded: last,
          lat: 49.2830,
          lng: -123.1207,
          nowEpochMs: 102_000,
          isEndgame: false,
        ),
        isTrue,
      );
    });

    test('buffers out-of-order tunnel fixes, preserves on error, and flushes sorted', () async {
      final storage = InMemoryBreadcrumbStorage();
      final queue = OfflineBreadcrumbQueue(storage: storage, maxEntries: 3);

      await queue.enqueue(
        const LocationBreadcrumb(
          lat: 49.283,
          lng: -123.12,
          speedMps: 10,
          heading: 90,
          accuracyM: 6,
          timestampEpochMs: 3000,
          role: 'seeker',
        ),
      );
      await queue.enqueue(
        const LocationBreadcrumb(
          lat: 49.281,
          lng: -123.12,
          speedMps: 12,
          heading: 90,
          accuracyM: 6,
          timestampEpochMs: 1000,
          role: 'seeker',
        ),
      );
      await queue.enqueue(
        const LocationBreadcrumb(
          lat: 49.282,
          lng: -123.12,
          speedMps: 11,
          heading: 90,
          accuracyM: 6,
          timestampEpochMs: 2000,
          role: 'seeker',
        ),
      );
      // 4th entry trims oldest (ts=1000) due to maxEntries=3.
      await queue.enqueue(
        const LocationBreadcrumb(
          lat: 49.284,
          lng: -123.12,
          speedMps: 14,
          heading: 90,
          accuracyM: 6,
          timestampEpochMs: 4000,
          role: 'seeker',
        ),
      );

      expect(queue.pendingCount, 3);
      expect(queue.snapshot.map((e) => e.timestampEpochMs).toList(), [
        2000,
        3000,
        4000,
      ]);

      // Failed flush retains all 3 items intact.
      await expectLater(
        () => queue.flush((_) async => throw Exception('offline')),
        throwsException,
      );
      expect(queue.pendingCount, 3);

      // Reconnect flush pushes strictly ascending timestamps and empties queue.
      final flushedOrder = <int>[];
      final count = await queue.flush((batch) async {
        flushedOrder.addAll(batch.map((e) => e.timestampEpochMs));
      }, chunkSize: 2);
      expect(count, 3);
      expect(flushedOrder, [2000, 3000, 4000]);
      expect(queue.pendingCount, 0);
    });

    test('pushSimulatedFix with targetUid writes seeker ping without clobbering lastPublished', () async {
      final repo = _FakeLiveLocationRepo();
      final ctrl = LocationTrackingController(
        repository: repo,
        queue: OfflineBreadcrumbQueue(storage: InMemoryBreadcrumbStorage()),
      );
      addTearDown(ctrl.dispose);

      // Publish own Hider fix first.
      await ctrl.pushSimulatedFix(
        gameId: 'g_1',
        roundId: 'round_1',
        uid: 'u_hider',
        targetUid: 'u_hider',
        isHider: true,
        lat: 49.3105,
        lng: -123.0835,
      );
      // Now simulate a mock Seeker pin via targetUid without overwriting real UID.
      await ctrl.pushSimulatedFix(
        gameId: 'g_1',
        roundId: 'round_1',
        uid: 'u_hider',
        targetUid: 'dev_mock_seeker',
        isHider: false,
        lat: 49.32,
        lng: -123.07,
      );

      expect(repo.publishedPings.length, 2);
      expect(repo.publishedPings[0].uid, 'u_hider');
      expect(repo.publishedPings[0].isHider, isTrue);
      expect(repo.publishedPings[1].uid, 'dev_mock_seeker');
      expect(repo.publishedPings[1].isHider, isFalse);
    });
  });

  group('Step 12 role-based GPS pin visibility on map', () {
    GameSession buildSession() => const GameSession(
      gameId: 'g_gps',
      roomCode: 'GPS123',
      hostUid: 'u_hider',
      status: GameStatus.active,
      phase: 'seeking',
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
        stationCount: 0,
        areaSqKm: 120,
        municipalityCount: 1,
        poiCount: 0,
      ),
      cardPackSummary: CardPackSummary(
        sourcePackId: 'cards_1',
        name: 'Base',
        includesExpansion1: false,
        totalCardCopies: 100,
      ),
      snapshotPaths: GameSnapshotPaths(
        areaPackPath: 'games/g_gps/snapshots/area_pack.json',
        cardPackPath: 'games/g_gps/snapshots/card_pack.json',
      ),
    );

    const seekingRound = RoundState(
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
        seekingStartedAtEpochMs: 980_000,
      ),
    );

    testWidgets(
      'Hider sees Seeker + own Hider teardrop pins; Seeker sees Seeker pin only and NEVER subscribes to hiderPrivate',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(412, 915));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final region = (await _FakeRegionRepo().loadRegion('lower_mainland_bc'))!;
        final areaPack = AreaPackTemplates.northShoreOnly(
          ownerUid: 'u_hider',
          region: region,
        );
        final liveRepo = _FakeLiveLocationRepo(
          seekers: const {
            'u_seeker': LivePlayerLocation(
              uid: 'u_seeker',
              lat: 49.315,
              lng: -123.08,
              speedMps: 8.5,
              heading: 90,
              accuracyM: 6,
              updatedAtEpochMs: 995_000,
              role: 'seeker',
            ),
          },
          hiderLoc: const LivePlayerLocation(
            uid: 'u_hider',
            lat: 49.321,
            lng: -123.071,
            speedMps: 0.2,
            heading: 0,
            accuracyM: 5,
            updatedAtEpochMs: 996_000,
            role: 'hider',
          ),
        );

        GameMapSurfaceConfig? hiderMapConfig;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authRepositoryProvider.overrideWithValue(
                _FakeAuthRepo(
                  const UserProfile(
                    uid: 'u_hider',
                    displayName: 'Scott',
                    email: 'scott@example.com',
                    providerIds: ['google.com'],
                  ),
                ),
              ),
              gameRepositoryProvider.overrideWithValue(
                _FakeGameRepo(buildSession(), areaPack),
              ),
              regionRepositoryProvider.overrideWithValue(_FakeRegionRepo()),
              gtfsRepositoryProvider.overrideWithValue(_FakeGtfsRepo()),
              roundRepositoryProvider.overrideWithValue(
                _FakeRoundRepo(seekingRound),
              ),
              roundQuestionsProvider.overrideWith(
                (ref, k) => Stream.value(const <RoundQuestion>[]),
              ),
              hiderVaultProvider.overrideWith(
                (ref, k) => Stream.value(const <VaultPhotoItem>[]),
              ),
              liveLocationRepositoryProvider.overrideWithValue(liveRepo),
              serverClockOffsetProvider.overrideWith((ref) => Stream.value(0)),
              clockTickEpochMsProvider.overrideWith(
                (ref) => Stream.value(1_000_000),
              ),
              unclutteredMapStyleProvider.overrideWith((ref) => '[]'),
              gameMapSurfaceBuilderProvider.overrideWithValue((context, cfg) {
                hiderMapConfig = cfg;
                return const ColoredBox(color: Color(0xFF9EC6DC));
              }),
            ],
            child: const MaterialApp(
              home: ActiveGameShellScreen(gameId: 'g_gps'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(liveRepo.subscribedToHiderPrivate, isTrue);
        expect(
          hiderMapConfig!.markers.any(
            (m) => m.markerId.value == 'live_seeker_u_seeker',
          ),
          isTrue,
        );
        expect(
          hiderMapConfig!.markers.any(
            (m) => m.markerId.value == 'live_hider_u_hider',
          ),
          isTrue,
        );

        // Unmount Hider ProviderScope cleanly before mounting Seeker ProviderScope.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();

        // Now render as Seeker and confirm ZERO hiderPrivate subscription/marker.
        final seekerLiveRepo = _FakeLiveLocationRepo(
          seekers: liveRepo.seekers,
          hiderLoc: liveRepo.hiderLoc,
        );
        GameMapSurfaceConfig? seekerMapConfig;
        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('seeker_scope'),
            overrides: [
              authRepositoryProvider.overrideWithValue(
                _FakeAuthRepo(
                  const UserProfile(
                    uid: 'u_seeker',
                    displayName: 'Sarah',
                    email: 'sarah@example.com',
                    providerIds: ['apple.com'],
                  ),
                ),
              ),
              gameRepositoryProvider.overrideWithValue(
                _FakeGameRepo(buildSession(), areaPack),
              ),
              regionRepositoryProvider.overrideWithValue(_FakeRegionRepo()),
              gtfsRepositoryProvider.overrideWithValue(_FakeGtfsRepo()),
              roundRepositoryProvider.overrideWithValue(
                _FakeRoundRepo(seekingRound),
              ),
              roundQuestionsProvider.overrideWith(
                (ref, k) => Stream.value(const <RoundQuestion>[]),
              ),
              hiderVaultProvider.overrideWith(
                (ref, k) => Stream.value(const <VaultPhotoItem>[]),
              ),
              liveLocationRepositoryProvider.overrideWithValue(seekerLiveRepo),
              serverClockOffsetProvider.overrideWith((ref) => Stream.value(0)),
              clockTickEpochMsProvider.overrideWith(
                (ref) => Stream.value(1_000_000),
              ),
              unclutteredMapStyleProvider.overrideWith((ref) => '[]'),
              gameMapSurfaceBuilderProvider.overrideWithValue((context, cfg) {
                seekerMapConfig = cfg;
                return const ColoredBox(color: Color(0xFF9EC6DC));
              }),
            ],
            child: const MaterialApp(
              home: ActiveGameShellScreen(gameId: 'g_gps'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(seekerLiveRepo.subscribedToHiderPrivate, isFalse);
        expect(
          seekerMapConfig!.markers.any(
            (m) => m.markerId.value == 'live_seeker_u_seeker',
          ),
          isTrue,
        );
        expect(
          seekerMapConfig!.markers.any(
            (m) => m.markerId.value.startsWith('live_hider_'),
          ),
          isFalse,
        );
      },
    );
  });
}
