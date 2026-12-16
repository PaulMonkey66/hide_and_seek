import { getDatabase } from 'firebase-admin/database';
import { getFirestore } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import {
  sanitizeAnsweringPolicy,
  type GamePlayerWire,
} from '../game/gameLobbyLogic';
import {
  stripUndefined,
  type HiderPrivateStateWire,
  type RoundDocWire,
} from '../game/roundLogic';
import { sendPushToUsers } from '../notifications/sendPush';
import {
  computeAutoSendSchedule,
  defaultReverseGeocodeStreet,
  evaluateQuestionData,
  loadEvaluationContext,
  resolveAutoEvalLifecycle,
  resolveEffectiveAnswerMode,
  type AutoEvalResultWire,
  type HiderQuestionEvalWire,
} from './evaluateQuestion';
import { recomputeAndPersistRoundCutdown } from '../map_cutdown/recomputeMask';
import {
  applyAnswerQuestion,
  applyQuestionTimeout,
  createPendingQuestion,
  parseQuestionCategory,
  type QuestionDocWire,
  type QuestionSeekerInputWire,
  type VaultPhotoWire,
} from './questionLogic';

/**
 * Evaluates a pending question with full server context and writes
 * `rounds/{roundId}/hiderPrivate/eval_{questionId}` (Hider-only).
 */
export async function computeAndPersistHiderEval(params: {
  db: FirebaseFirestore.Firestore;
  gameId: string;
  roundId: string;
  questionId: string;
  graceSec: number;
}): Promise<HiderQuestionEvalWire | null> {
  const { db, gameId, roundId, questionId, graceSec } = params;
  const gameRef = db.collection('games').doc(gameId);
  const roundRef = gameRef.collection('rounds').doc(roundId);
  const qRef = roundRef.collection('questions').doc(questionId);
  const privateRef = roundRef.collection('hiderPrivate').doc('state');
  const evalRef = roundRef.collection('hiderPrivate').doc(`eval_${questionId}`);

  const [gameSnap, roundSnap, qSnap, privateSnap] = await Promise.all([
    gameRef.get(),
    roundRef.get(),
    qRef.get(),
    privateRef.get(),
  ]);
  if (!gameSnap.exists || !roundSnap.exists || !qSnap.exists) return null;

  const gameData = gameSnap.data() as Record<string, unknown>;
  const roundDoc = roundSnap.data() as RoundDocWire;
  const qDoc = qSnap.data() as QuestionDocWire;
  if (qDoc.status !== 'pending') return null;

  const privateState: HiderPrivateStateWire = privateSnap.exists
    ? (privateSnap.data() as HiderPrivateStateWire)
    : {
        hiderUid: roundDoc.hiderUid,
        zoneRadiusMeters: roundDoc.zoneRadiusMeters,
        updatedAtEpochMs: Date.now(),
      };

  const nowMs = Date.now();
  const effectiveMode =
    (qDoc.effectiveAnswerMode as HiderQuestionEvalWire['effectiveMode']) ??
    resolveEffectiveAnswerMode({
      policy: sanitizeAnsweringPolicy(gameData.answeringPolicy),
      category: qDoc.category,
      requestedMode: qDoc.answerModeRequested,
    });

  let evalResult: AutoEvalResultWire;
  try {
    const ctx = await loadEvaluationContext({
      db,
      storage: getStorage(),
      rtdb: getDatabase(),
      gameId,
      gameData,
      hiderUid: roundDoc.hiderUid,
      seekerUid: qDoc.askedByUid,
    });
    evalResult = await evaluateQuestionData({
      questionDefId: qDoc.questionDefId,
      category: qDoc.category,
      unitSystem: roundDoc.unitSystem,
      seekerInput: qDoc.seekerInput,
      hiderLocation: ctx.hiderLocation,
      seekerLocation: ctx.seekerLocation,
      privateState,
      regionData: ctx.regionData,
      areaPack: ctx.areaPack,
      gtfsHubs: ctx.gtfsHubs,
      nowMs,
      reverseGeocodeStreet:
        qDoc.questionDefId === 'matching_04_street_or_path'
          ? defaultReverseGeocodeStreet
          : undefined,
    });
  } catch (err) {
    const fallbackDoc: HiderQuestionEvalWire = stripUndefined({
      questionId,
      hiderUid: roundDoc.hiderUid,
      effectiveMode,
      status: 'fallback_manual',
      calculatedAnswer: 'Manual Check Required',
      confidence: 'fallback_manual',
      summary: `Auto-evaluation unavailable (${err instanceof Error ? err.message : 'data load failed'}); please answer manually.`,
      isHeldByHider: false,
      tricksterGuarded: false,
      computedAtEpochMs: nowMs,
      updatedAtEpochMs: nowMs,
    });
    await evalRef.set(fallbackDoc);
    return fallbackDoc;
  }

  const lifecycle = resolveAutoEvalLifecycle({
    effectiveMode,
    confidence: evalResult.confidence,
    tricksterChargesRemaining: privateState.tricksterChargesRemaining ?? 0,
    nowMs,
    dueAtEpochMs: qDoc.dueAtEpochMs,
    graceSec,
  });

  const evalDoc: HiderQuestionEvalWire = stripUndefined({
    questionId,
    hiderUid: roundDoc.hiderUid,
    effectiveMode,
    status: lifecycle.status,
    calculatedAnswer: evalResult.calculatedAnswer,
    confidence: evalResult.confidence,
    summary: evalResult.summary,
    details: evalResult.details,
    targetGeometry: evalResult.targetGeometry,
    ...(lifecycle.autoSendAtEpochMs != null
      ? { autoSendAtEpochMs: lifecycle.autoSendAtEpochMs }
      : {}),
    isHeldByHider: false,
    tricksterGuarded: lifecycle.tricksterGuarded,
    computedAtEpochMs: evalResult.computedAtEpochMs,
    updatedAtEpochMs: Date.now(),
  });

  await db.runTransaction(async (tx) => {
    const freshQ = await tx.get(qRef);
    if (!freshQ.exists || (freshQ.data() as QuestionDocWire).status !== 'pending') {
      return;
    }
    tx.set(evalRef, evalDoc);
  });

  return evalDoc;
}

/**
 * Commits an Auto-Send or Hider-confirmed evaluation (`commit_auto_send` or scheduled
 * sweep). Re-evaluates Radar/Thermometer/Held questions against latest RTDB Hider GPS
 * right at commit time so the final position is legally accurate.
 */
export async function executeCommitAutoSend(params: {
  db: FirebaseFirestore.Firestore;
  gameId: string;
  roundId: string;
  questionId: string;
  actorUid: string;
  requireReactionDeadline?: boolean;
}): Promise<{
  committed: boolean;
  alreadyCommitted?: boolean;
  answerValue?: string;
  pushTargetUids?: string[];
  questionTitle?: string;
}> {
  const {
    db,
    gameId,
    roundId,
    questionId,
    actorUid,
    requireReactionDeadline = false,
  } = params;

  const gameRef = db.collection('games').doc(gameId);
  const roundRef = gameRef.collection('rounds').doc(roundId);
  const qRef = roundRef.collection('questions').doc(questionId);
  const privateRef = roundRef.collection('hiderPrivate').doc('state');
  const evalRef = roundRef.collection('hiderPrivate').doc(`eval_${questionId}`);

  const [gameSnap, roundSnap, qSnap, privateSnap, evalSnap] = await Promise.all([
    gameRef.get(),
    roundRef.get(),
    qRef.get(),
    privateRef.get(),
    evalRef.get(),
  ]);

  if (!gameSnap.exists || !roundSnap.exists || !qSnap.exists) {
    throw new HttpsError('not-found', 'Question or round not found.');
  }

  const gameData = gameSnap.data() as Record<string, unknown>;
  const preRound = roundSnap.data() as RoundDocWire;
  const preQ = qSnap.data() as QuestionDocWire;
  const preGameStatus = String(gameData.status ?? '');
  const preGamePhase = String(gameData.phase ?? '');
  const preRoundNum = Number(gameData.roundNumber ?? 1) || 1;
  const preCurrentRoundId = String(
    gameData.currentRoundId ?? `round_${preRoundNum}`,
  );
  if (
    preQ.status !== 'pending' ||
    (preGameStatus !== 'active' && preGameStatus !== 'paused') ||
    (preGamePhase !== 'seeking' && preGamePhase !== 'endgame') ||
    preCurrentRoundId !== roundId ||
    (preRound.phase !== 'seeking' && preRound.phase !== 'endgame')
  ) {
    return { committed: false, alreadyCommitted: true };
  }
  const preEval = evalSnap.exists
    ? (evalSnap.data() as HiderQuestionEvalWire)
    : null;

  if (requireReactionDeadline) {
    if (
      !preEval ||
      preEval.status !== 'pending_reaction' ||
      preEval.tricksterGuarded ||
      preEval.autoSendAtEpochMs == null ||
      Date.now() < preEval.autoSendAtEpochMs
    ) {
      return { committed: false };
    }
  }

  // Re-evaluate Radar/Thermometer/Held (or uncomputed) right at commit time against live GPS.
  let freshEval: AutoEvalResultWire | null = null;
  const needsFreshEval =
    !preEval?.calculatedAnswer ||
    preEval.confidence === 'fallback_manual' ||
    preEval.isHeldByHider ||
    preQ.category === 'radar' ||
    preQ.category === 'thermometer';

  if (needsFreshEval) {
    const privateState: HiderPrivateStateWire = privateSnap.exists
      ? (privateSnap.data() as HiderPrivateStateWire)
      : {
          hiderUid: preRound.hiderUid,
          zoneRadiusMeters: preRound.zoneRadiusMeters,
          updatedAtEpochMs: Date.now(),
        };
    const ctx = await loadEvaluationContext({
      db,
      storage: getStorage(),
      rtdb: getDatabase(),
      gameId,
      gameData,
      hiderUid: preRound.hiderUid,
      seekerUid: preQ.askedByUid,
    });
    freshEval = await evaluateQuestionData({
      questionDefId: preQ.questionDefId,
      category: preQ.category,
      unitSystem: preRound.unitSystem,
      seekerInput: preQ.seekerInput,
      hiderLocation: ctx.hiderLocation,
      seekerLocation: ctx.seekerLocation,
      privateState,
      regionData: ctx.regionData,
      areaPack: ctx.areaPack,
      gtfsHubs: ctx.gtfsHubs,
      nowMs: Date.now(),
    });
  }

  const commitOutcome = await db.runTransaction(async (tx) => {
    const [txGameSnap, txRoundSnap, txQSnap, txEvalSnap] = await Promise.all([
      tx.get(gameRef),
      tx.get(roundRef),
      tx.get(qRef),
      tx.get(evalRef),
    ]);
    if (!txGameSnap.exists || !txRoundSnap.exists || !txQSnap.exists) {
      return { committed: false as const, alreadyCommitted: true };
    }
    const txGame = txGameSnap.data() as Record<string, unknown>;
    const txGameStatus = String(txGame.status ?? '');
    const txGamePhase = String(txGame.phase ?? '');
    const txRoundNum = Number(txGame.roundNumber ?? 1) || 1;
    const txCurrentRoundId = String(
      txGame.currentRoundId ?? `round_${txRoundNum}`,
    );
    const roundDoc = txRoundSnap.data() as RoundDocWire;
    const qDoc = txQSnap.data() as QuestionDocWire;
    if (
      qDoc.status !== 'pending' ||
      (txGameStatus !== 'active' && txGameStatus !== 'paused') ||
      (txGamePhase !== 'seeking' && txGamePhase !== 'endgame') ||
      txCurrentRoundId !== roundId ||
      (roundDoc.phase !== 'seeking' && roundDoc.phase !== 'endgame')
    ) {
      return { committed: false as const, alreadyCommitted: true };
    }

    const evalDoc = txEvalSnap.exists
      ? (txEvalSnap.data() as HiderQuestionEvalWire)
      : null;

    const nowMs = Date.now();
    if (requireReactionDeadline) {
      if (
        !evalDoc ||
        evalDoc.status !== 'pending_reaction' ||
        evalDoc.tricksterGuarded ||
        evalDoc.autoSendAtEpochMs == null ||
        nowMs < evalDoc.autoSendAtEpochMs
      ) {
        return { committed: false as const };
      }
    }

    const answerValue =
      freshEval?.calculatedAnswer ?? evalDoc?.calculatedAnswer ?? '';
    const confidence = freshEval?.confidence ?? evalDoc?.confidence;
    if (!answerValue || confidence === 'fallback_manual') {
      throw new HttpsError(
        'failed-precondition',
        'Automatic result is inconclusive; please submit a manual answer.',
      );
    }

    const targetGeometry =
      (freshEval?.targetGeometry as Record<string, unknown> | undefined) ??
      (evalDoc?.targetGeometry as Record<string, unknown> | undefined);

    const answered = applyAnswerQuestion(roundDoc, qDoc, {
      answerValue,
      answeredByMode: evalDoc?.effectiveMode ?? qDoc.effectiveAnswerMode ?? 'auto_send',
      targetGeometry,
      nowMs,
    });

    tx.set(qRef, stripUndefined(answered.question));
    tx.set(roundRef, stripUndefined(answered.round));
    if (evalDoc) {
      tx.set(
        evalRef,
        stripUndefined({
          ...evalDoc,
          ...(freshEval
            ? {
                calculatedAnswer: freshEval.calculatedAnswer,
                confidence: freshEval.confidence,
                summary: freshEval.summary,
                details: freshEval.details,
                targetGeometry: freshEval.targetGeometry,
                computedAtEpochMs: freshEval.computedAtEpochMs,
              }
            : {}),
          status: 'committed',
          updatedAtEpochMs: nowMs,
        }),
      );
    }
    tx.set(roundRef.collection('events').doc(), {
      type: 'question_answered',
      questionId: answered.question.questionId,
      questionDefId: answered.question.questionDefId,
      title: answered.question.title,
      answerValue: answered.question.answerValue,
      answeredByMode: answered.question.answeredByMode ?? 'auto_send',
      isLate: answered.question.isLate,
      actorUid,
      timestampEpochMs: nowMs,
    });
    tx.update(gameRef, {
      status: answered.round.timers.pausedAtEpochMs != null ? 'paused' : 'active',
      updatedAtEpochMs: nowMs,
    });

    return {
      committed: true as const,
      answerValue: answered.question.answerValue ?? answerValue,
      questionTitle: answered.question.title,
      pushTargetUids:
        roundDoc.seekerUids.length > 0 ? roundDoc.seekerUids : [roundDoc.hiderUid],
    };
  });

  if (commitOutcome.committed) {
    await Promise.all([
      sendPushToUsers(commitOutcome.pushTargetUids, {
        title: `Hider Answered: ${commitOutcome.questionTitle}`,
        body: `Answer: ${commitOutcome.answerValue}`,
        data: {
          type: 'question_answered',
          gameId,
          roundId,
          questionId,
        },
      }),
      recomputeAndPersistRoundCutdown({ db, gameId, roundId }).catch(
        (err) => {
          console.warn('recomputeAndPersistRoundCutdown failed:', err);
          return null;
        },
      ),
    ]);
  }

  return commitOutcome;
}

/**
 * Firebase Callable (`questionAction`):
 * Server-authoritative Step 14 & Step 15 Q&A pipeline (`ask_question`,
 * `answer_question`, `check_timeout`, `save_vault_photo`, `delete_vault_photo`,
 * `evaluate_question_now`, `hold_auto_send`, `commit_auto_send`,
 * `lie_trickster_answer`, `dev_set_trickster`).
 */
export const questionAction = onCall(
  {
    region: 'us-central1',
    invoker: 'public',
    memory: '512MiB',
    timeoutSeconds: 30,
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError('unauthenticated', 'Sign-in required.');
    }

    const uid = request.auth.uid;
    const payload = (request.data ?? {}) as Record<string, unknown>;
    const gameId = String(payload.gameId ?? '').trim();
    const action = String(payload.action ?? '').trim();

    if (!gameId || !action) {
      throw new HttpsError(
        'invalid-argument',
        'gameId and action are required.',
      );
    }

    const db = getFirestore();
    const gameRef = db.collection('games').doc(gameId);

    // Pre-check permissions outside commit_auto_send / evaluate_question_now
    // when those actions need Storage/RTDB lookups outside Firestore transactions.
    if (
      action === 'evaluate_question_now' ||
      action === 'commit_auto_send' ||
      action === 'recompute_cutdown'
    ) {
      const [preGameSnap] = await Promise.all([gameRef.get()]);
      if (!preGameSnap.exists) {
        throw new HttpsError('not-found', 'Game session not found.');
      }
      const gameData = preGameSnap.data() as Record<string, unknown>;
      const hostUid = String(gameData.hostUid ?? '');
      const isDevMode = gameData.isDevMode === true;
      const playerUids = (
        Array.isArray(gameData.playerUids) ? gameData.playerUids : []
      ) as string[];
      if (!playerUids.includes(uid)) {
        throw new HttpsError('permission-denied', 'You are not a member of this game.');
      }
      const roundNumber = Number(gameData.roundNumber ?? 1) || 1;
      const roundId = String(gameData.currentRoundId ?? `round_${roundNumber}`);
      const roundSnap = await gameRef.collection('rounds').doc(roundId).get();
      if (!roundSnap.exists) {
        throw new HttpsError('failed-precondition', 'Active round not initialized.');
      }
      if (action === 'recompute_cutdown') {
        const cutdown = await recomputeAndPersistRoundCutdown({
          db,
          gameId,
          roundId,
        });
        return {
          ok: true,
          appliedQuestionCount: cutdown?.appliedQuestionCount ?? 0,
        };
      }
      const roundDoc = roundSnap.data() as RoundDocWire;
      const preStatus = String(gameData.status ?? '');
      const prePhase = String(gameData.phase ?? '');
      const isLiveQuestionPhase =
        (preStatus === 'active' || preStatus === 'paused') &&
        (prePhase === 'seeking' || prePhase === 'endgame') &&
        (roundDoc.phase === 'seeking' || roundDoc.phase === 'endgame');
      const questionId = String(payload.questionId ?? roundDoc.activeQuestionId ?? '').trim();
      if (!questionId) {
        if (!isLiveQuestionPhase && action === 'commit_auto_send') {
          return {
            ok: true,
            questionId: '',
            committed: false,
            alreadyCommitted: true,
          };
        }
        throw new HttpsError('invalid-argument', 'questionId is required.');
      }
      if (!isLiveQuestionPhase) {
        if (action === 'commit_auto_send') {
          return {
            ok: true,
            questionId,
            committed: false,
            alreadyCommitted: true,
          };
        }
        throw new HttpsError(
          'failed-precondition',
          'This round has already ended.',
        );
      }
      const isHiderOrDevHost = uid === roundDoc.hiderUid || (isDevMode && uid === hostUid);

      if (action === 'evaluate_question_now') {
        if (!isHiderOrDevHost) {
          throw new HttpsError('permission-denied', 'Only Hider can compute clue.');
        }
        const policy = sanitizeAnsweringPolicy(gameData.answeringPolicy);
        const evalDoc = await computeAndPersistHiderEval({
          db,
          gameId,
          roundId,
          questionId,
          graceSec: policy.autoSendGraceSec,
        });
        return {
          ok: true,
          questionId,
          evalStatus: evalDoc?.status,
          calculatedAnswer: evalDoc?.calculatedAnswer,
        };
      }

      const committed = await executeCommitAutoSend({
        db,
        gameId,
        roundId,
        questionId,
        actorUid: uid,
        requireReactionDeadline: !isHiderOrDevHost,
      });
      return {
        ok: true,
        questionId,
        committed: committed.committed,
        alreadyCommitted: committed.alreadyCommitted === true,
      };
    }

    const outcome = await db.runTransaction(async (tx) => {
      const gameSnap = await tx.get(gameRef);
      if (!gameSnap.exists) {
        throw new HttpsError('not-found', 'Game session not found.');
      }

      const gameData = gameSnap.data() as Record<string, unknown>;
      const hostUid = String(gameData.hostUid ?? '');
      const isDevMode = gameData.isDevMode === true;
      const players = (
        Array.isArray(gameData.players) ? gameData.players : []
      ) as GamePlayerWire[];
      const playerUids = (
        Array.isArray(gameData.playerUids) ? gameData.playerUids : []
      ) as string[];

      if (!playerUids.includes(uid)) {
        throw new HttpsError(
          'permission-denied',
          'You are not a member of this game.',
        );
      }

      const roundNumber = Number(gameData.roundNumber ?? 1) || 1;
      const roundId = String(gameData.currentRoundId ?? `round_${roundNumber}`);
      const roundRef = gameRef.collection('rounds').doc(roundId);
      const privateRef = roundRef.collection('hiderPrivate').doc('state');
      const [roundSnap, privateSnap] = await Promise.all([
        tx.get(roundRef),
        tx.get(privateRef),
      ]);
      if (!roundSnap.exists) {
        throw new HttpsError('failed-precondition', 'Active round not initialized.');
      }
      const roundDoc = roundSnap.data() as RoundDocWire;
      const nowMs = Date.now();
      const callerPlayer = players.find((p) => p.uid === uid);
      const callerName = callerPlayer?.displayName ?? 'Player';
      const isDevHost = isDevMode && uid === hostUid;
      const policy = sanitizeAnsweringPolicy(gameData.answeringPolicy);
      const gameStatus = String(gameData.status ?? '');
      const gamePhase = String(gameData.phase ?? '');
      const isRoundAcceptingQuestions =
        (gameStatus === 'active' || gameStatus === 'paused') &&
        (gamePhase === 'seeking' || gamePhase === 'endgame') &&
        (roundDoc.phase === 'seeking' || roundDoc.phase === 'endgame');

      let pendingPush: {
        uids: string[];
        title: string;
        body: string;
        data: Record<string, string>;
      } | null = null;

      try {
        switch (action) {
          case 'ask_question': {
            if (!isRoundAcceptingQuestions) {
              throw new HttpsError(
                'failed-precondition',
                'This round has already ended.',
              );
            }
            if (uid === roundDoc.hiderUid && !isDevHost) {
              throw new HttpsError(
                'permission-denied',
                'Only Seekers can ask questions.',
              );
            }

            const questionsCol = roundRef.collection('questions');
            const existingSnap = await tx.get(questionsCol);
            const existingQuestions = existingSnap.docs.map(
              (d) => d.data() as QuestionDocWire,
            );

            const qRef = questionsCol.doc();
            const rawInput = (
              payload.seekerInput && typeof payload.seekerInput === 'object'
                ? payload.seekerInput
                : {}
            ) as Record<string, unknown>;

            const seekerInput: QuestionSeekerInputWire = {
              seekerLat:
                typeof rawInput.seekerLat === 'number'
                  ? rawInput.seekerLat
                  : undefined,
              seekerLng:
                typeof rawInput.seekerLng === 'number'
                  ? rawInput.seekerLng
                  : undefined,
              thermometerStartLat:
                typeof rawInput.thermometerStartLat === 'number'
                  ? rawInput.thermometerStartLat
                  : undefined,
              thermometerStartLng:
                typeof rawInput.thermometerStartLng === 'number'
                  ? rawInput.thermometerStartLng
                  : undefined,
              thermometerStartAtEpochMs:
                typeof rawInput.thermometerStartAtEpochMs === 'number'
                  ? rawInput.thermometerStartAtEpochMs
                  : undefined,
              thermometerEndLat:
                typeof rawInput.thermometerEndLat === 'number'
                  ? rawInput.thermometerEndLat
                  : undefined,
              thermometerEndLng:
                typeof rawInput.thermometerEndLng === 'number'
                  ? rawInput.thermometerEndLng
                  : undefined,
              thermometerTraveledMeters:
                typeof rawInput.thermometerTraveledMeters === 'number'
                  ? rawInput.thermometerTraveledMeters
                  : undefined,
              customDistanceValue:
                typeof rawInput.customDistanceValue === 'number'
                  ? rawInput.customDistanceValue
                  : undefined,
              customDistanceUnit:
                rawInput.customDistanceUnit != null
                  ? String(rawInput.customDistanceUnit)
                  : undefined,
              transitLinePhotoUrl:
                rawInput.transitLinePhotoUrl != null
                  ? String(rawInput.transitLinePhotoUrl)
                  : undefined,
              clarificationNote:
                rawInput.clarificationNote != null
                  ? String(rawInput.clarificationNote).trim()
                  : undefined,
            };

            const category = parseQuestionCategory(payload.category);
            const requestedMode = String(payload.answerModeRequested ?? '').trim();
            const effectiveMode = resolveEffectiveAnswerMode({
              policy,
              category,
              requestedMode,
            });

            const created = createPendingQuestion({
              round: roundDoc,
              existingQuestions,
              questionId: qRef.id,
              questionDefId: String(payload.questionDefId ?? ''),
              category,
              title: String(payload.title ?? ''),
              promptText: String(payload.promptText ?? ''),
              rewardDraw: Number(payload.rewardDraw ?? 1),
              rewardKeep: Number(payload.rewardKeep ?? 1),
              askedByUid: uid,
              askedByName: callerName,
              answerModeRequested: requestedMode || effectiveMode,
              seekerInput,
              nowMs,
              devTimeLimitSec:
                typeof payload.devTimeLimitSec === 'number'
                  ? payload.devTimeLimitSec
                  : undefined,
              isDevMode,
            });

            created.question.effectiveAnswerMode = effectiveMode;

            tx.set(qRef, stripUndefined(created.question));
            tx.set(roundRef, stripUndefined(created.round));
            if (effectiveMode === 'ask_each') {
              const evalRef = roundRef
                .collection('hiderPrivate')
                .doc(`eval_${created.question.questionId}`);
              tx.set(
                evalRef,
                stripUndefined({
                  questionId: created.question.questionId,
                  hiderUid: roundDoc.hiderUid,
                  effectiveMode: 'ask_each',
                  status: 'awaiting_mode_choice',
                  isHeldByHider: false,
                  tricksterGuarded: false,
                  updatedAtEpochMs: nowMs,
                } satisfies HiderQuestionEvalWire),
              );
            }

            tx.set(roundRef.collection('events').doc(), {
              type: 'question_asked',
              questionId: created.question.questionId,
              questionDefId: created.question.questionDefId,
              category: created.question.category,
              title: created.question.title,
              askCountForDef: created.question.askCountForDef,
              effectiveAnswerMode: effectiveMode,
              actorUid: uid,
              timestampEpochMs: nowMs,
            });
            tx.update(gameRef, { updatedAtEpochMs: nowMs });

            const limitMins = Math.max(
              1,
              Math.round(created.question.timeLimitSec / 60),
            );
            pendingPush = {
              uids: [roundDoc.hiderUid],
              title: `New Question (${created.question.category.toUpperCase()})`,
              body: `${created.question.title} — ${limitMins}m timer started!`,
              data: {
                type: 'question_asked',
                gameId,
                roundId,
                questionId: created.question.questionId,
              },
            };

            return {
              ok: true,
              questionId: created.question.questionId,
              roundId,
              effectiveMode,
              autoSendGraceSec: policy.autoSendGraceSec,
              needsAsyncEval:
                effectiveMode === 'auto_suggest' || effectiveMode === 'auto_send',
              pendingPush,
            };
          }

          case 'hold_auto_send': {
            if (!isRoundAcceptingQuestions) {
              throw new HttpsError(
                'failed-precondition',
                'This round has already ended.',
              );
            }
            if (uid !== roundDoc.hiderUid && !isDevHost) {
              throw new HttpsError(
                'permission-denied',
                'Only the current Hider can hold auto-send.',
              );
            }
            const questionId = String(payload.questionId ?? '').trim();
            if (!questionId) {
              throw new HttpsError('invalid-argument', 'questionId is required.');
            }
            const qRef = roundRef.collection('questions').doc(questionId);
            const evalRef = roundRef
              .collection('hiderPrivate')
              .doc(`eval_${questionId}`);
            const [qSnap, evalSnap] = await Promise.all([
              tx.get(qRef),
              tx.get(evalRef),
            ]);
            if (!qSnap.exists || !evalSnap.exists) {
              throw new HttpsError('not-found', 'Pending auto-evaluation not found.');
            }
            const qDoc = qSnap.data() as QuestionDocWire;
            const evalDoc = evalSnap.data() as HiderQuestionEvalWire;
            if (qDoc.status !== 'pending' || evalDoc.status !== 'pending_reaction') {
              throw new HttpsError(
                'failed-precondition',
                'Auto-send reaction window is no longer active.',
              );
            }
            const heldAtEpochMs = computeAutoSendSchedule({
              nowMs,
              dueAtEpochMs: qDoc.dueAtEpochMs,
              graceSec: policy.autoSendGraceSec,
              isHeldByHider: true,
            });
            tx.set(
              evalRef,
              stripUndefined({
                ...evalDoc,
                isHeldByHider: true,
                autoSendAtEpochMs: heldAtEpochMs,
                updatedAtEpochMs: nowMs,
              }),
            );
            return {
              ok: true,
              questionId,
              autoSendAtEpochMs: heldAtEpochMs,
              pendingPush: null,
            };
          }

          case 'answer_question': {
            if (!isRoundAcceptingQuestions) {
              throw new HttpsError(
                'failed-precondition',
                'This round has already ended.',
              );
            }
            if (uid !== roundDoc.hiderUid && !isDevHost) {
              throw new HttpsError(
                'permission-denied',
                'Only the current Hider can answer questions.',
              );
            }

            const questionId = String(payload.questionId ?? '').trim();
            if (!questionId) {
              throw new HttpsError('invalid-argument', 'questionId is required.');
            }
            const qRef = roundRef.collection('questions').doc(questionId);
            const evalRef = roundRef
              .collection('hiderPrivate')
              .doc(`eval_${questionId}`);
            const [qSnap, evalSnap] = await Promise.all([
              tx.get(qRef),
              tx.get(evalRef),
            ]);
            if (!qSnap.exists) {
              throw new HttpsError('not-found', 'Question not found.');
            }
            const qDoc = qSnap.data() as QuestionDocWire;
            const evalDoc = evalSnap.exists
              ? (evalSnap.data() as HiderQuestionEvalWire)
              : null;

            const answered = applyAnswerQuestion(roundDoc, qDoc, {
              answerValue: String(payload.answerValue ?? ''),
              answerNote:
                payload.answerNote != null
                  ? String(payload.answerNote)
                  : undefined,
              photoUrl:
                payload.photoUrl != null ? String(payload.photoUrl) : undefined,
              fromVaultId:
                payload.fromVaultId != null
                  ? String(payload.fromVaultId)
                  : undefined,
              cannotAnswer: payload.cannotAnswer === true,
              answeredByMode: 'manual',
              targetGeometry: evalDoc?.targetGeometry as
                | Record<string, unknown>
                | undefined,
              nowMs,
            });

            tx.set(qRef, stripUndefined(answered.question));
            tx.set(roundRef, stripUndefined(answered.round));
            if (evalDoc) {
              tx.set(
                evalRef,
                stripUndefined({
                  ...evalDoc,
                  status: 'committed',
                  updatedAtEpochMs: nowMs,
                }),
              );
            }
            tx.set(roundRef.collection('events').doc(), {
              type: 'question_answered',
              questionId: answered.question.questionId,
              questionDefId: answered.question.questionDefId,
              title: answered.question.title,
              answerValue: answered.question.answerValue,
              answeredByMode: 'manual',
              isLate: answered.question.isLate,
              actorUid: uid,
              timestampEpochMs: nowMs,
            });
            tx.update(gameRef, {
              status:
                answered.round.timers.pausedAtEpochMs != null
                  ? 'paused'
                  : 'active',
              updatedAtEpochMs: nowMs,
            });

            const targetUids =
              roundDoc.seekerUids.length > 0 ? roundDoc.seekerUids : [uid];
            pendingPush = {
              uids: targetUids,
              title: `Hider Answered: ${answered.question.title}`,
              body: answered.question.photoUrl
                ? 'Photo reply received — tap to inspect.'
                : `Answer: ${answered.question.answerValue}`,
              data: {
                type: 'question_answered',
                gameId,
                roundId,
                questionId: answered.question.questionId,
              },
            };

            return {
              ok: true,
              questionId: answered.question.questionId,
              roundId,
              needsCutdownRecompute: true,
              pendingPush,
            };
          }

          case 'lie_trickster_answer': {
            if (!isRoundAcceptingQuestions) {
              throw new HttpsError(
                'failed-precondition',
                'This round has already ended.',
              );
            }
            if (uid !== roundDoc.hiderUid && !isDevHost) {
              throw new HttpsError(
                'permission-denied',
                'Only the current Hider can submit a Trickster answer.',
              );
            }
            const questionId = String(payload.questionId ?? '').trim();
            if (!questionId) {
              throw new HttpsError('invalid-argument', 'questionId is required.');
            }
            const privateState = privateSnap.exists
              ? (privateSnap.data() as HiderPrivateStateWire)
              : null;
            const remainingCharges = privateState?.tricksterChargesRemaining ?? 0;
            if (!privateState || remainingCharges <= 0) {
              throw new HttpsError(
                'failed-precondition',
                'No Curse of the Trickster charges remaining.',
              );
            }

            const qRef = roundRef.collection('questions').doc(questionId);
            const evalRef = roundRef
              .collection('hiderPrivate')
              .doc(`eval_${questionId}`);
            const [qSnap, evalSnap] = await Promise.all([
              tx.get(qRef),
              tx.get(evalRef),
            ]);
            if (!qSnap.exists) {
              throw new HttpsError('not-found', 'Question not found.');
            }
            const qDoc = qSnap.data() as QuestionDocWire;
            const evalDoc = evalSnap.exists
              ? (evalSnap.data() as HiderQuestionEvalWire)
              : null;

            const answered = applyAnswerQuestion(roundDoc, qDoc, {
              answerValue: String(payload.answerValue ?? ''),
              answerNote:
                payload.answerNote != null
                  ? String(payload.answerNote)
                  : undefined,
              answeredByMode: 'trickster_lie',
              nowMs,
            });

            tx.set(qRef, stripUndefined(answered.question));
            tx.set(roundRef, stripUndefined(answered.round));
            tx.set(
              privateRef,
              stripUndefined({
                ...privateState,
                tricksterChargesRemaining: Math.max(0, remainingCharges - 1),
                updatedAtEpochMs: nowMs,
              }),
            );
            if (evalDoc) {
              tx.set(
                evalRef,
                stripUndefined({
                  ...evalDoc,
                  status: 'committed',
                  liedViaTrickster: true,
                  updatedAtEpochMs: nowMs,
                }),
              );
            }
            tx.set(roundRef.collection('events').doc(), {
              type: 'question_answered',
              questionId: answered.question.questionId,
              questionDefId: answered.question.questionDefId,
              title: answered.question.title,
              answerValue: answered.question.answerValue,
              isLate: answered.question.isLate,
              actorUid: uid,
              timestampEpochMs: nowMs,
            });
            tx.update(gameRef, {
              status:
                answered.round.timers.pausedAtEpochMs != null
                  ? 'paused'
                  : 'active',
              updatedAtEpochMs: nowMs,
            });

            const targetUids =
              roundDoc.seekerUids.length > 0 ? roundDoc.seekerUids : [uid];
            pendingPush = {
              uids: targetUids,
              title: `Hider Answered: ${answered.question.title}`,
              body: `Answer: ${answered.question.answerValue}`,
              data: {
                type: 'question_answered',
                gameId,
                roundId,
                questionId: answered.question.questionId,
              },
            };

            return {
              ok: true,
              questionId: answered.question.questionId,
              roundId,
              needsCutdownRecompute: true,
              pendingPush,
            };
          }

          case 'dev_set_trickster': {
            if (!isDevHost) {
              throw new HttpsError(
                'permission-denied',
                'Only Dev Mode host can toggle Trickster test charge.',
              );
            }
            const charges = Math.max(
              0,
              Math.min(3, Math.round(Number(payload.charges ?? 0))),
            );
            const privateState: HiderPrivateStateWire = privateSnap.exists
              ? (privateSnap.data() as HiderPrivateStateWire)
              : {
                  hiderUid: roundDoc.hiderUid,
                  zoneRadiusMeters: roundDoc.zoneRadiusMeters,
                  updatedAtEpochMs: nowMs,
                };
            tx.set(
              privateRef,
              stripUndefined({
                ...privateState,
                tricksterChargesRemaining: charges,
                updatedAtEpochMs: nowMs,
              }),
            );
            return {
              ok: true,
              tricksterChargesRemaining: charges,
              pendingPush: null,
            };
          }

          case 'check_timeout': {
            if (!isRoundAcceptingQuestions) {
              return { ok: true, timedOut: false, pendingPush: null };
            }
            const targetId = String(
              payload.questionId ?? roundDoc.activeQuestionId ?? '',
            ).trim();
            if (!targetId) {
              return { ok: true, timedOut: false, pendingPush: null };
            }
            const qRef = roundRef.collection('questions').doc(targetId);
            const qSnap = await tx.get(qRef);
            if (!qSnap.exists) {
              return { ok: true, timedOut: false, pendingPush: null };
            }
            const qDoc = qSnap.data() as QuestionDocWire;
            const res = applyQuestionTimeout(roundDoc, qDoc, nowMs);
            if (!res.changed) {
              return { ok: true, timedOut: false, pendingPush: null };
            }

            tx.set(qRef, stripUndefined(res.question));
            tx.set(roundRef, stripUndefined(res.round));
            tx.update(gameRef, {
              status: 'paused',
              updatedAtEpochMs: nowMs,
            });
            tx.set(roundRef.collection('events').doc(), {
              type: 'question_timed_out',
              questionId: res.question.questionId,
              title: res.question.title,
              actorUid: uid,
              timestampEpochMs: nowMs,
            });

            pendingPush = {
              uids: [roundDoc.hiderUid],
              title: 'Question Timed Out — Clock Paused!',
              body: `Answer "${res.question.title}" now to resume your hiding clock (0 card draws).`,
              data: {
                type: 'question_timed_out',
                gameId,
                roundId,
                questionId: res.question.questionId,
              },
            };

            return { ok: true, timedOut: true, pendingPush };
          }

          case 'save_vault_photo': {
            if (uid !== roundDoc.hiderUid && !isDevHost) {
              throw new HttpsError(
                'permission-denied',
                'Only the current Hider can manage Pre-Taken Photo Vault.',
              );
            }
            const photoUrl = String(payload.photoUrl ?? '').trim();
            const storagePath = String(payload.storagePath ?? '').trim();
            const label = String(payload.label ?? '').trim() || 'Vault Photo';
            const questionDefId = payload.questionDefId
              ? String(payload.questionDefId).trim()
              : undefined;
            if (!photoUrl || !storagePath) {
              throw new HttpsError(
                'invalid-argument',
                'photoUrl and storagePath are required.',
              );
            }

            const vaultRef = roundRef.collection('hiderPrivate').doc('vault');
            const vaultSnap = await tx.get(vaultRef);
            const existingItems = (
              vaultSnap.exists && Array.isArray(vaultSnap.data()?.items)
                ? vaultSnap.data()?.items
                : []
            ) as VaultPhotoWire[];

            const vaultId = `vp_${nowMs}_${Math.floor(Math.random() * 1000)}`;
            const newItem: VaultPhotoWire = stripUndefined({
              vaultId,
              label,
              ...(questionDefId ? { questionDefId } : {}),
              photoUrl,
              storagePath,
              capturedAtEpochMs: nowMs,
            });
            const nextItems = [newItem, ...existingItems].slice(0, 30);

            tx.set(
              vaultRef,
              stripUndefined({
                hiderUid: roundDoc.hiderUid,
                items: nextItems,
                updatedAtEpochMs: nowMs,
              }),
            );
            return { ok: true, vaultId, pendingPush: null };
          }

          case 'delete_vault_photo': {
            if (uid !== roundDoc.hiderUid && !isDevHost) {
              throw new HttpsError(
                'permission-denied',
                'Only the current Hider can manage Pre-Taken Photo Vault.',
              );
            }
            const vaultId = String(payload.vaultId ?? '').trim();
            const vaultRef = roundRef.collection('hiderPrivate').doc('vault');
            const vaultSnap = await tx.get(vaultRef);
            if (!vaultSnap.exists) {
              return { ok: true, pendingPush: null };
            }
            const existingItems = (
              Array.isArray(vaultSnap.data()?.items)
                ? vaultSnap.data()?.items
                : []
            ) as VaultPhotoWire[];
            const nextItems = existingItems.filter((i) => i.vaultId !== vaultId);
            tx.set(
              vaultRef,
              stripUndefined({
                hiderUid: roundDoc.hiderUid,
                items: nextItems,
                updatedAtEpochMs: nowMs,
              }),
            );
            return { ok: true, pendingPush: null };
          }

          default:
            throw new HttpsError(
              'invalid-argument',
              `Unsupported question action: ${action}`,
            );
        }
      } catch (e) {
        if (e instanceof HttpsError) throw e;
        throw new HttpsError(
          'failed-precondition',
          e instanceof Error ? e.message : 'Question action failed.',
        );
      }
    });

    if (
      action === 'ask_question' &&
      'needsAsyncEval' in outcome &&
      outcome.needsAsyncEval === true &&
      'questionId' in outcome &&
      outcome.questionId &&
      'roundId' in outcome &&
      outcome.roundId
    ) {
      await computeAndPersistHiderEval({
        db,
        gameId,
        roundId: outcome.roundId,
        questionId: outcome.questionId,
        graceSec: outcome.autoSendGraceSec ?? 45,
      });
    }

    if (
      outcome.pendingPush != null &&
      'needsCutdownRecompute' in outcome &&
      outcome.needsCutdownRecompute === true &&
      'roundId' in outcome &&
      outcome.roundId
    ) {
      await Promise.all([
        sendPushToUsers(outcome.pendingPush.uids, {
          title: outcome.pendingPush.title,
          body: outcome.pendingPush.body,
          data: outcome.pendingPush.data,
        }),
        recomputeAndPersistRoundCutdown({
          db,
          gameId,
          roundId: outcome.roundId,
        }).catch((err) => {
          console.warn('recomputeAndPersistRoundCutdown failed:', err);
          return null;
        }),
      ]);
    } else if (outcome.pendingPush != null) {
      await sendPushToUsers(outcome.pendingPush.uids, {
        title: outcome.pendingPush.title,
        body: outcome.pendingPush.body,
        data: outcome.pendingPush.data,
      });
    }

    return {
      ok: outcome.ok,
      ...('questionId' in outcome ? { questionId: outcome.questionId } : {}),
      ...('effectiveMode' in outcome
        ? { effectiveMode: outcome.effectiveMode }
        : {}),
      ...('autoSendAtEpochMs' in outcome
        ? { autoSendAtEpochMs: outcome.autoSendAtEpochMs }
        : {}),
      ...('tricksterChargesRemaining' in outcome
        ? { tricksterChargesRemaining: outcome.tricksterChargesRemaining }
        : {}),
      ...('timedOut' in outcome ? { timedOut: outcome.timedOut } : {}),
      ...('vaultId' in outcome ? { vaultId: outcome.vaultId } : {}),
    };
  },
);
