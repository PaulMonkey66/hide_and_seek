import { getFirestore } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import type { GamePlayerWire, GameScaleWire, UnitSystemWire } from './gameLobbyLogic';
import {
  applyBeginSeeking,
  applyLockHidingZone,
  applyMarkFound,
  applyPauseRound,
  applyResumeRound,
  applySetStartStation,
  applyStartHiding,
  applyTriggerEndgame,
  createInitialRoundDocs,
  stripUndefined,
  type CompletedRoundSummaryWire,
  type HiderPrivateStateWire,
  type RoundDocWire,
} from './roundLogic';

const VALID_SCALES = new Set<GameScaleWire>(['small', 'medium', 'large']);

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
            break;
          }

          case 'pause_round': {
            roundDoc = applyPauseRound(roundDoc, { nowMs });
            writeRound = true;
            gameUpdates.status = 'paused';
            break;
          }

          case 'resume_round': {
            roundDoc = applyResumeRound(roundDoc, { nowMs });
            writeRound = true;
            gameUpdates.status = 'active';
            gameUpdates.phase = roundDoc.phase;
            break;
          }

          case 'trigger_endgame': {
            requireHostOrHider();
            roundDoc = applyTriggerEndgame(roundDoc, { nowMs });
            writeRound = true;
            gameUpdates.status = 'active';
            gameUpdates.phase = roundDoc.phase;
            break;
          }

          case 'mark_found': {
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
            break;
          }

          case 'abandon_game': {
            if (uid !== hostUid) {
              throw new HttpsError(
                'permission-denied',
                'Only the host can abandon the game early.',
              );
            }
            gameUpdates.status = 'abandoned';
            gameUpdates.phase = 'abandoned';
            gameUpdates.endedAtEpochMs = nowMs;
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
      tx.update(gameRef, stripUndefined(gameUpdates));

      return {
        ok: true,
        serverNowEpochMs: nowMs,
        roundId,
        phase: gameUpdates.phase ?? roundDoc.phase,
        status: gameUpdates.status ?? status,
      };
    });

    return outcome;
  },
);
