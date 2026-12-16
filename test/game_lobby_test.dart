import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:hide_and_seek/app/router.dart';
import 'package:hide_and_seek/core/models/area_pack.dart';
import 'package:hide_and_seek/core/models/card_pack.dart';
import 'package:hide_and_seek/core/models/game_session.dart';
import 'package:hide_and_seek/core/models/region_data.dart';
import 'package:hide_and_seek/core/models/round_question.dart';
import 'package:hide_and_seek/core/models/round_state.dart';
import 'package:hide_and_seek/core/models/transit_data.dart';
import 'package:hide_and_seek/core/models/user_profile.dart';
import 'package:hide_and_seek/core/utils/geo_polygon_utils.dart';
import 'package:hide_and_seek/features/area_packs/area_pack_repository.dart';
import 'package:hide_and_seek/features/area_packs/region_repository.dart';
import 'package:hide_and_seek/features/auth/auth_provider.dart';
import 'package:hide_and_seek/features/card_packs/card_pack_repository.dart';
import 'package:hide_and_seek/features/game_lobby/game_repository.dart';
import 'package:hide_and_seek/features/gameplay/location/location_service.dart';
import 'package:hide_and_seek/features/gameplay/location/offline_breadcrumb_queue.dart';
import 'package:hide_and_seek/features/gameplay/map/game_map_widget.dart';
import 'package:hide_and_seek/features/gameplay/map/gtfs_repository.dart';
import 'package:hide_and_seek/features/gameplay/questions/question_repository.dart';
import 'package:hide_and_seek/features/gameplay/state/round_state_provider.dart';
import 'package:hide_and_seek/features/reference/reference_repository.dart';

class _InMemoryGameRepository implements GameRepository {
  final Map<String, GameSession> _games = {};
  final Map<String, AreaPack> _areaSnapshots = {};
  final _controllers = <String, StreamController<GameSession?>>{};
  final _userGamesCtrl = StreamController<List<GameSession>>.broadcast();
  int _seq = 1;

  void _notify(String gameId) {
    final session = _games[gameId];
    _controllers[gameId]?.add(session);
    _userGamesCtrl.add(_games.values.toList());
  }

  @override
  Stream<List<GameSession>> watchActiveGamesForUser(String uid) async* {
    yield _games.values.where((g) => g.playerUids.contains(uid)).toList();
    yield* _userGamesCtrl.stream.map(
      (list) => list.where((g) => g.playerUids.contains(uid)).toList(),
    );
  }

  @override
  Stream<GameSession?> watchGame(String gameId) async* {
    _controllers.putIfAbsent(
      gameId,
      () => StreamController<GameSession?>.broadcast(),
    );
    yield _games[gameId];
    yield* _controllers[gameId]!.stream;
  }

  @override
  Future<({String gameId, String roomCode})> createGame({
    required AreaPack areaPack,
    required CardPack cardPack,
    required GameScale scale,
    required String unitSystem,
    required AnsweringPolicy answeringPolicy,
    required bool etaDefaultEnabled,
    bool isDevMode = false,
    required String hostDisplayName,
    String? hostPhotoUrl,
  }) async {
    final gameId = 'game_${_seq++}';
    const roomCode = 'K7M9P2';
    final areaPath = 'games/$gameId/snapshots/area_pack.json';
    _areaSnapshots[areaPath] = areaPack;

    _games[gameId] = GameSession(
      gameId: gameId,
      roomCode: roomCode,
      hostUid: 'u_host',
      status: GameStatus.lobby,
      phase: 'lobby',
      roundNumber: 1,
      scale: scale,
      unitSystem: unitSystem,
      etaDefaultEnabled: etaDefaultEnabled,
      isDevMode: isDevMode,
      answeringPolicy: answeringPolicy,
      currentHiderUid: 'u_host',
      playerUids: const ['u_host'],
      rotationOrder: const ['u_host'],
      players: [
        GamePlayer(
          uid: 'u_host',
          displayName: hostDisplayName,
          role: PlayerRole.hider,
          joinedAtEpochMs: 1,
          photoUrl: hostPhotoUrl,
        ),
      ],
      areaPackSummary: AreaPackSummary(
        sourcePackId: areaPack.id,
        name: areaPack.name,
        regionId: areaPack.regionId,
        stationCount: areaPack.cachedStationCount,
        areaSqKm: areaPack.cachedAreaSqKm,
        municipalityCount: areaPack.selectedMunicipalityIds.length,
        poiCount: areaPack.activePois.length,
        bounds: areaPack.cachedBounds,
      ),
      cardPackSummary: CardPackSummary(
        sourcePackId: cardPack.id,
        name: cardPack.name,
        includesExpansion1: cardPack.includeExpansion1,
        totalCardCopies: cardPack.totalCardCount,
      ),
      snapshotPaths: GameSnapshotPaths(
        areaPackPath: areaPath,
        cardPackPath: 'games/$gameId/snapshots/card_pack.json',
      ),
    );
    _notify(gameId);
    return (gameId: gameId, roomCode: roomCode);
  }

  @override
  Future<({String gameId, String roomCode, bool alreadyJoined})> joinGame({
    required String roomCode,
    required String displayName,
    String? photoUrl,
  }) async {
    final match = _games.values.firstWhere((g) => g.roomCode == roomCode);
    if (match.players.length >= 4) {
      throw Exception('Room is full');
    }
    const uid = 'u_seeker_1';
    final updated = GameSession(
      gameId: match.gameId,
      roomCode: match.roomCode,
      hostUid: match.hostUid,
      status: match.status,
      phase: match.phase,
      roundNumber: match.roundNumber,
      scale: match.scale,
      unitSystem: match.unitSystem,
      etaDefaultEnabled: match.etaDefaultEnabled,
      answeringPolicy: match.answeringPolicy,
      currentHiderUid: match.currentHiderUid,
      playerUids: [...match.playerUids, uid],
      rotationOrder: [...match.rotationOrder, uid],
      players: [
        ...match.players,
        GamePlayer(
          uid: uid,
          displayName: displayName,
          role: PlayerRole.seeker,
          joinedAtEpochMs: 2,
          photoUrl: photoUrl,
        ),
      ],
      areaPackSummary: match.areaPackSummary,
      cardPackSummary: match.cardPackSummary,
      snapshotPaths: match.snapshotPaths,
    );
    _games[match.gameId] = updated;
    _notify(match.gameId);
    return (gameId: match.gameId, roomCode: roomCode, alreadyJoined: false);
  }

  @override
  Future<void> updateLobby({
    required String gameId,
    required String action,
    String? targetUid,
    List<String>? rotationOrder,
  }) async {
    final current = _games[gameId]!;
    if (action == 'set_hider' && targetUid != null) {
      final players = current.players
          .map(
            (p) => GamePlayer(
              uid: p.uid,
              displayName: p.displayName,
              role: p.uid == targetUid ? PlayerRole.hider : PlayerRole.seeker,
              joinedAtEpochMs: p.joinedAtEpochMs,
            ),
          )
          .toList();
      _games[gameId] = GameSession(
        gameId: current.gameId,
        roomCode: current.roomCode,
        hostUid: current.hostUid,
        status: current.status,
        phase: current.phase,
        roundNumber: current.roundNumber,
        scale: current.scale,
        unitSystem: current.unitSystem,
        etaDefaultEnabled: current.etaDefaultEnabled,
        answeringPolicy: current.answeringPolicy,
        currentHiderUid: targetUid,
        playerUids: current.playerUids,
        rotationOrder: current.rotationOrder,
        players: players,
        areaPackSummary: current.areaPackSummary,
        cardPackSummary: current.cardPackSummary,
        snapshotPaths: current.snapshotPaths,
      );
    } else if (action == 'randomize_roles') {
      final reversedOrder = current.rotationOrder.reversed.toList();
      final nextHider = reversedOrder.first;
      final players = current.players
          .map(
            (p) => GamePlayer(
              uid: p.uid,
              displayName: p.displayName,
              role: p.uid == nextHider ? PlayerRole.hider : PlayerRole.seeker,
              joinedAtEpochMs: p.joinedAtEpochMs,
            ),
          )
          .toList();
      _games[gameId] = GameSession(
        gameId: current.gameId,
        roomCode: current.roomCode,
        hostUid: current.hostUid,
        status: current.status,
        phase: current.phase,
        roundNumber: current.roundNumber,
        scale: current.scale,
        unitSystem: current.unitSystem,
        etaDefaultEnabled: current.etaDefaultEnabled,
        answeringPolicy: current.answeringPolicy,
        currentHiderUid: nextHider,
        playerUids: current.playerUids,
        rotationOrder: reversedOrder,
        players: players,
        areaPackSummary: current.areaPackSummary,
        cardPackSummary: current.cardPackSummary,
        snapshotPaths: current.snapshotPaths,
      );
    } else if (action == 'start_round') {
      _games[gameId] = GameSession(
        gameId: current.gameId,
        roomCode: current.roomCode,
        hostUid: current.hostUid,
        status: GameStatus.active,
        phase: 'prep',
        roundNumber: current.roundNumber,
        scale: current.scale,
        unitSystem: current.unitSystem,
        etaDefaultEnabled: current.etaDefaultEnabled,
        answeringPolicy: current.answeringPolicy,
        currentHiderUid: current.currentHiderUid,
        playerUids: current.playerUids,
        rotationOrder: current.rotationOrder,
        players: current.players,
        areaPackSummary: current.areaPackSummary,
        cardPackSummary: current.cardPackSummary,
        snapshotPaths: current.snapshotPaths,
      );
    }
    _notify(gameId);
  }

  @override
  Future<void> deleteGames(List<String> gameIds) async {
    for (final id in gameIds) {
      _games.remove(id);
    }
    _userGamesCtrl.add(_games.values.toList());
  }

  @override
  Future<AreaPack?> loadAreaPackSnapshot(String storagePath) async =>
      _areaSnapshots[storagePath];
}

class _LobbyFakeAuthRepo implements AuthRepository {
  @override
  Stream<UserProfile?> watchSignedInUser() => Stream.value(
    const UserProfile(
      uid: 'u_host',
      displayName: 'Scott Besse',
      email: 'scott@example.com',
      providerIds: ['google.com'],
    ),
  );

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
    hubs: [],
  );
}

class _FakeAreaRepo implements AreaPackRepository {
  @override
  Stream<List<AreaPack>> watchUserPacks(String ownerUid) => Stream.value(const []);

  @override
  Future<AreaPack> savePack(AreaPack pack) async => pack;

  @override
  Future<AreaPack> duplicatePack(AreaPack source, {required String ownerUid}) =>
      savePack(source);

  @override
  Future<void> deletePack(String packId) async {}
}

class _FakeCardRepo implements CardPackRepository {
  @override
  Stream<List<CardPack>> watchUserPacks(String ownerUid) => Stream.value(const []);

  @override
  Future<CardPack> savePack(CardPack pack) async => pack;

  @override
  Future<CardPack> duplicatePack(CardPack source, {required String ownerUid}) =>
      savePack(source);

  @override
  Future<void> deletePack(String packId) async {}
}

class _FakeLobbyRoundRepo implements RoundRepository {
  @override
  Stream<RoundState?> watchRound(String gameId, String roundId) =>
      Stream.value(null);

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

class _NullLobbyLiveLocationRepo implements LiveLocationRepository {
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

void main() {
  late GameCatalog preloadedCatalog;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
    preloadedCatalog = await ReferenceRepository().loadCatalog();
  });

  testWidgets(
    'Host creates room, 2nd player joins, Start Round transitions to ActiveGameShellScreen',
    (tester) async {
      final gameRepo = _InMemoryGameRepository();
      final router = createAppRouter(
        readAuthState: () => const AuthState.authenticated(
          UserProfile(
            uid: 'u_host',
            displayName: 'Scott Besse',
            email: 'scott@example.com',
            providerIds: ['google.com'],
          ),
        ),
        overrideIsWeb: false,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_LobbyFakeAuthRepo()),
            gameRepositoryProvider.overrideWithValue(gameRepo),
            regionRepositoryProvider.overrideWithValue(_FakeRegionRepo()),
            gtfsRepositoryProvider.overrideWithValue(_FakeGtfsRepo()),
            areaPackRepositoryProvider.overrideWithValue(_FakeAreaRepo()),
            cardPackRepositoryProvider.overrideWithValue(_FakeCardRepo()),
            roundRepositoryProvider.overrideWithValue(_FakeLobbyRoundRepo()),
            roundQuestionsProvider.overrideWith(
              (ref, k) => Stream.value(const <RoundQuestion>[]),
            ),
            hiderVaultProvider.overrideWith(
              (ref, k) => Stream.value(const <VaultPhotoItem>[]),
            ),
            liveLocationRepositoryProvider.overrideWithValue(
              _NullLobbyLiveLocationRepo(),
            ),
            serverClockOffsetProvider.overrideWith((ref) => Stream.value(0)),
            clockTickEpochMsProvider.overrideWith(
              (ref) => Stream.value(1000000),
            ),
            gameCatalogProvider.overrideWith((ref) => preloadedCatalog),
            unclutteredMapStyleProvider.overrideWith((ref) => '[]'),
            gameMapSurfaceBuilderProvider.overrideWithValue(
              (context, config) => const ColoredBox(
                color: Color(0xFF9EC6DC),
                child: Center(child: Text('Mock Map')),
              ),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      router.go('/play/lobby/create');
      await tester.pumpAndSettle();

      expect(find.text('Host Game Room'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Create Room'), 200);
      await tester.ensureVisible(find.text('Create Room'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create Room'));
      await tester.pumpAndSettle();

      // Now in LobbyRoomScreen with 1 player -> Start Round must be disabled.
      expect(find.text('K7M9P2'), findsOneWidget);
      expect(find.text('PLAYERS (1/4)'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Need 2–4 players (1 Hider + 1–3 Seekers) to start.'),
        200,
      );
      final startBtnBefore = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('Start Round'),
          matching: find.byType(FilledButton),
        ),
      );
      expect(startBtnBefore.onPressed, isNull);

      // Simulate Sarah joining via room code as Seeker.
      await gameRepo.joinGame(roomCode: 'K7M9P2', displayName: 'Sarah');
      await tester.pumpAndSettle();

      expect(find.text('PLAYERS (2/4)'), findsOneWidget);
      expect(find.text('Sarah'), findsOneWidget);

      // Reassign Hider -> Start Round enabled and transitions to ActiveGameShell.
      await tester.tap(find.text('Start Round'));
      await tester.pumpAndSettle();

      expect(find.text('R1'), findsOneWidget);
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text('PREP')),
        findsOneWidget,
      );
      expect(find.text('HIDER'), findsOneWidget);
      expect(find.text('Mock Map'), findsOneWidget);
    },
  );

  testWidgets('JoinGameScreen submits a 6-character code into LobbyRoomScreen', (
    tester,
  ) async {
    final gameRepo = _InMemoryGameRepository();
    await gameRepo.createGame(
      areaPack: AreaPackTemplates.northShoreOnly(
        ownerUid: 'u_host',
        region: (await _FakeRegionRepo().loadRegion('lower_mainland_bc'))!,
      ),
      cardPack: CardPack.baseAndExpansion1(
        ownerUid: 'u_host',
        catalog: preloadedCatalog,
      ),
      scale: GameScale.small,
      unitSystem: 'metric',
      answeringPolicy: const AnsweringPolicy(),
      etaDefaultEnabled: false,
      hostDisplayName: 'Host',
    );

    final router = createAppRouter(
      readAuthState: () => const AuthState.authenticated(
        UserProfile(
          uid: 'u_seeker_1',
          displayName: 'Sarah',
          email: 'sarah@example.com',
          providerIds: ['apple.com'],
        ),
      ),
      overrideIsWeb: false,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(_LobbyFakeAuthRepo()),
          gameRepositoryProvider.overrideWithValue(gameRepo),
          regionRepositoryProvider.overrideWithValue(_FakeRegionRepo()),
          gtfsRepositoryProvider.overrideWithValue(_FakeGtfsRepo()),
          areaPackRepositoryProvider.overrideWithValue(_FakeAreaRepo()),
          cardPackRepositoryProvider.overrideWithValue(_FakeCardRepo()),
          gameCatalogProvider.overrideWith((ref) => preloadedCatalog),
          unclutteredMapStyleProvider.overrideWith((ref) => '[]'),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    router.go('/play/lobby/join');
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'k7m9p2');
    await tester.tap(find.text('Join Room'));
    await tester.pumpAndSettle();

    expect(find.text('K7M9P2'), findsOneWidget);
    expect(find.text('PLAYERS (2/4)'), findsOneWidget);
  });
}
