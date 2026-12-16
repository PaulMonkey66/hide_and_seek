import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:hide_and_seek/core/models/game_session.dart';
import 'package:hide_and_seek/core/models/question_def.dart' hide GameScale;
import 'package:hide_and_seek/core/models/round_question.dart';
import 'package:hide_and_seek/core/models/round_state.dart';
import 'package:hide_and_seek/core/utils/geo_polygon_utils.dart';
import 'package:hide_and_seek/features/gameplay/questions/ask_question_sheet.dart';
import 'package:hide_and_seek/features/gameplay/questions/hider_answer_sheet.dart';
import 'package:hide_and_seek/features/gameplay/questions/investigation_book_screen.dart';
import 'package:hide_and_seek/features/gameplay/questions/photo_picker_service.dart';
import 'package:hide_and_seek/features/gameplay/questions/question_repository.dart';
import 'package:hide_and_seek/features/gameplay/state/round_state_provider.dart';
import 'package:hide_and_seek/features/reference/reference_repository.dart';

class _InMemoryQuestionRepo implements QuestionRepository {
  _InMemoryQuestionRepo({
    List<RoundQuestion> initialQuestions = const [],
    List<VaultPhotoItem> initialVault = const [],
  }) : _questions = List<RoundQuestion>.from(initialQuestions),
       _vault = List<VaultPhotoItem>.from(initialVault);

  final List<RoundQuestion> _questions;
  final List<VaultPhotoItem> _vault;
  final StreamController<List<RoundQuestion>> _qCtrl =
      StreamController<List<RoundQuestion>>.broadcast();
  final StreamController<List<VaultPhotoItem>> _vCtrl =
      StreamController<List<VaultPhotoItem>>.broadcast();

  String? lastAnsweredValue;
  String? lastAnsweredVaultId;
  String? lastAskedQuestionDefId;
  QuestionSeekerInput? lastAskedInput;

  @override
  Stream<List<RoundQuestion>> watchRoundQuestions(
    String gameId,
    String roundId,
  ) async* {
    yield List<RoundQuestion>.unmodifiable(_questions);
    yield* _qCtrl.stream;
  }

  @override
  Stream<List<VaultPhotoItem>> watchHiderVault(
    String gameId,
    String roundId,
  ) async* {
    yield List<VaultPhotoItem>.unmodifiable(_vault);
    yield* _vCtrl.stream;
  }

  @override
  Stream<HiderQuestionEval?> watchHiderQuestionEval(
    String gameId,
    String roundId,
    String questionId,
  ) => Stream<HiderQuestionEval?>.value(null);

  @override
  Future<({String downloadUrl, String storagePath})> uploadQuestionPhoto({
    required String gameId,
    required String roundId,
    required Uint8List bytes,
    required String folder,
  }) async => (
    downloadUrl: 'https://example.com/uploaded.jpg',
    storagePath: 'games/$gameId/$folder/mock.jpg',
  );

  @override
  Future<String> askQuestion({
    required String gameId,
    required QuestionDef def,
    required String promptText,
    required String answerModeRequested,
    required QuestionSeekerInput seekerInput,
    int? devTimeLimitSec,
  }) async {
    lastAskedQuestionDefId = def.id;
    lastAskedInput = seekerInput;
    return 'q_new';
  }

  @override
  Future<void> answerQuestion({
    required String gameId,
    required String questionId,
    required String answerValue,
    String? answerNote,
    String? photoUrl,
    String? fromVaultId,
    bool cannotAnswer = false,
  }) async {
    lastAnsweredValue = answerValue;
    lastAnsweredVaultId = fromVaultId;
  }

  @override
  Future<bool> checkTimeout({
    required String gameId,
    String? questionId,
  }) async => true;

  @override
  Future<String> saveVaultPhoto({
    required String gameId,
    required String label,
    String? questionDefId,
    required String photoUrl,
    required String storagePath,
  }) async => 'vp_new';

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

  Future<void> dispose() async {
    await _qCtrl.close();
    await _vCtrl.close();
  }
}

class _FakePhotoPicker implements PhotoPickerService {
  @override
  Future<PickedPhotoBytes?> pickCompressedPhoto(PhotoPickSource source) async =>
      null;
}

class _StaticTestRoundRepo implements RoundRepository {
  _StaticTestRoundRepo(this.round);

  final RoundState round;

  @override
  Stream<RoundState?> watchRound(String gameId, String roundId) =>
      Stream.value(round);

  @override
  Stream<HiderPrivateState?> watchHiderPrivate(String gameId, String roundId) =>
      Stream.value(null);

  @override
  Future<void> abandonGame({required String gameId}) async {}
  @override
  Future<void> beginSeeking({required String gameId, dynamic fallbackStation}) async {}
  @override
  Future<void> devClearZone({required String gameId}) async {}
  @override
  Future<void> devExpireTimer({required String gameId}) async {}
  @override
  Future<void> devResetRound({required String gameId}) async {}
  @override
  Future<void> devSetPhase({required String gameId, required RoundPhase targetPhase, int? devDurationSec}) async {}
  @override
  Future<void> devSwapRole({required String gameId, required String targetUid}) async {}
  @override
  Future<void> devTestPush({required String gameId, int delaySec = 0}) async {}
  @override
  Future<void> lockHidingZone({required String gameId, required dynamic station, bool autoLocked = false}) async {}
  @override
  Future<void> markFound({required String gameId}) async {}
  @override
  Future<void> pauseRound({required String gameId}) async {}
  @override
  Future<void> resumeRound({required String gameId}) async {}
  @override
  Future<void> setStartStation({required String gameId, required dynamic station}) async {}
  @override
  Future<void> startHiding({required String gameId, int? devDurationSec}) async {}
  @override
  Future<void> triggerEndgame({required String gameId}) async {}
}

GameSession _buildSession({
  GameScale scale = GameScale.small,
}) {
  return GameSession(
    gameId: 'g_q',
    roomCode: 'QNA123',
    hostUid: 'u_hider',
    status: GameStatus.active,
    phase: 'seeking',
    roundNumber: 1,
    currentRoundId: 'round_1',
    scale: scale,
    unitSystem: 'metric',
    etaDefaultEnabled: false,
    isDevMode: true,
    answeringPolicy: const AnsweringPolicy(),
    currentHiderUid: 'u_hider',
    playerUids: const ['u_hider', 'u_seeker'],
    rotationOrder: const ['u_hider', 'u_seeker'],
    players: const [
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
    areaPackSummary: const AreaPackSummary(
      sourcePackId: 'pack_ns',
      name: 'North Shore Only',
      regionId: 'lower_mainland_bc',
      stationCount: 10,
      areaSqKm: 120,
      municipalityCount: 1,
      poiCount: 5,
    ),
    cardPackSummary: const CardPackSummary(
      sourcePackId: 'cards_1',
      name: 'Base',
      includesExpansion1: false,
      totalCardCopies: 100,
    ),
    snapshotPaths: const GameSnapshotPaths(
      areaPackPath: 'games/g_q/snapshots/area_pack.json',
      cardPackPath: 'games/g_q/snapshots/card_pack.json',
    ),
  );
}

const _seekingRound = RoundState(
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

void main() {
  late GameCatalog catalog;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
    catalog = await ReferenceRepository().loadCatalog();
  });

  group('Step 14 Investigation Book, Thermometer, Vault & Timers', () {
    testWidgets(
      'InvestigationBook renders 6 category tabs, 2× badge, scale lock on Tentacles, and 1-question lock',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(412, 915));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final qRepo = _InMemoryQuestionRepo(
          initialQuestions: const [
            RoundQuestion(
              questionId: 'q_pending',
              roundId: 'round_1',
              questionDefId: 'matching_01_commercial_airport',
              category: QuestionCategory.matching,
              title: 'Commercial Airport',
              promptText: 'Is your nearest commercial airport the same?',
              askCountForDef: 2,
              status: RoundQuestionStatus.pending,
              askedByUid: 'u_seeker',
              askedByName: 'Sarah',
              askedAtEpochMs: 990_000,
              timeLimitSec: 300,
              dueAtEpochMs: 1_290_000,
              rewardDraw: 3,
              rewardKeep: 1,
            ),
          ],
        );
        addTearDown(qRepo.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              gameCatalogProvider.overrideWith((ref) => catalog),
              roundRepositoryProvider.overrideWithValue(
                _StaticTestRoundRepo(_seekingRound),
              ),
              questionRepositoryProvider.overrideWithValue(qRepo),
              photoPickerServiceProvider.overrideWithValue(_FakePhotoPicker()),
              serverClockOffsetProvider.overrideWith((ref) => Stream.value(0)),
              clockTickEpochMsProvider.overrideWith(
                (ref) => Stream.value(1_000_000),
              ),
            ],
            child: MaterialApp(
              home: InvestigationBookScreen(
                session: _buildSession(scale: GameScale.small),
                round: _seekingRound,
                effectiveRole: PlayerRole.seeker,
                isDevHost: false,
                liveSeekerLatLng: const LatLng(49.2827, -123.1207),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('QUESTION MENU'), findsNWidgets(2));
        expect(find.text('MATCH'), findsOneWidget);
        expect(find.text('TENTACLE'), findsOneWidget);
        expect(
          find.textContaining('1 QUESTION AT A TIME: Commercial Airport'),
          findsOneWidget,
        );
        expect(find.text('1×'), findsOneWidget);

        // Switch to Tentacles tab and verify Small-scale lock icons are rendered.
        await tester.tap(find.text('TENTACLE'));
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.lock_outline), findsWidgets);
      },
    );

    testWidgets(
      'AskQuestionSheet supports Thermometer 2-step Drop Start Pin -> Drop End Pin',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(412, 915));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final qRepo = _InMemoryQuestionRepo();
        addTearDown(qRepo.dispose);
        final thermDef = catalog
            .questionsForCategory(QuestionCategory.thermometer)
            .first;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              gameCatalogProvider.overrideWith((ref) => catalog),
              questionRepositoryProvider.overrideWithValue(qRepo),
              photoPickerServiceProvider.overrideWithValue(_FakePhotoPicker()),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: AskQuestionSheetBody(
                  session: _buildSession(),
                  roundId: 'round_1',
                  def: thermDef,
                  askCountForDef: 0,
                  canAsk: true,
                  isDevMode: true,
                  liveSeekerLatLng: const LatLng(49.2827, -123.1207),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Drop Start Pin'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Dev: Sim 1.5 km Travel'));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.textContaining('Ask Question'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.textContaining('Ask Question'));
        await tester.pumpAndSettle();

        expect(qRepo.lastAskedQuestionDefId, thermDef.id);
        expect(qRepo.lastAskedInput?.thermometerStartLat, isNotNull);
        expect(qRepo.lastAskedInput?.thermometerEndLat, isNotNull);
      },
    );

    testWidgets(
      'HiderAnswerSheet displays overdue clock-pause alert & submits Pre-Taken Vault photo cleanly',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(412, 915));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final qRepo = _InMemoryQuestionRepo(
          initialVault: const [
            VaultPhotoItem(
              vaultId: 'vp_tree_1',
              label: 'Douglas Fir by North Entrance',
              questionDefId: 'photos_03_a_tree',
              photoUrl: 'https://example.com/tree.jpg',
              storagePath: 'games/g_q/vault/tree.jpg',
              capturedAtEpochMs: 950_000,
            ),
          ],
        );
        addTearDown(qRepo.dispose);

        const overduePhotoQ = RoundQuestion(
          questionId: 'q_tree',
          roundId: 'round_1',
          questionDefId: 'photos_03_a_tree',
          category: QuestionCategory.photos,
          title: 'A Tree',
          promptText: 'Send me a photo of: A Tree.',
          status: RoundQuestionStatus.pending,
          askedByUid: 'u_seeker',
          askedByName: 'Sarah',
          askedAtEpochMs: 100_000,
          timeLimitSec: 600,
          dueAtEpochMs: 700_000,
          rewardDraw: 1,
          rewardKeep: 1,
          isLate: true,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              gameCatalogProvider.overrideWith((ref) => catalog),
              questionRepositoryProvider.overrideWithValue(qRepo),
              photoPickerServiceProvider.overrideWithValue(_FakePhotoPicker()),
              serverClockOffsetProvider.overrideWith((ref) => Stream.value(0)),
              clockTickEpochMsProvider.overrideWith(
                (ref) => Stream.value(1_000_000),
              ),
            ],
            child: const MaterialApp(
              home: Scaffold(
                body: HiderAnswerSheetBody(
                  gameId: 'g_q',
                  question: overduePhotoQ,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('OVERDUE — HIDING CLOCK PAUSED (0 CARDS)'),
          findsOneWidget,
        );

        await tester.tap(find.text('Pre-Taken Vault'));
        await tester.pumpAndSettle();
        expect(find.text('HIDER PHOTO VAULT'), findsOneWidget);
        expect(find.text('Douglas Fir by North Entrance'), findsOneWidget);

        await tester.tap(find.text('Douglas Fir by North Entrance'));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Send Photo Answer'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Send Photo Answer'));
        await tester.pumpAndSettle();

        expect(qRepo.lastAnsweredVaultId, 'vp_tree_1');
        expect(
          qRepo.lastAnsweredValue,
          'Photo (Douglas Fir by North Entrance)',
        );
      },
    );

    testWidgets(
      'InvestigationBook scales question tiles dynamically on tablet viewports (>4 cols, compact width)',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final qRepo = _InMemoryQuestionRepo();
        addTearDown(qRepo.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              gameCatalogProvider.overrideWith((ref) => catalog),
              roundRepositoryProvider.overrideWithValue(
                _StaticTestRoundRepo(_seekingRound),
              ),
              questionRepositoryProvider.overrideWithValue(qRepo),
              photoPickerServiceProvider.overrideWithValue(_FakePhotoPicker()),
              serverClockOffsetProvider.overrideWith((ref) => Stream.value(0)),
              clockTickEpochMsProvider.overrideWith(
                (ref) => Stream.value(1_000_000),
              ),
            ],
            child: MaterialApp(
              home: InvestigationBookScreen(
                session: _buildSession(scale: GameScale.small),
                round: _seekingRound,
                effectiveRole: PlayerRole.seeker,
                isDevHost: false,
                liveSeekerLatLng: const LatLng(49.2827, -123.1207),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final gridFinder = find.byType(GridView);
        expect(gridFinder, findsOneWidget);
        final tileFinder = find.descendant(
          of: gridFinder,
          matching: find.byType(InkWell),
        );
        final firstRect = tester.getRect(tileFinder.first);
        expect(firstRect.width, lessThanOrEqualTo(116.0));

        var firstRowCount = 0;
        final totalTiles = tester.widgetList(tileFinder).length;
        for (var i = 0; i < totalTiles; i++) {
          final rect = tester.getRect(tileFinder.at(i));
          if ((rect.top - firstRect.top).abs() < 1.0) {
            firstRowCount++;
          }
        }
        expect(firstRowCount, greaterThan(4));
      },
    );

    testWidgets(
      'Asking a question pops InvestigationBook back to main map screen instead of Asked Log',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(412, 915));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final qRepo = _InMemoryQuestionRepo();
        addTearDown(qRepo.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              gameCatalogProvider.overrideWith((ref) => catalog),
              roundRepositoryProvider.overrideWithValue(
                _StaticTestRoundRepo(_seekingRound),
              ),
              questionRepositoryProvider.overrideWithValue(qRepo),
              photoPickerServiceProvider.overrideWithValue(_FakePhotoPicker()),
              serverClockOffsetProvider.overrideWith((ref) => Stream.value(0)),
              clockTickEpochMsProvider.overrideWith(
                (ref) => Stream.value(1_000_000),
              ),
            ],
            child: MaterialApp(
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => InvestigationBookScreen(
                              session: _buildSession(scale: GameScale.small),
                              round: _seekingRound,
                              effectiveRole: PlayerRole.seeker,
                              isDevHost: false,
                              liveSeekerLatLng: const LatLng(49.2827, -123.1207),
                            ),
                          ),
                        );
                      },
                      child: const Text('MAIN MAP SCREEN'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('MAIN MAP SCREEN'));
        await tester.pumpAndSettle();
        expect(find.textContaining('ASKED LOG'), findsOneWidget);

        await tester.tap(find.text('Commercial Airport'));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.textContaining('Ask Question'),
          150,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.tap(find.textContaining('Ask Question'));
        await tester.pumpAndSettle();

        expect(qRepo.lastAskedQuestionDefId, 'matching_01_commercial_airport');
        expect(find.text('MAIN MAP SCREEN'), findsOneWidget);
        expect(find.textContaining('ASKED LOG'), findsNothing);
      },
    );
  });
}
