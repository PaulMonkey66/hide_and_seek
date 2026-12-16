import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hide_and_seek/core/models/game_session.dart';
import 'package:hide_and_seek/core/models/question_def.dart' hide GameScale;
import 'package:hide_and_seek/core/models/round_question.dart';
import 'package:hide_and_seek/features/gameplay/questions/answer_mode_selector.dart';
import 'package:hide_and_seek/features/gameplay/questions/hider_answer_sheet.dart';
import 'package:hide_and_seek/features/gameplay/questions/question_repository.dart';
import 'package:hide_and_seek/features/gameplay/state/round_state_provider.dart';
import 'package:hide_and_seek/features/reference/reference_repository.dart';

class _Step15MockQuestionRepo implements QuestionRepository {
  _Step15MockQuestionRepo({this.evalDoc, List<RoundQuestion>? questions})
      : _questions = questions ?? const [];

  HiderQuestionEval? evalDoc;
  final List<RoundQuestion> _questions;

  bool sentNowCalled = false;
  bool holdCalled = false;
  bool evaluateNowCalled = false;
  String? liedValue;

  @override
  Stream<List<RoundQuestion>> watchRoundQuestions(String gameId, String roundId) =>
      Stream<List<RoundQuestion>>.value(_questions);

  @override
  Stream<List<VaultPhotoItem>> watchHiderVault(String gameId, String roundId) =>
      Stream<List<VaultPhotoItem>>.value(const <VaultPhotoItem>[]);

  @override
  Stream<HiderQuestionEval?> watchHiderQuestionEval(
    String gameId,
    String roundId,
    String questionId,
  ) => Stream<HiderQuestionEval?>.value(evalDoc);

  @override
  Future<({String downloadUrl, String storagePath})> uploadQuestionPhoto({
    required String gameId,
    required String roundId,
    required Uint8List bytes,
    required String folder,
  }) async => (downloadUrl: 'https://example.com/a.jpg', storagePath: 'x.jpg');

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

  @override
  Future<bool> checkTimeout({required String gameId, String? questionId}) async =>
      false;

  @override
  Future<String> saveVaultPhoto({
    required String gameId,
    required String label,
    String? questionDefId,
    required String photoUrl,
    required String storagePath,
  }) async => 'vp_1';

  @override
  Future<void> deleteVaultPhoto({
    required String gameId,
    required String vaultId,
  }) async {}

  @override
  Future<void> evaluateQuestionNow({
    required String gameId,
    required String questionId,
  }) async {
    evaluateNowCalled = true;
  }

  @override
  Future<void> holdAutoSend({
    required String gameId,
    required String questionId,
  }) async {
    holdCalled = true;
  }

  @override
  Future<bool> commitAutoSend({
    required String gameId,
    required String questionId,
  }) async {
    sentNowCalled = true;
    return true;
  }

  @override
  Future<void> lieTricksterAnswer({
    required String gameId,
    required String questionId,
    required String answerValue,
    String? answerNote,
  }) async {
    liedValue = answerValue;
  }

  @override
  Future<void> devSetTricksterCharges({
    required String gameId,
    required int charges,
  }) async {}

  @override
  Future<void> recomputeCutdown({required String gameId}) async {}
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  const nowMs = 1765000000000;

  RoundQuestion sampleRadar() => const RoundQuestion(
    questionId: 'q_radar_1',
    roundId: 'round_1',
    questionDefId: 'radar_02_1_km',
    category: QuestionCategory.radar,
    title: '1 km Radar',
    promptText: 'Are you within 1 km of us?',
    askCountForDef: 1,
    status: RoundQuestionStatus.pending,
    answerModeRequested: 'auto_send',
    askedByUid: 'seeker_1',
    askedByName: 'Alice',
    askedAtEpochMs: nowMs,
    timeLimitSec: 300,
    dueAtEpochMs: nowMs + 300000,
    rewardDraw: 2,
    rewardKeep: 1,
  );

  test('AnsweringPolicy locks both photo and photos keys permanently Manual', () {
    const policy = AnsweringPolicy(
      defaultMode: AnsweringMode.autoSend,
      autoSendGraceSec: 45,
      categoryOverrides: {'radar': AnsweringMode.autoSuggest},
    );
    expect(policy.modeForCategory('photos'), AnsweringMode.manual);
    expect(policy.modeForCategory('photo'), AnsweringMode.manual);
    expect(policy.modeForCategory('radar'), AnsweringMode.autoSuggest);
    expect(policy.modeForCategory('measuring'), AnsweringMode.autoSend);
  });

  testWidgets('AnswerModeSelector locks Photos and switches auto modes', (
    tester,
  ) async {
    AnsweringMode chosen = AnsweringMode.autoSend;
    const policy = AnsweringPolicy(defaultMode: AnsweringMode.autoSend);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnswerModeSelector(
            category: QuestionCategory.photos,
            policy: policy,
            selectedMode: AnsweringMode.manual,
            onChanged: (_) {},
          ),
        ),
      ),
    );
    expect(find.textContaining('Photos are always Manual'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnswerModeSelector(
            category: QuestionCategory.radar,
            policy: policy,
            selectedMode: chosen,
            onChanged: (m) => chosen = m,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Ask Each Time'));
    expect(chosen, AnsweringMode.askEach);
  });

  testWidgets('HiderAnswerSheet displays Option A Reaction Window (Send Now / Hold 4:55)', (
    tester,
  ) async {
    final q = sampleRadar();
    final repo = _Step15MockQuestionRepo(
      questions: [q],
      evalDoc: const HiderQuestionEval(
        questionId: 'q_radar_1',
        hiderUid: 'hider_1',
        effectiveMode: 'auto_send',
        status: HiderEvalStatus.pendingReaction,
        calculatedAnswer: 'Yes',
        confidence: 'exact',
        summary: 'Hider is 420 m from Seeker pin vs 1 km threshold -> Yes.',
        autoSendAtEpochMs: nowMs + 45000,
        isHeldByHider: false,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          questionRepositoryProvider.overrideWithValue(repo),
          serverClockOffsetProvider.overrideWith((ref) => Stream.value(0)),
          clockTickEpochMsProvider.overrideWith((ref) => Stream.value(nowMs)),
          gameCatalogProvider.overrideWith(
            (ref) async => const GameCatalog(
              questions: [],
              cards: [],
              okaihauExpressLyrics: '',
              optionalQuestions: [],
            ),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: HiderAnswerSheetBody(gameId: 'game_1', question: q),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('AUTO-SENDING IN 0:45'), findsOneWidget);
    expect(find.text('Calculated: Yes'), findsOneWidget);
    expect(find.text('Hold (4:55)'), findsOneWidget);
    expect(find.text('Veto'), findsOneWidget);

    await tester.tap(find.text('Hold (4:55)'));
    await tester.pumpAndSettle();
    expect(repo.holdCalled, isTrue);

    await tester.tap(find.text('Send Now'));
    await tester.pumpAndSettle();
    expect(repo.sentNowCalled, isTrue);
  });

  testWidgets('HiderAnswerSheet pauses Auto-Send under Trickster Guard and lets Hider lie', (
    tester,
  ) async {
    final q = sampleRadar();
    final repo = _Step15MockQuestionRepo(
      questions: [q],
      evalDoc: const HiderQuestionEval(
        questionId: 'q_radar_1',
        hiderUid: 'hider_1',
        effectiveMode: 'auto_send',
        status: HiderEvalStatus.tricksterPaused,
        calculatedAnswer: 'Yes',
        confidence: 'exact',
        summary: 'Calculated Yes (420 m).',
        tricksterGuarded: true,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          questionRepositoryProvider.overrideWithValue(repo),
          serverClockOffsetProvider.overrideWith((ref) => Stream.value(0)),
          clockTickEpochMsProvider.overrideWith((ref) => Stream.value(nowMs)),
          gameCatalogProvider.overrideWith(
            (ref) async => const GameCatalog(
              questions: [],
              cards: [],
              okaihauExpressLyrics: '',
              optionalQuestions: [],
            ),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: HiderAnswerSheetBody(gameId: 'game_1', question: q),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('TRICKSTER GUARD'), findsOneWidget);
    expect(find.text('Confirm Truth (Yes)'), findsOneWidget);
    expect(find.text('Lie: No'), findsOneWidget);

    await tester.tap(find.text('Lie: No'));
    await tester.pumpAndSettle();
    expect(repo.liedValue, 'No');
  });

  testWidgets('HiderAnswerSheet supports Ask Each Question Auto-Compute trigger', (
    tester,
  ) async {
    final q = sampleRadar();
    final repo = _Step15MockQuestionRepo(
      questions: [q],
      evalDoc: const HiderQuestionEval(
        questionId: 'q_radar_1',
        hiderUid: 'hider_1',
        effectiveMode: 'ask_each',
        status: HiderEvalStatus.awaitingModeChoice,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          questionRepositoryProvider.overrideWithValue(repo),
          serverClockOffsetProvider.overrideWith((ref) => Stream.value(0)),
          clockTickEpochMsProvider.overrideWith((ref) => Stream.value(nowMs)),
          gameCatalogProvider.overrideWith(
            (ref) async => const GameCatalog(
              questions: [],
              cards: [],
              okaihauExpressLyrics: '',
              optionalQuestions: [],
            ),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: HiderAnswerSheetBody(gameId: 'game_1', question: q),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ASK EACH QUESTION — CHOOSE REPLY MODE'), findsOneWidget);
    await tester.tap(find.text('Auto-Compute Clue'));
    await tester.pumpAndSettle();
    expect(repo.evaluateNowCalled, isTrue);
  });
}
