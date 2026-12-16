import 'dart:async';
import 'dart:typed_data';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hide_and_seek/core/models/area_pack.dart';
import 'package:hide_and_seek/core/models/game_session.dart';
import 'package:hide_and_seek/core/models/question_def.dart' hide GameScale;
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
import 'package:hide_and_seek/features/gameplay/questions/hider_answer_sheet.dart';
import 'package:hide_and_seek/features/gameplay/questions/question_repository.dart';
import 'package:hide_and_seek/features/gameplay/state/round_state_provider.dart';
import 'package:hide_and_seek/features/reference/reference_repository.dart';

class _UxGameRepo implements GameRepository {
  _UxGameRepo(this._session, this._areaPack);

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

class _UxRoundRepo implements RoundRepository {
  _UxRoundRepo(this._round, this._priv);

  final RoundState _round;
  final HiderPrivateState _priv;

  @override
  Stream<RoundState?> watchRound(String gameId, String roundId) =>
      Stream.value(_round);

  @override
  Stream<HiderPrivateState?> watchHiderPrivate(String gameId, String roundId) =>
      Stream.value(_priv);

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

class _UxQuestionRepo implements QuestionRepository {
  _UxQuestionRepo(this._questions);

  final List<RoundQuestion> _questions;

  @override
  Stream<List<RoundQuestion>> watchRoundQuestions(String g, String r) =>
      Stream.value(_questions);

  @override
  Stream<List<VaultPhotoItem>> watchHiderVault(String g, String r) =>
      Stream.value(const <VaultPhotoItem>[]);

  @override
  Stream<HiderQuestionEval?> watchHiderQuestionEval(
    String g,
    String r,
    String q,
  ) => Stream.value(null);

  @override
  Future<({String downloadUrl, String storagePath})> uploadQuestionPhoto({
    required String gameId,
    required String roundId,
    required Uint8List bytes,
    required String folder,
  }) async => (downloadUrl: '', storagePath: '');

  @override
  Future<String> askQuestion({
    required String gameId,
    required QuestionDef def,
    required String promptText,
    required String answerModeRequested,
    required QuestionSeekerInput seekerInput,
    int? devTimeLimitSec,
  }) async => 'q_1';

  @override
  Future<void> answerQuestion({
    required String gameId,
    required String questionId,
    required String answerValue,
    String? answerNote,
    String? photoUrl,
    String? fromVaultId,
    bool cannotAnswer = false,
  }) async {}

  int checkTimeoutCalls = 0;

  @override
  Future<bool> checkTimeout({required String gameId, String? questionId}) async {
    checkTimeoutCalls++;
    return false;
  }

  @override
  Future<String> saveVaultPhoto({
    required String gameId,
    required String label,
    String? questionDefId,
    required String photoUrl,
    required String storagePath,
  }) async => 'v1';

  @override
  Future<void> deleteVaultPhoto({
    required String gameId,
    required String vaultId,
  }) async {}

  @override
  Future<void> evaluateQuestionNow({
    required String gameId,
    required String questionId,
  }) async {}

  @override
  Future<void> holdAutoSend({
    required String gameId,
    required String questionId,
  }) async {}

  @override
  Future<bool> commitAutoSend({
    required String gameId,
    required String questionId,
  }) async => true;

  @override
  Future<void> lieTricksterAnswer({
    required String gameId,
    required String questionId,
    required String answerValue,
    String? answerNote,
  }) async {}

  @override
  Future<void> devSetTricksterCharges({
    required String gameId,
    required int charges,
  }) async {}

  @override
  Future<void> recomputeCutdown({required String gameId}) async {}
}

class _UxAuthRepo implements AuthRepository {
  @override
  Stream<UserProfile?> watchSignedInUser() => Stream.value(
    const UserProfile(
      uid: 'u_hider',
      displayName: 'Scott',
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

class _UxRegionRepo implements RegionRepository {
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
    municipalities: [],
    neighborhoods: [],
    landmasses: [],
    defaultPois: [],
  );
}

class _UxGtfsRepo implements GtfsRepository {
  @override
  Future<GtfsDataset> loadLowerMainland() async => const GtfsDataset(
    regionId: 'lower_mainland_bc',
    displayName: 'Lower Mainland',
    attribution: 'TransLink',
    generatedAtUtc: '2026-12-15T00:00:00Z',
    routes: [],
    hubs: [],
  );
}

class _UxLiveRepo implements LiveLocationRepository {
  @override
  Stream<Map<String, LivePlayerLocation>> watchSeekerLocations(String g) =>
      Stream.value(const <String, LivePlayerLocation>{});

  @override
  Stream<LivePlayerLocation?> watchHiderPrivateLocation(String g, String h) =>
      Stream.value(null);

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

class _UxPushGateway implements PushMessagingGateway {
  final StreamController<IncomingPushAlert> fgCtrl =
      StreamController<IncomingPushAlert>.broadcast();
  final StreamController<IncomingPushAlert> openCtrl =
      StreamController<IncomingPushAlert>.broadcast();

  @override
  Future<AuthorizationStatus> requestPermission() async =>
      AuthorizationStatus.authorized;

  @override
  Future<String?> getToken() async => 'tok_1';

  @override
  Stream<String> onTokenRefresh() => const Stream.empty();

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
  }) async {}

  @override
  Future<void> displayForegroundHeadsUp(IncomingPushAlert alert) async {}

  @override
  Future<void> clearNativeAlerts() async {
    clearNativeAlertsCalls++;
  }

  int clearNativeAlertsCalls = 0;

  Future<void> dispose() async {
    await fgCtrl.close();
    await openCtrl.close();
  }
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  const nowMs = 1_000_000;

  GameSession buildSession() => const GameSession(
    gameId: 'g_ux',
    roomCode: 'UX1234',
    hostUid: 'u_hider',
    status: GameStatus.active,
    phase: 'seeking',
    roundNumber: 1,
    currentRoundId: 'round_1',
    scale: GameScale.small,
    unitSystem: 'metric',
    etaDefaultEnabled: false,
    isDevMode: false,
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
      sourcePackId: 'ns',
      name: 'North Shore Only',
      regionId: 'lower_mainland_bc',
      stationCount: 1,
      areaSqKm: 100,
      municipalityCount: 1,
      poiCount: 0,
    ),
    cardPackSummary: CardPackSummary(
      sourcePackId: 'c1',
      name: 'Base',
      includesExpansion1: false,
      totalCardCopies: 100,
    ),
    snapshotPaths: GameSnapshotPaths(areaPackPath: 'a', cardPackPath: 'c'),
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
    activeQuestionId: 'q_live_1',
    timers: RoundTimers(
      prepStartedAtEpochMs: 900_000,
      prepEndsAtEpochMs: 1_500_000,
      seekingStartedAtEpochMs: 970_000,
    ),
  );

  const privState = HiderPrivateState(
    hiderUid: 'u_hider',
    chosenStationId: 'hub_lonsdale',
    chosenStationName: 'Lonsdale Quay',
    zoneCenterLat: 49.3105,
    zoneCenterLng: -123.0835,
    zoneRadiusMeters: 500,
  );

  const pendingQ = RoundQuestion(
    questionId: 'q_live_1',
    roundId: 'round_1',
    questionDefId: 'radar_02_1_km',
    category: QuestionCategory.radar,
    title: '1 km Radar',
    promptText: 'Are you within 1 km of us?',
    askCountForDef: 1,
    status: RoundQuestionStatus.pending,
    answerModeRequested: 'auto_send',
    askedByUid: 'u_seeker',
    askedByName: 'Sarah',
    askedAtEpochMs: nowMs - 10_000,
    timeLimitSec: 300,
    dueAtEpochMs: nowMs + 290_000,
    rewardDraw: 2,
    rewardKeep: 1,
  );

  testWidgets(
    'Pinned question banner opens Answer Sheet on 1 tap, foreground push banner opens on tap, and dock expands/collapses cleanly',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 915));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final region = (await _UxRegionRepo().loadRegion('lower_mainland_bc'))!;
      final pack = AreaPackTemplates.northShoreOnly(
        ownerUid: 'u_hider',
        region: region,
      );
      final gateway = _UxPushGateway();
      addTearDown(gateway.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_UxAuthRepo()),
            gameRepositoryProvider.overrideWithValue(
              _UxGameRepo(buildSession(), pack),
            ),
            regionRepositoryProvider.overrideWithValue(_UxRegionRepo()),
            gtfsRepositoryProvider.overrideWithValue(_UxGtfsRepo()),
            roundRepositoryProvider.overrideWithValue(
              _UxRoundRepo(seekingRound, privState),
            ),
            questionRepositoryProvider.overrideWithValue(
              _UxQuestionRepo([pendingQ]),
            ),
            liveLocationRepositoryProvider.overrideWithValue(_UxLiveRepo()),
            pushMessagingGatewayProvider.overrideWithValue(gateway),
            gameCatalogProvider.overrideWith(
              (ref) async => const GameCatalog(
                questions: [],
                cards: [],
                okaihauExpressLyrics: '',
                optionalQuestions: [],
              ),
            ),
            serverClockOffsetProvider.overrideWith((ref) => Stream.value(0)),
            clockTickEpochMsProvider.overrideWith(
              (ref) => Stream.value(nowMs),
            ),
            unclutteredMapStyleProvider.overrideWith((ref) => '[]'),
            gameMapSurfaceBuilderProvider.overrideWithValue(
              (context, cfg) => const ColoredBox(color: Color(0xFF9EC6DC)),
            ),
          ],
          child: const MaterialApp(
            home: ActiveGameShellScreen(gameId: 'g_ux'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // AppBar shows compact SEEKING pill and no 5-step progress clutter
      expect(find.text('SEEKING'), findsOneWidget);
      expect(find.textContaining('STEP '), findsNothing);
      expect(find.text('Pause / Rest'), findsNothing); // Collapsed inside dock!

      // 1. Expand dock -> Pause / Rest & GPS controls appear; collapse hides them again
      await tester.tap(find.byKey(const Key('dock_expand_toggle')));
      await tester.pumpAndSettle();
      expect(find.text('Pause / Rest'), findsOneWidget);

      await tester.tap(find.byKey(const Key('dock_expand_toggle')));
      await tester.pumpAndSettle();
      expect(find.text('Pause / Rest'), findsNothing);

      // 2. Tap pinned active question banner -> opens HiderAnswerSheetBody directly!
      expect(
        find.byKey(const Key('pinned_active_question_banner')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('pinned_active_question_banner')));
      await tester.pumpAndSettle();
      expect(find.byType(HiderAnswerSheetBody), findsOneWidget);

      // Close sheet
      await tester.tap(find.byIcon(Icons.close).last);
      await tester.pumpAndSettle();
      expect(find.byType(HiderAnswerSheetBody), findsNothing);

      // 3. Emit foreground question push & tap the banner directly -> opens Answer Sheet!
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ActiveGameShellScreen)),
      );
      await container
          .read(pushNotificationControllerProvider.notifier)
          .initializeForUser('u_hider');
      gateway.fgCtrl.add(
        const IncomingPushAlert(
          id: 'fg_q1',
          type: 'question_asked',
          title: 'New Question (RADAR)',
          body: '1 km Radar — 5m timer started!',
          gameId: 'g_ux',
          questionId: 'q_live_1',
          receivedAtEpochMs: nowMs + 100,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('clickable_foreground_push_banner')));
      await tester.pumpAndSettle();
      expect(find.byType(HiderAnswerSheetBody), findsOneWidget);
    },
  );

  testWidgets(
    'Found phase suppresses stale overdue Radar banner, skips checkTimeout, and clears native/foreground alerts',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(412, 915));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final region = (await _UxRegionRepo().loadRegion('lower_mainland_bc'))!;
      final areaPack = AreaPackTemplates.northShoreOnly(
        ownerUid: 'u_hider',
        region: region,
      );
      const foundSession = GameSession(
        gameId: 'g_found',
        roomCode: 'FOUND1',
        hostUid: 'u_hider',
        status: GameStatus.active,
        phase: 'found',
        roundNumber: 1,
        currentRoundId: 'round_1',
        currentHiderUid: 'u_hider',
        scale: GameScale.small,
        unitSystem: 'metric',
        answeringPolicy: AnsweringPolicy(),
        etaDefaultEnabled: false,
        snapshotPaths: GameSnapshotPaths(
          areaPackPath: 'games/g_found/areaPackSnapshot.json',
          cardPackPath: 'games/g_found/cardPackSnapshot.json',
        ),
        areaPackSummary: AreaPackSummary(
          sourcePackId: 'p1',
          name: 'North Shore Only',
          regionId: 'lower_mainland_bc',
          municipalityCount: 3,
          areaSqKm: 296,
          stationCount: 4,
          poiCount: 1,
        ),
        cardPackSummary: CardPackSummary(
          sourcePackId: 'c1',
          name: 'Base',
          includesExpansion1: false,
          totalCardCopies: 100,
        ),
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
        playerUids: ['u_hider', 'u_seeker'],
        rotationOrder: ['u_hider', 'u_seeker'],
      );
      const foundRound = RoundState(
        roundId: 'round_1',
        roundNumber: 1,
        hiderUid: 'u_hider',
        seekerUids: ['u_seeker'],
        phase: RoundPhase.found,
        scale: GameScale.small,
        unitSystem: 'metric',
        zoneRadiusMeters: 500,
        hidingZoneLocked: true,
        finalRawHidingSec: 1200,
        timers: RoundTimers(
          prepStartedAtEpochMs: 900_000,
          prepEndsAtEpochMs: 1_500_000,
          seekingStartedAtEpochMs: 950_000,
          foundAtEpochMs: nowMs,
        ),
      );
      const staleOverdueRadar = RoundQuestion(
        questionId: 'q_stale_radar',
        roundId: 'round_1',
        questionDefId: 'radar_02_1km',
        category: QuestionCategory.radar,
        title: '1 km Radar',
        promptText: 'Are you within 1 km of me?',
        askCountForDef: 1,
        status: RoundQuestionStatus.pending,
        askedByUid: 'u_seeker',
        askedByName: 'Sarah',
        askedAtEpochMs: nowMs - 400_000,
        dueAtEpochMs: nowMs - 100_000,
        timeLimitSec: 300,
        rewardDraw: 2,
        rewardKeep: 1,
      );
      final qRepo = _UxQuestionRepo(const [staleOverdueRadar]);
      final gateway = _UxPushGateway();
      addTearDown(gateway.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_UxAuthRepo()),
            gameRepositoryProvider.overrideWithValue(
              _UxGameRepo(foundSession, areaPack),
            ),
            regionRepositoryProvider.overrideWithValue(_UxRegionRepo()),
            gtfsRepositoryProvider.overrideWithValue(_UxGtfsRepo()),
            roundRepositoryProvider.overrideWithValue(
              _UxRoundRepo(foundRound, privState),
            ),
            questionRepositoryProvider.overrideWithValue(qRepo),
            liveLocationRepositoryProvider.overrideWithValue(_UxLiveRepo()),
            pushMessagingGatewayProvider.overrideWithValue(gateway),
            gameCatalogProvider.overrideWith(
              (ref) async => const GameCatalog(
                questions: [],
                cards: [],
                okaihauExpressLyrics: '',
                optionalQuestions: [],
              ),
            ),
            serverClockOffsetProvider.overrideWith((ref) => Stream.value(0)),
            clockTickEpochMsProvider.overrideWith(
              (ref) => Stream.value(nowMs),
            ),
            unclutteredMapStyleProvider.overrideWith((ref) => '[]'),
            gameMapSurfaceBuilderProvider.overrideWithValue(
              (context, cfg) => const ColoredBox(color: Color(0xFF9EC6DC)),
            ),
          ],
          child: const MaterialApp(
            home: ActiveGameShellScreen(gameId: 'g_found'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Ended round must never show pending question banner, timeout check, or stale alert.
      expect(find.byKey(const Key('pinned_active_question_banner')), findsNothing);
      expect(qRepo.checkTimeoutCalls, 0);
      expect(gateway.clearNativeAlertsCalls, greaterThanOrEqualTo(1));

      // Even if a lingering FCM question alert arrives for this ended game, hide the banner.
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ActiveGameShellScreen)),
      );
      await container
          .read(pushNotificationControllerProvider.notifier)
          .initializeForUser('u_hider');
      gateway.fgCtrl.add(
        const IncomingPushAlert(
          id: 'fg_stale_radar',
          type: 'question_asked',
          title: 'New Question (RADAR)',
          body: '1 km Radar — 5m timer started!',
          gameId: 'g_found',
          questionId: 'q_stale_radar',
          receivedAtEpochMs: nowMs + 100,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('clickable_foreground_push_banner')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'HiderAnswerSheetBody respects bottom system padding and locks cancelled questions',
    (tester) async {
      const cancelledQuestion = RoundQuestion(
        questionId: 'q_cancelled_1',
        roundId: 'round_1',
        questionDefId: 'radar_02_1km',
        category: QuestionCategory.radar,
        title: '1 km Radar',
        promptText: 'Are you within 1 km of me?',
        askCountForDef: 1,
        status: RoundQuestionStatus.cancelled,
        askedByUid: 'u_seeker',
        askedByName: 'Sarah',
        askedAtEpochMs: nowMs - 60_000,
        dueAtEpochMs: nowMs - 10_000,
        timeLimitSec: 300,
        rewardDraw: 2,
        rewardKeep: 1,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            questionRepositoryProvider.overrideWithValue(
              _UxQuestionRepo(const [cancelledQuestion]),
            ),
            gameCatalogProvider.overrideWith(
              (ref) async => const GameCatalog(
                questions: [],
                cards: [],
                okaihauExpressLyrics: '',
                optionalQuestions: [],
              ),
            ),
            serverClockOffsetProvider.overrideWith((ref) => Stream.value(0)),
            clockTickEpochMsProvider.overrideWith(
              (ref) => Stream.value(nowMs),
            ),
          ],
          child: const MediaQuery(
            data: MediaQueryData(
              size: Size(412, 915),
              padding: EdgeInsets.only(bottom: 48),
            ),
            child: MaterialApp(
              home: Scaffold(
                body: HiderAnswerSheetBody(
                  gameId: 'g_ux',
                  question: cancelledQuestion,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('QUESTION CANCELLED'), findsOneWidget);
      expect(find.text('Close'), findsOneWidget);
      expect(find.text('Yes'), findsNothing);

      final padWidget = tester.widget<Padding>(
        find
            .ancestor(
              of: find.byType(SingleChildScrollView),
              matching: find.byType(Padding),
            )
            .first,
      );
      expect(padWidget.padding, const EdgeInsets.fromLTRB(16, 14, 16, 64));
    },
  );

  testWidgets(
    'PushNotificationController auto-dismisses phase alerts after 4s while keeping endgame sticky',
    (tester) async {
      final gateway = _UxPushGateway();
      addTearDown(gateway.dispose);
      final ctrl = PushNotificationController(
        gateway: gateway,
        isWebOverride: false,
      );
      addTearDown(ctrl.dispose);

      await ctrl.initializeForUser('u_hider');

      // Phase alert -> shown immediately, auto-cleared after 4s.
      gateway.fgCtrl.add(
        const IncomingPushAlert(
          id: 'fg_phase_seeking',
          type: 'phase',
          title: 'Seeking Started!',
          body: 'Hiding period complete — Seekers are now hunting.',
          gameId: 'g_ux',
          receivedAtEpochMs: nowMs,
        ),
      );
      await tester.pump();
      expect(ctrl.state.activeAlert?.title, 'Seeking Started!');

      await tester.pump(const Duration(seconds: 4));
      await tester.pump();
      expect(ctrl.state.activeAlert, isNull);

      // Endgame alert -> stays sticky past 4s.
      gateway.fgCtrl.add(
        const IncomingPushAlert(
          id: 'fg_endgame',
          type: 'endgame',
          title: 'ENDGAME STARTED — FREEZE!',
          body: 'Seekers are in your zone off-transit.',
          gameId: 'g_ux',
          receivedAtEpochMs: nowMs + 5000,
        ),
      );
      await tester.pump();
      expect(ctrl.state.activeAlert?.title, 'ENDGAME STARTED — FREEZE!');

      await tester.pump(const Duration(seconds: 6));
      await tester.pump();
      expect(ctrl.state.activeAlert?.title, 'ENDGAME STARTED — FREEZE!');
    },
  );
}
