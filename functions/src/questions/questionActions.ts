import { getFirestore } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import type { GamePlayerWire } from '../game/gameLobbyLogic';
import { stripUndefined, type RoundDocWire } from '../game/roundLogic';
import { sendPushToUsers } from '../notifications/sendPush';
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
 * Firebase Callable (`questionAction`):
 * Server-authoritative Step 14 Q&A pipeline (`ask_question`, `answer_question`,
 * `check_timeout`, `save_vault_photo`, `delete_vault_photo`) with 1-active-question
 * locking, server-anchored timers, overdue Hider clock pause, and FCM pushes.
 */
export const questionAction = onCall(
  {
    region: 'us-central1',
    invoker: 'public',
    memory: '256MiB',
    timeoutSeconds: 20,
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
      const roundSnap = await tx.get(roundRef);
      if (!roundSnap.exists) {
        throw new HttpsError('failed-precondition', 'Active round not initialized.');
      }
      const roundDoc = roundSnap.data() as RoundDocWire;
      const nowMs = Date.now();
      const callerPlayer = players.find((p) => p.uid === uid);
      const callerName = callerPlayer?.displayName ?? 'Player';
      const isDevHost = isDevMode && uid === hostUid;

      let pendingPush: {
        uids: string[];
        title: string;
        body: string;
        data: Record<string, string>;
      } | null = null;

      try {
        switch (action) {
          case 'ask_question': {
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

            const created = createPendingQuestion({
              round: roundDoc,
              existingQuestions,
              questionId: qRef.id,
              questionDefId: String(payload.questionDefId ?? ''),
              category: parseQuestionCategory(payload.category),
              title: String(payload.title ?? ''),
              promptText: String(payload.promptText ?? ''),
              rewardDraw: Number(payload.rewardDraw ?? 1),
              rewardKeep: Number(payload.rewardKeep ?? 1),
              askedByUid: uid,
              askedByName: callerName,
              answerModeRequested: String(
                payload.answerModeRequested ?? 'manual',
              ),
              seekerInput,
              nowMs,
              devTimeLimitSec:
                typeof payload.devTimeLimitSec === 'number'
                  ? payload.devTimeLimitSec
                  : undefined,
              isDevMode,
            });

            tx.set(qRef, stripUndefined(created.question));
            tx.set(roundRef, stripUndefined(created.round));
            tx.set(roundRef.collection('events').doc(), {
              type: 'question_asked',
              questionId: created.question.questionId,
              questionDefId: created.question.questionDefId,
              category: created.question.category,
              title: created.question.title,
              askCountForDef: created.question.askCountForDef,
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
              pendingPush,
            };
          }

          case 'answer_question': {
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
            const qSnap = await tx.get(qRef);
            if (!qSnap.exists) {
              throw new HttpsError('not-found', 'Question not found.');
            }
            const qDoc = qSnap.data() as QuestionDocWire;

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
              nowMs,
            });

            tx.set(qRef, stripUndefined(answered.question));
            tx.set(roundRef, stripUndefined(answered.round));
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
              pendingPush,
            };
          }

          case 'check_timeout': {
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

    if (outcome.pendingPush != null) {
      await sendPushToUsers(outcome.pendingPush.uids, {
        title: outcome.pendingPush.title,
        body: outcome.pendingPush.body,
        data: outcome.pendingPush.data,
      });
    }

    return {
      ok: outcome.ok,
      ...('questionId' in outcome ? { questionId: outcome.questionId } : {}),
      ...('timedOut' in outcome ? { timedOut: outcome.timedOut } : {}),
      ...('vaultId' in outcome ? { vaultId: outcome.vaultId } : {}),
    };
  },
);
