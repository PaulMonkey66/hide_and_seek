import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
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
import 'package:hide_and_seek/core/services/push_notification_service.dart';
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

class _FakePushGateway implements PushMessagingGateway {
  _FakePushGateway({
    this.authStatus = AuthorizationStatus.authorized,
    this.token = 'fake_fcm_token_pixel_9',
  });

  final AuthorizationStatus authStatus;
  final String? token;

  final List<({String uid, String token})> savedTokens = [];
  final List<IncomingPushAlert> headsUpShown = [];
  final StreamController<String> refreshCtrl =
      StreamController<String>.broadcast();
  final StreamController<IncomingPushAlert> fgCtrl =
      StreamController<IncomingPushAlert>.broadcast();
  final StreamController<IncomingPushAlert> openCtrl =
      StreamController<IncomingPushAlert>.broadcast();

  @override
  Future<AuthorizationStatus> requestPermission() async => authStatus;

  @override
  Future<String?> getToken() async => token;

  @override
  Stream<String> onTokenRefresh() => refreshCtrl.stream;

  @override
  Stream<IncomingPushAlert> onForegroundMessage() => fgCtrl.stream;

  @override
  Future<IncomingPushAlert?> getInitialOpenedAlert() async => null;

  @override
  Stream<IncomingPushAlert> onMessageOpenedApp() => openCtrl.stream;

  @override
  Future<void> saveTokenForUser({
    required String uid,
    required String token,
  }) async {
    savedTokens.add((uid: uid, token: token));
  }

  @override
  Future<void> displayForegroundHeadsUp(IncomingPushAlert alert) async {
    headsUpShown.add(alert);
  }

  @override
  Future<void> clearNativeAlerts() async {}

  Future<void> dispose() async {
    await refreshCtrl.close();
    await fgCtrl.close();
    await openCtrl.close();
  }
}

class _FakeEndgameAuthRepo implements AuthRepository {
  _FakeEndgameAuthRepo(this.profile);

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

class _FakeEndgameGameRepo implements GameRepository {
  _FakeEndgameGameRepo(this._session, this._areaPack);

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

class _FakeEndgameRoundRepo implements RoundRepository {
  _FakeEndgameRoundRepo({required this.round, required this.privateState});

  final RoundState round;
  final HiderPrivateState privateState;
  bool subscribedToHiderPrivate = false;

  @override
  Stream<RoundState?> watchRound(String gameId, String roundId) =>
      Stream.value(round);

  @override
  Stream<HiderPrivateState?> watchHiderPrivate(String gameId, String roundId) {
    subscribedToHiderPrivate = true;
    return Stream.value(privateState);
  }

  @override
  Future<void> setStartStation({
    required String gameId,
    required TransitHub station,
  }) async {}

  @override
  Future<void> startHiding({
    required String gameId,
    int? devDurationSec,
  }) async {}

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

class _FakeEndgameLiveRepo implements LiveLocationRepository {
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
        bbox: GeoBounds(
          minLat: 49.30,
          maxLat: 49.34,
          minLng: -123.10,
          maxLng: -123.04,
        ),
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

  group('Step 13 Private Hider-Only Endgame & FCM Push', () {
    test('PushNotificationController saves token, captures Endgame alert, and exposes pending game route', () async {
      final gateway = _FakePushGateway();
      addTearDown(gateway.dispose);

      final ctrl = PushNotificationController(
        gateway: gateway,
        isWebOverride: false,
      );
      addTearDown(ctrl.dispose);

      await ctrl.initializeForUser('u_hider');
      expect(ctrl.state.permissionAuthorized, isTrue);
      expect(ctrl.state.tokenRegistered, isTrue);
      expect(gateway.savedTokens, [(uid: 'u_hider', token: 'fake_fcm_token_pixel_9')]);

      gateway.fgCtrl.add(
        const IncomingPushAlert(
          id: 'm1',
          type: 'endgame',
          title: 'ENDGAME STARTED — FREEZE!',
          body: 'Seekers are in your zone off-transit.',
          gameId: 'g_endgame',
          roundId: 'round_1',
          receivedAtEpochMs: 1_000_000,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(ctrl.state.activeAlert?.isEndgame, isTrue);
      expect(ctrl.state.activeAlert?.title, 'ENDGAME STARTED — FREEZE!');
      expect(gateway.headsUpShown.length, 1);
      expect(gateway.headsUpShown.first.isEndgame, isTrue);

      ctrl.dismissActiveAlert();
      expect(ctrl.state.activeAlert, isNull);

      gateway.openCtrl.add(
        const IncomingPushAlert(
          id: 'm2',
          type: 'endgame',
          title: 'ENDGAME STARTED — FREEZE!',
          body: 'Tap to open',
          gameId: 'g_endgame',
          receivedAtEpochMs: 1_001_000,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(ctrl.state.pendingOpenGameId, 'g_endgame');
      ctrl.consumePendingOpenGameId();
      expect(ctrl.state.pendingOpenGameId, isNull);

      final deniedGw = _FakePushGateway(
        authStatus: AuthorizationStatus.denied,
        token: null,
      );
      addTearDown(deniedGw.dispose);
      final deniedCtrl = PushNotificationController(
        gateway: deniedGw,
        isWebOverride: false,
      );
      addTearDown(deniedCtrl.dispose);
      await deniedCtrl.initializeForUser('u_denied');
      expect(deniedCtrl.state.permissionDenied, isTrue);
      expect(deniedCtrl.state.tokenRegistered, isFalse);
    });

    GameSession buildSession() => const GameSession(
      gameId: 'g_endgame',
      roomCode: 'END123',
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
        areaPackPath: 'games/g_endgame/snapshots/area_pack.json',
        cardPackPath: 'games/g_endgame/snapshots/card_pack.json',
      ),
    );

    const publicSeekingRound = RoundState(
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

    const privateTriggeredEndgame = HiderPrivateState(
      hiderUid: 'u_hider',
      chosenStationId: 'hub_lonsdale',
      chosenStationName: 'Lonsdale Quay',
      zoneCenterLat: 49.3105,
      zoneCenterLng: -123.0835,
      zoneRadiusMeters: 500,
      lockedAtEpochMs: 950_000,
      endgameTriggeredAtEpochMs: 995_000,
      endgameTriggerSource: 'auto_gps',
      endgameTriggeredBySeekerUid: 'u_seeker',
    );

    testWidgets(
      'Private Endgame shows ENDGAME pill & freeze banner ONLY to Hider while Seeker remains cleanly on SEEKING',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(412, 915));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final region = (await _FakeRegionRepo().loadRegion('lower_mainland_bc'))!;
        final areaPack = AreaPackTemplates.northShoreOnly(
          ownerUid: 'u_hider',
          region: region,
        );

        final hiderRoundRepo = _FakeEndgameRoundRepo(
          round: publicSeekingRound,
          privateState: privateTriggeredEndgame,
        );
        final gateway = _FakePushGateway();
        addTearDown(gateway.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authRepositoryProvider.overrideWithValue(
                _FakeEndgameAuthRepo(
                  const UserProfile(
                    uid: 'u_hider',
                    displayName: 'Scott',
                    email: 'scott@example.com',
                    providerIds: ['google.com'],
                  ),
                ),
              ),
              gameRepositoryProvider.overrideWithValue(
                _FakeEndgameGameRepo(buildSession(), areaPack),
              ),
              regionRepositoryProvider.overrideWithValue(_FakeRegionRepo()),
              gtfsRepositoryProvider.overrideWithValue(_FakeGtfsRepo()),
              roundRepositoryProvider.overrideWithValue(hiderRoundRepo),
              roundQuestionsProvider.overrideWith(
                (ref, k) => Stream.value(const <RoundQuestion>[]),
              ),
              hiderVaultProvider.overrideWith(
                (ref, k) => Stream.value(const <VaultPhotoItem>[]),
              ),
              liveLocationRepositoryProvider.overrideWithValue(
                _FakeEndgameLiveRepo(),
              ),
              pushMessagingGatewayProvider.overrideWithValue(gateway),
              serverClockOffsetProvider.overrideWith((ref) => Stream.value(0)),
              clockTickEpochMsProvider.overrideWith(
                (ref) => Stream.value(1_000_000),
              ),
              unclutteredMapStyleProvider.overrideWith((ref) => '[]'),
              gameMapSurfaceBuilderProvider.overrideWithValue(
                (context, cfg) => const ColoredBox(color: Color(0xFF9EC6DC)),
              ),
            ],
            child: const MaterialApp(
              home: ActiveGameShellScreen(gameId: 'g_endgame'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(hiderRoundRepo.subscribedToHiderPrivate, isTrue);
        expect(find.text('ENDGAME — STAY INSIDE ZONE'), findsOneWidget);
        expect(find.text('ENDGAME'), findsWidgets);
        await tester.tap(find.byKey(const Key('dock_expand_toggle')));
        await tester.pumpAndSettle();
        expect(find.text('ENDGAME ACTIVE (Private to Hider)'), findsOneWidget);

        // Emit foreground Endgame push & confirm pinned banner renders immediately without scrolling.
        final container = ProviderScope.containerOf(
          tester.element(find.byType(ActiveGameShellScreen)),
        );
        await container
            .read(pushNotificationControllerProvider.notifier)
            .initializeForUser('u_hider');
        gateway.fgCtrl.add(
          const IncomingPushAlert(
            id: 'fg_endgame',
            type: 'endgame',
            title: 'ENDGAME STARTED — FREEZE!',
            body: 'Seekers are in your zone off-transit.',
            gameId: 'g_endgame',
            receivedAtEpochMs: 1_000_500,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('ENDGAME STARTED — FREEZE!'), findsOneWidget);
        expect(gateway.headsUpShown.length, 1);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();

        // Seeker screen renders STEP 3/5 (Seeking) and ZERO Endgame leak!
        final seekerRoundRepo = _FakeEndgameRoundRepo(
          round: publicSeekingRound,
          privateState: privateTriggeredEndgame,
        );
        final seekerGateway = _FakePushGateway();
        addTearDown(seekerGateway.dispose);

        await tester.pumpWidget(
          ProviderScope(
            key: const ValueKey('seeker_endgame_scope'),
            overrides: [
              authRepositoryProvider.overrideWithValue(
                _FakeEndgameAuthRepo(
                  const UserProfile(
                    uid: 'u_seeker',
                    displayName: 'Sarah',
                    email: 'sarah@example.com',
                    providerIds: ['apple.com'],
                  ),
                ),
              ),
              gameRepositoryProvider.overrideWithValue(
                _FakeEndgameGameRepo(buildSession(), areaPack),
              ),
              regionRepositoryProvider.overrideWithValue(_FakeRegionRepo()),
              gtfsRepositoryProvider.overrideWithValue(_FakeGtfsRepo()),
              roundRepositoryProvider.overrideWithValue(seekerRoundRepo),
              roundQuestionsProvider.overrideWith(
                (ref, k) => Stream.value(const <RoundQuestion>[]),
              ),
              hiderVaultProvider.overrideWith(
                (ref, k) => Stream.value(const <VaultPhotoItem>[]),
              ),
              liveLocationRepositoryProvider.overrideWithValue(
                _FakeEndgameLiveRepo(),
              ),
              pushMessagingGatewayProvider.overrideWithValue(seekerGateway),
              serverClockOffsetProvider.overrideWith((ref) => Stream.value(0)),
              clockTickEpochMsProvider.overrideWith(
                (ref) => Stream.value(1_000_000),
              ),
              unclutteredMapStyleProvider.overrideWith((ref) => '[]'),
              gameMapSurfaceBuilderProvider.overrideWithValue(
                (context, cfg) => const ColoredBox(color: Color(0xFF9EC6DC)),
              ),
            ],
            child: const MaterialApp(
              home: ActiveGameShellScreen(gameId: 'g_endgame'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(seekerRoundRepo.subscribedToHiderPrivate, isFalse);
        expect(find.text('SEEKING'), findsOneWidget);
        expect(find.text('ENDGAME — SEARCH ZONE ON FOOT'), findsNothing);
        expect(find.text('ENDGAME ACTIVE (Private to Hider)'), findsNothing);
        expect(find.textContaining('Lonsdale Quay'), findsNothing);
      },
    );
  });
}
