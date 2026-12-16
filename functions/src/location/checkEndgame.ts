import { getFirestore } from 'firebase-admin/firestore';
import { onValueWritten } from 'firebase-functions/v2/database';
import {
  stripUndefined,
  type HiderPrivateStateWire,
  type RoundDocWire,
} from '../game/roundLogic';
import { sendPushToUsers } from '../notifications/sendPush';
import { evaluateSeekerZonePing } from './endgameLogic';

/**
 * RTDB trigger (`checkEndgame`): evaluates every Seeker live GPS update against
 * the Hider's private Hiding Zone (`hiderPrivate/state`).
 *
 * Strictly writes Endgame state ONLY to `hiderPrivate/state` and alerts ONLY
 * `hiderUid` via high-priority FCM — Seekers' UI stays on `Seeking` with zero leak.
 */
export const checkEndgame = onValueWritten(
  {
    ref: '/liveLocations/{gameId}/seekers/{seekerUid}',
    instance: 'hide-and-seek-van-default-rtdb',
    region: 'us-central1',
    memory: '256MiB',
    timeoutSeconds: 20,
  },
  async (event) => {
    const afterVal = event.data.after.val();
    if (!afterVal || typeof afterVal !== 'object') return;

    const record = afterVal as Record<string, unknown>;
    const lat = Number(record.lat);
    const lng = Number(record.lng);
    const speedMps = Number(record.speedMps ?? 0);
    if (!Number.isFinite(lat) || !Number.isFinite(lng)) return;

    const gameId = String(event.params.gameId ?? '').trim();
    const seekerUid = String(event.params.seekerUid ?? '').trim();
    if (!gameId || !seekerUid) return;

    const db = getFirestore();
    const gameRef = db.collection('games').doc(gameId);
    const gameSnap = await gameRef.get();
    if (!gameSnap.exists) return;

    const gameData = gameSnap.data() as Record<string, unknown>;
    const status = String(gameData.status ?? '');
    const phase = String(gameData.phase ?? '');
    if (status !== 'active' || phase !== 'seeking') return;

    const roundNumber = Number(gameData.roundNumber ?? 1) || 1;
    const roundId = String(gameData.currentRoundId ?? `round_${roundNumber}`);
    const roundRef = gameRef.collection('rounds').doc(roundId);
    const privateRef = roundRef.collection('hiderPrivate').doc('state');

    const outcome = await db.runTransaction(async (tx) => {
      const [txGameSnap, roundSnap, privateSnap] = await Promise.all([
        tx.get(gameRef),
        tx.get(roundRef),
        tx.get(privateRef),
      ]);
      if (!txGameSnap.exists || !roundSnap.exists || !privateSnap.exists) {
        return null;
      }

      const txGame = txGameSnap.data() as Record<string, unknown>;
      const txStatus = String(txGame.status ?? '');
      const txPhase = String(txGame.phase ?? '');
      const txRoundNumber = Number(txGame.roundNumber ?? 1) || 1;
      const txRoundId = String(
        txGame.currentRoundId ?? `round_${txRoundNumber}`,
      );
      if (
        txStatus !== 'active' ||
        txPhase !== 'seeking' ||
        txRoundId !== roundId
      ) {
        return null;
      }

      const roundDoc = roundSnap.data() as RoundDocWire;
      const privateDoc = privateSnap.data() as HiderPrivateStateWire;

      if (
        roundDoc.phase !== 'seeking' ||
        !roundDoc.hidingZoneLocked ||
        seekerUid === roundDoc.hiderUid
      ) {
        return null;
      }

      const evalResult = evaluateSeekerZonePing({
        privateState: privateDoc,
        seekerUid,
        lat,
        lng,
        speedMps: Number.isFinite(speedMps) ? speedMps : 0,
        nowMs: Date.now(),
      });

      if (evalResult.privateStateChanged) {
        tx.set(privateRef, stripUndefined(evalResult.updatedPrivateState));
      }

      if (!evalResult.shouldTrigger) {
        return { triggered: false as const };
      }

      return {
        triggered: true as const,
        hiderUid: roundDoc.hiderUid,
        roundId,
        stationName: privateDoc.chosenStationName,
      };
    });

    if (outcome?.triggered) {
      await sendPushToUsers([outcome.hiderUid], {
        title: 'ENDGAME STARTED — FREEZE!',
        body: 'Seekers are in your hiding zone off-transit. Stay put in your hiding spot!',
        data: {
          type: 'endgame',
          gameId,
          roundId: outcome.roundId,
        },
      });
    }
  },
);
