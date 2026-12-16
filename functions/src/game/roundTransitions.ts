import { getFirestore } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import {
  assignHider,
  type GamePlayerWire,
  type GameScaleWire,
  type UnitSystemWire,
} from './gameLobbyLogic';
import { syncLiveMetaToRtdb } from './liveMetaSync';
import { sendPushToUsers } from '../notifications/sendPush';
import {
  applyBeginSeeking,
  applyDevClearHidingZone,
  applyDevExpireTimer,
  applyDevSetPhase,
  applyDevSwapHider,
  applyLockHidingZone,
  applyMarkFound,
  applyPauseRound,
  applyResumeRound,
  applySetStartStation,
  applyStartHiding,
  applyTriggerPrivateEndgame,
  clearPrivateEndgameState,
  createInitialRoundDocs,
  readPendingQuestionsToCancelInTx,
  stripUndefined,
  writeCancelledQuestionsInTx,
  type CompletedRoundSummaryWire,
  type HiderPrivateStateWire,
  type PendingCancelPlan,
  type RoundDocWire,
  type RoundPhaseWire,
} from './roundLogic';

const VALID_SCALES = new Set<GameScaleWire>(['small', 'medium', 'large']);
const VALID_PHASES = new Set<RoundPhaseWire>([
  'prep',
  'hiding',
  'seeking',
  'endgame',
  'found',
]);

/**
 * Firebase Callable (`roundTransition`): server-authoritative round lifecycle
 * (`prep -> hiding -> seeking -> endgame -> found`), Pause / Rest Period,
 * Hider-private Hiding Zone lock-in, and Early Game Abandon.
 */
export const roundTransition = onCall(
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

      const status = String(gameData.status ?? 'lobby');
      if (status !== 'active' && status !== 'paused') {
        throw new HttpsError(
          'failed-precondition',
          `Cannot run round transitions when game status is "${status}".`,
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

      const nowMs = Date.now();
      const rawScale = String(gameData.scale ?? 'small') as GameScaleWire;
      const scale: GameScaleWire = VALID_SCALES.has(rawScale)
        ? rawScale
        : 'small';
      const unitSystem: UnitSystemWire =
        gameData.unitSystem === 'imperial' ? 'imperial' : 'metric';
      const hiderPlayer = players.find((p) => p.role === 'hider');
      const hiderUid = String(
        gameData.currentHiderUid ?? hiderPlayer?.uid ?? hostUid,
      );
      const seekerUids = players
        .filter((p) => p.uid !== hiderUid)
        .map((p) => p.uid);

      const seeded = createInitialRoundDocs({
        roundNumber,
        hiderUid,
        seekerUids,
        scale,
        unitSystem,
        nowMs,
      });

      let roundDoc: RoundDocWire = roundSnap.exists
        ? (roundSnap.data() as RoundDocWire)
        : seeded.roundDoc;
      let privateDoc: HiderPrivateStateWire = privateSnap.exists
        ? (privateSnap.data() as HiderPrivateStateWire)
        : seeded.hiderPrivateDoc;

      let writeRound = !roundSnap.exists;
      let writePrivate = !privateSnap.exists;
      let pendingCancelPlan: PendingCancelPlan | null = null;
      let pendingPush: {
        uids: string[];
        title: string;
        body: string;
        data: Record<string, string>;
        delaySec?: number;
      } | null = null;
      const gameUpdates: Record<string, unknown> = {
        currentRoundId: roundId,
        updatedAtEpochMs: nowMs,
      };

      const requireHostOrHider = () => {
        if (uid !== hostUid && uid !== roundDoc.hiderUid) {
          throw new HttpsError(
            'permission-denied',
            'Only the host or current Hider can perform this action.',
          );
        }
      };

      const requireHiderOnly = () => {
        if (uid !== roundDoc.hiderUid) {
          throw new HttpsError(
            'permission-denied',
            'Only the current Hider can lock the Hiding Zone.',
          );
        }
      };

      const requireDevHost = () => {
        if (gameData.isDevMode !== true) {
          throw new HttpsError(
            'permission-denied',
            'Developer controls are only enabled in Developer Test Mode games.',
          );
        }
        if (uid !== hostUid) {
          throw new HttpsError(
            'permission-denied',
            'Only the room host can use Developer Test Mode controls.',
          );
        }
      };

      try {
        switch (action) {
          case 'set_start_station': {
            requireHostOrHider();
            roundDoc = applySetStartStation(roundDoc, {
              stationId: String(payload.stationId ?? ''),
              stationName: String(payload.stationName ?? ''),
              nowMs,
            });
            writeRound = true;
            break;
          }

          case 'start_hiding': {
            requireHostOrHider();
            const devDurationRaw = payload.devDurationSec;
            const durationSec =
              typeof devDurationRaw === 'number' && Number.isFinite(devDurationRaw)
                ? devDurationRaw
                : undefined;
            roundDoc = applyStartHiding(roundDoc, { nowMs, durationSec });
            writeRound = true;
            gameUpdates.status = 'active';
            gameUpdates.phase = roundDoc.phase;
            const mins = Math.max(
              1,
              Math.round((roundDoc.timers.hidingDurationSec ?? 1800) / 60),
            );
            pendingPush = {
              uids: playerUids,
              title: 'Hiding Period Started',
              body: `Hider is on the move (${mins} min countdown).`,
              data: { type: 'phase', phase: 'hiding', gameId, roundId },
            };
            break;
          }

          case 'lock_hiding_zone': {
            requireHiderOnly();
            const locked = applyLockHidingZone(roundDoc, privateDoc, {
              stationId: String(payload.stationId ?? ''),
              stationName: String(payload.stationName ?? ''),
              lat: Number(payload.lat),
              lng: Number(payload.lng),
              autoLocked: payload.autoLocked === true,
              nowMs,
            });
            roundDoc = locked.round;
            privateDoc = locked.privateState;
            writeRound = true;
            writePrivate = true;
            break;
          }

          case 'begin_seeking': {
            const hidingEndsAt = roundDoc.timers.hidingEndsAtEpochMs ?? nowMs;
            const timerExpired = nowMs >= hidingEndsAt;
            if (!timerExpired && uid !== hostUid && uid !== roundDoc.hiderUid) {
              throw new HttpsError(
                'failed-precondition',
                'Seekers cannot start Seeking before the hiding timer expires.',
              );
            }

            if (!roundDoc.hidingZoneLocked) {
              const fb = payload.fallbackStation;
              if (
                fb &&
                typeof fb === 'object' &&
                timerExpired
              ) {
                const fbObj = fb as Record<string, unknown>;
                const locked = applyLockHidingZone(roundDoc, privateDoc, {
                  stationId: String(fbObj.stationId ?? ''),
                  stationName: String(fbObj.stationName ?? ''),
                  lat: Number(fbObj.lat),
                  lng: Number(fbObj.lng),
                  autoLocked: true,
                  nowMs,
                });
                roundDoc = locked.round;
                privateDoc = locked.privateState;
                writePrivate = true;
              } else {
                throw new HttpsError(
                  'failed-precondition',
                  'Hider must pick a Hiding Zone station before Seeking begins.',
                );
              }
            }

            roundDoc = applyBeginSeeking(roundDoc, { nowMs });
            writeRound = true;
            gameUpdates.status = 'active';
            gameUpdates.phase = roundDoc.phase;
            pendingPush = {
              uids: playerUids,
              title: 'Seeking Has Begun!',
              body: 'Hiding timer ended — Seekers may depart now.',
              data: { type: 'phase', phase: 'seeking', gameId, roundId },
            };
            break;
          }

          case 'pause_round': {
            roundDoc = applyPauseRound(roundDoc, { nowMs });
            writeRound = true;
            gameUpdates.status = 'paused';
            pendingPush = {
              uids: playerUids.filter((id) => id !== uid),
              title: 'Round Paused',
              body: 'Live hiding clock frozen for a rest break.',
              data: { type: 'pause', gameId, roundId },
            };
            break;
          }

          case 'resume_round': {
            roundDoc = applyResumeRound(roundDoc, { nowMs });
            writeRound = true;
            gameUpdates.status = 'active';
            gameUpdates.phase = roundDoc.phase;
            pendingPush = {
              uids: playerUids.filter((id) => id !== uid),
              title: 'Round Resumed',
              body: 'Clocks are running again!',
              data: { type: 'resume', gameId, roundId },
            };
            break;
          }

          case 'trigger_endgame': {
            const isDevHostOverride =
              gameData.isDevMode === true && uid === hostUid;
            if (uid !== roundDoc.hiderUid && !isDevHostOverride) {
              throw new HttpsError(
                'permission-denied',
                'Only the current Hider can manually start Endgame.',
              );
            }
            const privEndgame = applyTriggerPrivateEndgame(roundDoc, privateDoc, {
              nowMs,
              source: 'manual',
            });
            privateDoc = privEndgame.privateState;
            writePrivate = true;
            pendingPush = {
              uids: [roundDoc.hiderUid],
              title: 'ENDGAME STARTED — FREEZE!',
              body: 'Endgame triggered manually. Freeze in your hiding spot — Seekers see no alert.',
              data: { type: 'endgame', gameId, roundId },
            };
            break;
          }

          case 'mark_found': {
            pendingCancelPlan = await readPendingQuestionsToCancelInTx(
              tx,
              roundRef,
            );
            roundDoc = applyMarkFound(roundDoc, { nowMs });
            writeRound = true;
            gameUpdates.status = 'active';
            gameUpdates.phase = roundDoc.phase;

            const existingCompleted = (
              Array.isArray(gameData.completedRounds)
                ? gameData.completedRounds
                : []
            ) as CompletedRoundSummaryWire[];
            const hiderProfile = players.find((p) => p.uid === roundDoc.hiderUid);
            const rawSec = roundDoc.finalRawHidingSec ?? 0;
            const entry: CompletedRoundSummaryWire = stripUndefined({
              roundNumber: roundDoc.roundNumber,
              hiderUid: roundDoc.hiderUid,
              hiderName: hiderProfile?.displayName ?? 'Hider',
              ...(hiderProfile?.photoUrl
                ? { hiderPhotoUrl: hiderProfile.photoUrl }
                : {}),
              rawHidingSec: rawSec,
              bonusSec: 0,
              totalSec: rawSec,
            });
            const filtered = existingCompleted.filter(
              (r) => r.roundNumber !== roundDoc.roundNumber,
            );
            gameUpdates.completedRounds = [...filtered, entry];
            pendingPush = {
              uids: playerUids,
              title: 'Hider Found!',
              body: `Round ${roundDoc.roundNumber} finished — final clock locked.`,
              data: { type: 'phase', phase: 'found', gameId, roundId },
            };
            break;
          }

          case 'abandon_game': {
            if (uid !== hostUid) {
              throw new HttpsError(
                'permission-denied',
                'Only the host can abandon the game early.',
              );
            }
            pendingCancelPlan = await readPendingQuestionsToCancelInTx(
              tx,
              roundRef,
            );
            if (roundSnap.exists) {
              const cleanedRound: RoundDocWire = {
                ...roundDoc,
                updatedAtEpochMs: nowMs,
              };
              delete cleanedRound.activeQuestionId;
              delete cleanedRound.latePauseQuestionId;
              roundDoc = stripUndefined(cleanedRound);
              writeRound = true;
            }
            gameUpdates.status = 'abandoned';
            gameUpdates.phase = 'abandoned';
            gameUpdates.endedAtEpochMs = nowMs;
            break;
          }

          case 'dev_set_phase': {
            requireDevHost();
            const rawTarget = String(payload.targetPhase ?? '').trim() as RoundPhaseWire;
            if (!VALID_PHASES.has(rawTarget)) {
              throw new HttpsError(
                'invalid-argument',
                `Invalid targetPhase: ${rawTarget}`,
              );
            }
            if (
              rawTarget === 'prep' ||
              rawTarget === 'hiding' ||
              rawTarget === 'found'
            ) {
              pendingCancelPlan = await readPendingQuestionsToCancelInTx(
                tx,
                roundRef,
              );
            }
            const devDurationRaw = payload.devDurationSec;
            const durationSec =
              typeof devDurationRaw === 'number' && Number.isFinite(devDurationRaw)
                ? devDurationRaw
                : undefined;
            if (rawTarget === 'endgame') {
              roundDoc = applyDevSetPhase(roundDoc, {
                targetPhase: 'seeking',
                nowMs,
                durationSec,
              });
              privateDoc = applyTriggerPrivateEndgame(roundDoc, privateDoc, {
                nowMs,
                source: 'manual',
              }).privateState;
              writePrivate = true;
            } else {
              roundDoc = applyDevSetPhase(roundDoc, {
                targetPhase: rawTarget,
                nowMs,
                durationSec,
              });
              privateDoc = clearPrivateEndgameState(privateDoc, nowMs);
              writePrivate = true;
            }
            writeRound = true;
            gameUpdates.status = 'active';
            gameUpdates.phase = roundDoc.phase;
            break;
          }

          case 'dev_swap_role': {
            requireDevHost();
            const targetUid = String(payload.targetUid ?? '').trim();
            if (!playerUids.includes(targetUid)) {
              throw new HttpsError(
                'invalid-argument',
                'Selected player is not in this game.',
              );
            }
            const updatedPlayers = assignHider(players, targetUid);
            const swapped = applyDevSwapHider(roundDoc, privateDoc, {
              newHiderUid: targetUid,
              allPlayerUids: playerUids,
              nowMs,
            });
            roundDoc = swapped.round;
            privateDoc = swapped.privateState;
            writeRound = true;
            writePrivate = true;
            gameUpdates.players = updatedPlayers;
            gameUpdates.currentHiderUid = targetUid;
            break;
          }

          case 'dev_expire_timer': {
            requireDevHost();
            roundDoc = applyDevExpireTimer(roundDoc, { nowMs });
            writeRound = true;
            gameUpdates.status = 'active';
            break;
          }

          case 'dev_clear_zone': {
            requireDevHost();
            const cleared = applyDevClearHidingZone(roundDoc, privateDoc, {
              nowMs,
            });
            roundDoc = cleared.round;
            privateDoc = cleared.privateState;
            writeRound = true;
            writePrivate = true;
            break;
          }

          case 'dev_reset_round': {
            requireDevHost();
            pendingCancelPlan = await readPendingQuestionsToCancelInTx(
              tx,
              roundRef,
            );
            const fresh = createInitialRoundDocs({
              roundNumber,
              hiderUid: roundDoc.hiderUid,
              seekerUids: roundDoc.seekerUids,
              scale,
              unitSystem,
              nowMs,
            });
            roundDoc = fresh.roundDoc;
            privateDoc = fresh.hiderPrivateDoc;
            writeRound = true;
            writePrivate = true;
            gameUpdates.status = 'active';
            gameUpdates.phase = 'prep';
            break;
          }

          case 'sync_live_meta': {
            break;
          }

          case 'dev_test_push': {
            requireDevHost();
            const rawDelay = Number(payload.delaySec ?? 0);
            const delaySec = Number.isFinite(rawDelay)
              ? Math.min(5, Math.max(0, Math.round(rawDelay)))
              : 0;
            pendingPush = {
              uids: [uid],
              title: 'Hide + Seek Push Test',
              body: 'High-priority FCM alerts are working on this device!',
              data: { type: 'test', gameId, roundId },
              delaySec,
            };
            break;
          }

          default:
            throw new HttpsError(
              'invalid-argument',
              `Unsupported round action: ${action}`,
            );
        }
      } catch (e) {
        if (e instanceof HttpsError) throw e;
        throw new HttpsError(
          'failed-precondition',
          e instanceof Error ? e.message : 'Invalid round transition.',
        );
      }

      if (writeRound) {
        tx.set(roundRef, stripUndefined(roundDoc));
      }
      if (writePrivate) {
        tx.set(privateRef, stripUndefined(privateDoc));
      }
      writeCancelledQuestionsInTx(tx, pendingCancelPlan, nowMs);
      tx.update(gameRef, stripUndefined(gameUpdates));

      return {
        ok: true,
        serverNowEpochMs: nowMs,
        roundId,
        phase: gameUpdates.phase ?? roundDoc.phase,
        status: gameUpdates.status ?? status,
        syncMeta: {
          hostUid,
          hiderUid: roundDoc.hiderUid,
          playerUids,
        },
        pendingPush,
      };
    });

    await syncLiveMetaToRtdb(gameId, {
      ...outcome.syncMeta,
      trackerReversed: false,
    });

    if (outcome.pendingPush != null) {
      const push = outcome.pendingPush;
      if ((push.delaySec ?? 0) > 0) {
        await new Promise((resolve) =>
          setTimeout(resolve, (push.delaySec ?? 0) * 1000),
        );
      }
      await sendPushToUsers(push.uids, {
        title: push.title,
        body: push.body,
        data: push.data,
      });
    }

    return {
      ok: outcome.ok,
      serverNowEpochMs: outcome.serverNowEpochMs,
      roundId: outcome.roundId,
      phase: outcome.phase,
      status: outcome.status,
    };
  },
);
