import { getFirestore } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import {
  deleteLiveMetaFromRtdb,
  syncLiveMetaToRtdb,
} from './liveMetaSync';
import {
  createInitialRoundDocs,
  readPendingQuestionsToCancelInTx,
  stripUndefined,
  writeCancelledQuestionsInTx,
  type RoundDocWire,
} from './roundLogic';
import {
  assignHider,
  buildImmutableSnapshotJson,
  generateRoomCode,
  normalizeRoomCode,
  randomizeRolesAndOrder,
  sanitizeAnsweringPolicy,
  validateStartRoundPlayers,
  type GamePlayerWire,
  type GameScaleWire,
  type UnitSystemWire,
} from './gameLobbyLogic';

const VALID_SCALES = new Set<GameScaleWire>(['small', 'medium', 'large']);

async function allocateUniqueRoomCode(
  db: FirebaseFirestore.Firestore,
): Promise<string> {
  for (let attempt = 0; attempt < 8; attempt++) {
    const candidate = generateRoomCode();
    const existing = await db
      .collection('games')
      .where('roomCode', '==', candidate)
      .where('status', 'in', ['lobby', 'active', 'paused'])
      .limit(1)
      .get();
    if (existing.empty) return candidate;
  }
  throw new HttpsError(
    'resource-exhausted',
    'Could not allocate a unique room code. Please retry.',
  );
}

/**
 * Firebase Callable (`createGame`): allocates a unique 6-character room code,
 * writes immutable AreaPack & CardPack snapshots to Cloud Storage under
 * `games/{gameId}/snapshots/`, and creates `games/{gameId}` in Firestore.
 */
export const createGame = onCall(
  {
    region: 'us-central1',
    invoker: 'public',
    memory: '256MiB',
    timeoutSeconds: 30,
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError('unauthenticated', 'Sign-in required.');
    }

    const uid = request.auth.uid;
    const payload = (request.data ?? {}) as Record<string, unknown>;
    const rawScale = String(payload.scale ?? 'small') as GameScaleWire;
    const scale: GameScaleWire = VALID_SCALES.has(rawScale) ? rawScale : 'small';
    const unitSystem: UnitSystemWire =
      payload.unitSystem === 'imperial' ? 'imperial' : 'metric';
    const etaDefaultEnabled = payload.etaDefaultEnabled === true;
    const isDevMode = payload.isDevMode === true;
    const answeringPolicy = sanitizeAnsweringPolicy(payload.answeringPolicy);

    const areaSnapshotRaw = payload.areaPackSnapshot;
    const cardSnapshotRaw = payload.cardPackSnapshot;
    if (
      !areaSnapshotRaw ||
      typeof areaSnapshotRaw !== 'object' ||
      !cardSnapshotRaw ||
      typeof cardSnapshotRaw !== 'object'
    ) {
      throw new HttpsError(
        'invalid-argument',
        'Both areaPackSnapshot and cardPackSnapshot are required.',
      );
    }

    const areaSnapshot = buildImmutableSnapshotJson(
      areaSnapshotRaw as Record<string, unknown>,
    );
    const cardSnapshot = buildImmutableSnapshotJson(
      cardSnapshotRaw as Record<string, unknown>,
    );

    const displayName =
      typeof payload.hostDisplayName === 'string' &&
      payload.hostDisplayName.trim().length > 0
        ? payload.hostDisplayName.trim()
        : request.auth.token.name || 'Host Player';
    const photoUrl =
      typeof payload.hostPhotoUrl === 'string' &&
      payload.hostPhotoUrl.trim().length > 0
        ? payload.hostPhotoUrl.trim()
        : request.auth.token.picture;

    const db = getFirestore();
    const bucket = getStorage().bucket();
    const gameRef = db.collection('games').doc();
    const gameId = gameRef.id;
    const roomCode = await allocateUniqueRoomCode(db);

    const areaStoragePath = `games/${gameId}/snapshots/area_pack.json`;
    const cardStoragePath = `games/${gameId}/snapshots/card_pack.json`;

    await Promise.all([
      bucket.file(areaStoragePath).save(JSON.stringify(areaSnapshot), {
        contentType: 'application/json',
      }),
      bucket.file(cardStoragePath).save(JSON.stringify(cardSnapshot), {
        contentType: 'application/json',
      }),
    ]);

    const nowMs = Date.now();
    const hostPlayer: GamePlayerWire = {
      uid,
      displayName,
      ...(photoUrl ? { photoUrl } : {}),
      role: 'hider',
      joinedAtEpochMs: nowMs,
    };

    const rawAreaBounds = areaSnapshot.cachedBounds;
    const rawMunis = Array.isArray(areaSnapshot.selectedMunicipalityIds)
      ? areaSnapshot.selectedMunicipalityIds
      : [];
    const rawPois = Array.isArray(areaSnapshot.pois) ? areaSnapshot.pois : [];
    const activePoiCount = rawPois.filter(
      (p) => p && typeof p === 'object' && (p as Record<string, unknown>).active !== false,
    ).length;

    const rawCardEntries = Array.isArray(cardSnapshot.cards)
      ? cardSnapshot.cards
      : Array.isArray(cardSnapshot.entries)
        ? cardSnapshot.entries
        : [];
    const enabledCardCount = rawCardEntries
      .filter(
        (e) =>
          e &&
          typeof e === 'object' &&
          (e as Record<string, unknown>).enabled !== false &&
          Number((e as Record<string, unknown>).qty ?? (e as Record<string, unknown>).count ?? 1) > 0,
      )
      .reduce(
        (sum, e) =>
          sum +
          Math.max(
            0,
            Number((e as Record<string, unknown>).qty ?? (e as Record<string, unknown>).count ?? 1),
          ),
        0,
      );

    const docData = JSON.parse(
      JSON.stringify({
        gameId,
        roomCode,
        hostUid: uid,
        status: 'lobby',
        phase: 'lobby',
        roundNumber: 1,
        transportMode: 'transit_only',
        scale,
        unitSystem,
        etaDefaultEnabled,
        isDevMode,
        answeringPolicy,
        currentHiderUid: uid,
        playerUids: [uid],
        rotationOrder: [uid],
        players: [hostPlayer],
        areaPackSummary: {
          sourcePackId: String(areaSnapshot.id ?? ''),
          name: String(areaSnapshot.name ?? 'Lower Mainland'),
          regionId: String(areaSnapshot.regionId ?? 'lower_mainland_bc'),
          stationCount: Number(areaSnapshot.cachedStationCount ?? 0),
          areaSqKm: Number(areaSnapshot.cachedAreaSqKm ?? 0),
          municipalityCount: rawMunis.length,
          poiCount: activePoiCount,
          ...(rawAreaBounds && typeof rawAreaBounds === 'object'
            ? { bounds: rawAreaBounds }
            : {}),
        },
        cardPackSummary: {
          sourcePackId: String(cardSnapshot.id ?? ''),
          name: String(cardSnapshot.name ?? 'Base + Expansion 1'),
          includesExpansion1:
            (cardSnapshot.includeExpansion1 ?? cardSnapshot.includesExpansion1) !== false,
          totalCardCopies: enabledCardCount,
        },
        snapshotPaths: {
          areaPackPath: areaStoragePath,
          cardPackPath: cardStoragePath,
        },
        createdAtEpochMs: nowMs,
        updatedAtEpochMs: nowMs,
      }),
    );

    await gameRef.set(docData);
    await syncLiveMetaToRtdb(gameId, {
      hostUid: uid,
      hiderUid: uid,
      playerUids: [uid],
      trackerReversed: false,
    });

    return {
      gameId,
      roomCode,
      snapshotPaths: {
        areaPackPath: areaStoragePath,
        cardPackPath: cardStoragePath,
      },
    };
  },
);

/**
 * Firebase Callable (`joinGame`): joins an open lobby via 6-char room code,
 * enforcing 4-player max (`1 Hider` vs. `1–3 Seekers`).
 */
export const joinGame = onCall(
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
    let roomCode: string;
    try {
      roomCode = normalizeRoomCode(String(payload.roomCode ?? ''));
    } catch (e) {
      throw new HttpsError(
        'invalid-argument',
        e instanceof Error ? e.message : 'Invalid room code.',
      );
    }

    const db = getFirestore();
    const matchSnap = await db
      .collection('games')
      .where('roomCode', '==', roomCode)
      .where('status', 'in', ['lobby', 'active', 'paused'])
      .limit(1)
      .get();

    if (matchSnap.empty) {
      throw new HttpsError(
        'not-found',
        `No active room found for code ${roomCode}.`,
      );
    }

    const gameRef = matchSnap.docs[0].ref;
    const displayName =
      typeof payload.displayName === 'string' &&
      payload.displayName.trim().length > 0
        ? payload.displayName.trim()
        : request.auth.token.name || 'Seeker';
    const photoUrl =
      typeof payload.photoUrl === 'string' &&
      payload.photoUrl.trim().length > 0
        ? payload.photoUrl.trim()
        : request.auth.token.picture;

    let alreadyJoined = false;
    let latestHostUid = '';
    let latestHiderUid = '';
    let latestPlayerUids: string[] = [];
    await db.runTransaction(async (tx) => {
      const doc = await tx.get(gameRef);
      if (!doc.exists) {
        throw new HttpsError('not-found', 'Game no longer exists.');
      }
      const data = doc.data() as Record<string, unknown>;
      latestHostUid = String(data.hostUid ?? '');
      latestHiderUid = String(data.currentHiderUid ?? '');
      const players = (
        Array.isArray(data.players) ? data.players : []
      ) as GamePlayerWire[];
      const playerUids = (
        Array.isArray(data.playerUids) ? data.playerUids : []
      ) as string[];
      const rotationOrder = (
        Array.isArray(data.rotationOrder) ? data.rotationOrder : []
      ) as string[];

      if (playerUids.includes(uid)) {
        alreadyJoined = true;
        latestPlayerUids = playerUids;
        return;
      }

      if (data.status !== 'lobby') {
        throw new HttpsError(
          'failed-precondition',
          'This round has already started.',
        );
      }

      if (players.length >= 4) {
        throw new HttpsError(
          'resource-exhausted',
          'Room is full (maximum 4 players: 1 Hider vs. 3 Seekers).',
        );
      }

      const newPlayer: GamePlayerWire = {
        uid,
        displayName,
        ...(photoUrl ? { photoUrl } : {}),
        role: 'seeker',
        joinedAtEpochMs: Date.now(),
      };

      latestPlayerUids = [...playerUids, uid];
      tx.update(
        gameRef,
        JSON.parse(
          JSON.stringify({
            players: [...players, newPlayer],
            playerUids: latestPlayerUids,
            rotationOrder: [...rotationOrder, uid],
            updatedAtEpochMs: Date.now(),
          }),
        ),
      );
    });

    if (latestPlayerUids.length > 0) {
      await syncLiveMetaToRtdb(gameRef.id, {
        hostUid: latestHostUid,
        hiderUid: latestHiderUid,
        playerUids: latestPlayerUids,
        trackerReversed: false,
      });
    }

    return { gameId: gameRef.id, roomCode, alreadyJoined };
  },
);

/**
 * Firebase Callable (`updateLobbyAndStart`): adjusts Hider assignment,
 * randomizes roles/rotation, starts the round (2–4 players), or leaves/abandons.
 */
export const updateLobbyAndStart = onCall(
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

    let liveMetaToSync: {
      hostUid: string;
      hiderUid: string;
      playerUids: string[];
    } | null = null;

    await db.runTransaction(async (tx) => {
      const doc = await tx.get(gameRef);
      if (!doc.exists) {
        throw new HttpsError('not-found', 'Game session not found.');
      }
      const data = doc.data() as Record<string, unknown>;
      const hostUid = String(data.hostUid ?? '');
      const players = (
        Array.isArray(data.players) ? data.players : []
      ) as GamePlayerWire[];
      const playerUids = (
        Array.isArray(data.playerUids) ? data.playerUids : []
      ) as string[];
      const rotationOrder = (
        Array.isArray(data.rotationOrder) ? data.rotationOrder : []
      ) as string[];

      if (!playerUids.includes(uid)) {
        throw new HttpsError(
          'permission-denied',
          'You are not a member of this game.',
        );
      }

      const requireHost = () => {
        if (uid !== hostUid) {
          throw new HttpsError(
            'permission-denied',
            'Only the room host can perform this action.',
          );
        }
      };

      const nowMs = Date.now();
      switch (action) {
        case 'set_hider': {
          requireHost();
          const targetUid = String(payload.targetUid ?? '').trim();
          let updatedPlayers: GamePlayerWire[];
          try {
            updatedPlayers = assignHider(players, targetUid);
          } catch (e) {
            throw new HttpsError(
              'invalid-argument',
              e instanceof Error ? e.message : 'Invalid hider selection.',
            );
          }
          tx.update(gameRef, {
            players: updatedPlayers,
            currentHiderUid: targetUid,
            updatedAtEpochMs: nowMs,
          });
          liveMetaToSync = { hostUid, hiderUid: targetUid, playerUids };
          break;
        }

        case 'randomize_roles': {
          requireHost();
          const randomized = randomizeRolesAndOrder(players);
          tx.update(gameRef, {
            players: randomized.players,
            rotationOrder: randomized.rotationOrder,
            currentHiderUid: randomized.currentHiderUid,
            updatedAtEpochMs: nowMs,
          });
          liveMetaToSync = {
            hostUid,
            hiderUid: randomized.currentHiderUid,
            playerUids,
          };
          break;
        }

        case 'reorder_rotation': {
          requireHost();
          const rawOrder = Array.isArray(payload.rotationOrder)
            ? payload.rotationOrder.map((x) => String(x))
            : [];
          const sameMembers =
            rawOrder.length === playerUids.length &&
            playerUids.every((id) => rawOrder.includes(id));
          if (!sameMembers) {
            throw new HttpsError(
              'invalid-argument',
              'rotationOrder must match current lobby players.',
            );
          }
          tx.update(gameRef, {
            rotationOrder: rawOrder,
            updatedAtEpochMs: nowMs,
          });
          break;
        }

        case 'start_round': {
          requireHost();
          if (data.status !== 'lobby') {
            throw new HttpsError(
              'failed-precondition',
              'Round already started.',
            );
          }
          try {
            validateStartRoundPlayers(players, {
              allowSoloDev: data.isDevMode === true,
            });
          } catch (e) {
            throw new HttpsError(
              'failed-precondition',
              e instanceof Error ? e.message : 'Invalid player count/roles.',
            );
          }
          const roundNumber = Number(data.roundNumber ?? 1) || 1;
          const hiderPlayer = players.find((p) => p.role === 'hider');
          const hiderUid = String(
            data.currentHiderUid ?? hiderPlayer?.uid ?? hostUid,
          );
          const seekerUids = players
            .filter((p) => p.uid !== hiderUid)
            .map((p) => p.uid);
          const rawScale = String(data.scale ?? 'small') as GameScaleWire;
          const scale: GameScaleWire = VALID_SCALES.has(rawScale)
            ? rawScale
            : 'small';
          const unitSystem: UnitSystemWire =
            data.unitSystem === 'imperial' ? 'imperial' : 'metric';
          const { roundId, roundDoc, hiderPrivateDoc } = createInitialRoundDocs({
            roundNumber,
            hiderUid,
            seekerUids,
            scale,
            unitSystem,
            nowMs,
          });
          const roundRef = gameRef.collection('rounds').doc(roundId);
          const privateRef = roundRef.collection('hiderPrivate').doc('state');
          tx.set(roundRef, stripUndefined(roundDoc));
          tx.set(privateRef, stripUndefined(hiderPrivateDoc));
          tx.update(gameRef, {
            status: 'active',
            phase: 'prep',
            currentRoundId: roundId,
            completedRounds: Array.isArray(data.completedRounds)
              ? data.completedRounds
              : [],
            roundStartedAtEpochMs: nowMs,
            updatedAtEpochMs: nowMs,
          });
          liveMetaToSync = { hostUid, hiderUid, playerUids };
          break;
        }

        case 'leave_game': {
          if (uid === hostUid) {
            const rNumber = Number(data.roundNumber ?? 1) || 1;
            const rId = String(data.currentRoundId ?? `round_${rNumber}`);
            const roundRef = gameRef.collection('rounds').doc(rId);
            const [roundSnap, pendingCancelPlan] = await Promise.all([
              tx.get(roundRef),
              readPendingQuestionsToCancelInTx(tx, roundRef),
            ]);
            if (roundSnap.exists) {
              const cleanedRound: RoundDocWire = {
                ...(roundSnap.data() as RoundDocWire),
                updatedAtEpochMs: nowMs,
              };
              delete cleanedRound.activeQuestionId;
              delete cleanedRound.latePauseQuestionId;
              tx.set(roundRef, stripUndefined(cleanedRound));
            }
            writeCancelledQuestionsInTx(tx, pendingCancelPlan, nowMs);
            tx.update(gameRef, {
              status: 'abandoned',
              phase: 'abandoned',
              endedAtEpochMs: nowMs,
              updatedAtEpochMs: nowMs,
            });
            return;
          }
          const remainingPlayers = players.filter((p) => p.uid !== uid);
          const remainingUids = playerUids.filter((id) => id !== uid);
          const remainingOrder = rotationOrder.filter((id) => id !== uid);
          let nextHiderUid = String(data.currentHiderUid ?? hostUid);
          let finalPlayers = remainingPlayers;
          if (nextHiderUid === uid && remainingPlayers.length > 0) {
            nextHiderUid = hostUid;
            finalPlayers = assignHider(remainingPlayers, hostUid);
          }
          tx.update(gameRef, {
            players: finalPlayers,
            playerUids: remainingUids,
            rotationOrder: remainingOrder,
            currentHiderUid: nextHiderUid,
            updatedAtEpochMs: nowMs,
          });
          liveMetaToSync = {
            hostUid,
            hiderUid: nextHiderUid,
            playerUids: remainingUids,
          };
          break;
        }

        case 'abandon_game': {
          requireHost();
          const rNumber = Number(data.roundNumber ?? 1) || 1;
          const rId = String(data.currentRoundId ?? `round_${rNumber}`);
          const roundRef = gameRef.collection('rounds').doc(rId);
          const [roundSnap, pendingCancelPlan] = await Promise.all([
            tx.get(roundRef),
            readPendingQuestionsToCancelInTx(tx, roundRef),
          ]);
          if (roundSnap.exists) {
            const cleanedRound: RoundDocWire = {
              ...(roundSnap.data() as RoundDocWire),
              updatedAtEpochMs: nowMs,
            };
            delete cleanedRound.activeQuestionId;
            delete cleanedRound.latePauseQuestionId;
            tx.set(roundRef, stripUndefined(cleanedRound));
          }
          writeCancelledQuestionsInTx(tx, pendingCancelPlan, nowMs);
          tx.update(gameRef, {
            status: 'abandoned',
            phase: 'abandoned',
            endedAtEpochMs: nowMs,
            updatedAtEpochMs: nowMs,
          });
          break;
        }

        default:
          throw new HttpsError(
            'invalid-argument',
            `Unsupported lobby action: ${action}`,
          );
      }
    });

    if (liveMetaToSync) {
      await syncLiveMetaToRtdb(gameId, liveMetaToSync);
    }

    return { ok: true, gameId, action };
  },
);

/**
 * Firebase Callable (`deleteGame`): permanently deletes up to 25 Host-owned
 * game documents (plus `rounds/` and `hiderPrivate/` subcollections and
 * Cloud Storage snapshots) so test or old rooms never clutter Firestore.
 */
export const deleteGame = onCall(
  {
    region: 'us-central1',
    invoker: 'public',
    memory: '256MiB',
    timeoutSeconds: 30,
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError('unauthenticated', 'Sign-in required.');
    }

    const uid = request.auth.uid;
    const payload = (request.data ?? {}) as Record<string, unknown>;
    const rawIds: string[] = [];
    if (typeof payload.gameId === 'string' && payload.gameId.trim().length > 0) {
      rawIds.push(payload.gameId.trim());
    }
    if (Array.isArray(payload.gameIds)) {
      for (const item of payload.gameIds) {
        const s = String(item ?? '').trim();
        if (s.length > 0) rawIds.push(s);
      }
    }
    const gameIds = Array.from(new Set(rawIds)).slice(0, 25);
    if (gameIds.length === 0) {
      throw new HttpsError(
        'invalid-argument',
        'At least one gameId is required.',
      );
    }

    const db = getFirestore();
    const bucket = getStorage().bucket();
    const deletedIds: string[] = [];

    for (const gameId of gameIds) {
      const gameRef = db.collection('games').doc(gameId);
      const snap = await gameRef.get();
      if (!snap.exists) continue;

      const gameData = snap.data() as Record<string, unknown>;
      if (String(gameData.hostUid ?? '') !== uid) {
        throw new HttpsError(
          'permission-denied',
          'Only the room host can permanently delete a game.',
        );
      }

      await db.recursiveDelete(gameRef);
      await bucket
        .deleteFiles({ prefix: `games/${gameId}/` })
        .catch(() => undefined);
      await deleteLiveMetaFromRtdb(gameId);
      deletedIds.push(gameId);
    }

    return { ok: true, deletedIds };
  },
);
