import { getFirestore } from 'firebase-admin/firestore';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { stripUndefined, type RoundDocWire } from '../game/roundLogic';
import { sendPushToUsers } from '../notifications/sendPush';
import type { HiderQuestionEvalWire } from './evaluateQuestion';
import { executeCommitAutoSend } from './questionActions';
import { applyQuestionTimeout, type QuestionDocWire } from './questionLogic';

/**
 * Scheduled sweeper (`every 1 minutes`):
 * 1) Commits any pending Option A Auto-Send reaction window whose
 *    `autoSendAtEpochMs` has elapsed (unless held by Trickster Guard),
 *    re-evaluating Radar/Thermometer/Held GPS against latest RTDB fix.
 * 2) Flags overdue unanswered questions (`status = 'paused'`) and sends an
 *    urgent alert even if all phones are locked or offline.
 */
export const onQuestionTimeout = onSchedule(
  {
    schedule: 'every 1 minutes',
    region: 'us-central1',
    memory: '512MiB',
    timeoutSeconds: 30,
  },
  async () => {
    const db = getFirestore();
    const activeGames = await db
      .collection('games')
      .where('status', '==', 'active')
      .get();

    if (activeGames.empty) return;
    const nowMs = Date.now();

    for (const gameSnap of activeGames.docs) {
      const gameData = gameSnap.data() as Record<string, unknown>;
      if (String(gameData.phase ?? '') !== 'seeking') continue;

      const roundNumber = Number(gameData.roundNumber ?? 1) || 1;
      const roundId = String(gameData.currentRoundId ?? `round_${roundNumber}`);
      const roundRef = gameSnap.ref.collection('rounds').doc(roundId);
      const roundPre = await roundRef.get();
      if (!roundPre.exists) continue;
      const preRoundData = roundPre.data() as RoundDocWire;
      const activeQuestionId = preRoundData.activeQuestionId;
      if (!activeQuestionId) continue;

      // 1. Check expired Option A Auto-Send grace window first.
      const evalSnap = await roundRef
        .collection('hiderPrivate')
        .doc(`eval_${activeQuestionId}`)
        .get();
      if (evalSnap.exists) {
        const evalDoc = evalSnap.data() as HiderQuestionEvalWire;
        if (
          evalDoc.status === 'pending_reaction' &&
          !evalDoc.tricksterGuarded &&
          evalDoc.autoSendAtEpochMs != null &&
          nowMs >= evalDoc.autoSendAtEpochMs
        ) {
          try {
            const committed = await executeCommitAutoSend({
              db,
              gameId: gameSnap.id,
              roundId,
              questionId: activeQuestionId,
              actorUid: 'system_auto_send',
              requireReactionDeadline: true,
            });
            if (committed.committed) continue;
          } catch {
            // Fall through to overdue timeout check if auto-commit fails.
          }
        }
      }

      // 2. Otherwise enforce hard 5/10/20m deadline -> clock pause.
      const outcome = await db.runTransaction(async (tx) => {
        const freshRoundSnap = await tx.get(roundRef);
        const qRef = roundRef.collection('questions').doc(activeQuestionId);
        const qSnap = await tx.get(qRef);
        if (!freshRoundSnap.exists || !qSnap.exists) return null;

        const roundDoc = freshRoundSnap.data() as RoundDocWire;
        const qDoc = qSnap.data() as QuestionDocWire;
        const res = applyQuestionTimeout(roundDoc, qDoc, nowMs);
        if (!res.changed) return null;

        tx.set(qRef, stripUndefined(res.question));
        tx.set(roundRef, stripUndefined(res.round));
        tx.update(gameSnap.ref, {
          status: 'paused',
          updatedAtEpochMs: nowMs,
        });
        tx.set(roundRef.collection('events').doc(), {
          type: 'question_timed_out',
          questionId: res.question.questionId,
          title: res.question.title,
          actorUid: 'system_scheduler',
          timestampEpochMs: nowMs,
        });

        return {
          hiderUid: roundDoc.hiderUid,
          gameId: gameSnap.id,
          roundId,
          questionId: res.question.questionId,
          title: res.question.title,
        };
      });

      if (outcome != null) {
        await sendPushToUsers([outcome.hiderUid], {
          title: 'Question Timed Out — Clock Paused!',
          body: `Answer "${outcome.title}" now to resume your hiding clock (0 card draws).`,
          data: {
            type: 'question_timed_out',
            gameId: outcome.gameId,
            roundId: outcome.roundId,
            questionId: outcome.questionId,
          },
        });
      }
    }
  },
);
