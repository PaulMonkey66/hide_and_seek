import type { DocumentReference, Transaction } from 'firebase-admin/firestore';
import type { GameScaleWire, UnitSystemWire } from './gameLobbyLogic';

export type RoundPhaseWire = 'prep' | 'hiding' | 'seeking' | 'endgame' | 'found';

export interface RoundTimersWire {
  prepStartedAtEpochMs: number;
  prepEndsAtEpochMs: number;
  prepDurationSec: number;
  hidingStartedAtEpochMs?: number;
  hidingEndsAtEpochMs?: number;
  hidingDurationSec?: number;
  seekingStartedAtEpochMs?: number;
  pausedAtEpochMs?: number;
  totalPausedSec: number;
  seekingPausedSec: number;
  endgameStartedAtEpochMs?: number;
  foundAtEpochMs?: number;
}

export interface RoundCutdownStateWire {
  version: number;
  appliedQuestionCount: number;
  remainingRings: Array<{ pts: number[] }>;
  remainingExcludedRings: Array<{ pts: number[] }>;
  remainingStationIds: string[];
  totalStationCount: number;
  remainingAreaSqKm: number;
  totalAreaSqKm: number;
  lastCutSummary?: string;
  updatedAtEpochMs: number;
}

export interface RoundDocWire {
  roundId: string;
  roundNumber: number;
  hiderUid: string;
  seekerUids: string[];
  phase: RoundPhaseWire;
  scale: GameScaleWire;
  unitSystem: UnitSystemWire;
  zoneRadiusMeters: number;
  startStationId?: string;
  startStationName?: string;
  hidingZoneLocked: boolean;
  hidingZoneLockedAtEpochMs?: number;
  timers: RoundTimersWire;
  activeQuestionId?: string;
  latePauseQuestionId?: string;
  cutdownState?: RoundCutdownStateWire;
  finalRawHidingSec?: number;
  updatedAtEpochMs: number;
}

export interface SeekerZoneDwellWire {
  enteredAtEpochMs: number;
  lastSeenAtEpochMs: number;
  lastLat: number;
  lastLng: number;
  lastDistanceM: number;
  lastSpeedMps: number;
}

export interface HiderPrivateStateWire {
  hiderUid: string;
  chosenStationId?: string;
  chosenStationName?: string;
  zoneCenterLat?: number;
  zoneCenterLng?: number;
  zoneRadiusMeters: number;
  lockedAtEpochMs?: number;
  autoLocked?: boolean;
  endgameTriggeredAtEpochMs?: number;
  endgameTriggerSource?: 'auto_gps' | 'manual';
  endgameTriggeredBySeekerUid?: string;
  seekerDwellByUid?: Record<string, SeekerZoneDwellWire>;
  tricksterChargesRemaining?: number;
  updatedAtEpochMs: number;
}

export interface CompletedRoundSummaryWire {
  roundNumber: number;
  hiderUid: string;
  hiderName: string;
  hiderPhotoUrl?: string;
  rawHidingSec: number;
  bonusSec: number;
  totalSec: number;
}

/** Official Metric Edition whole-number zone radii (or Imperial equivalents). */
export function defaultZoneRadiusMeters(
  scale: GameScaleWire,
  unitSystem: UnitSystemWire,
): number {
  if (unitSystem === 'imperial') {
    return scale === 'large' ? 805 : 402;
  }
  return scale === 'large' ? 1000 : 500;
}

/** Standard hiding countdown durations (Small 30m, Medium 60m, Large 180m). */
export function defaultHidingDurationSec(scale: GameScaleWire): number {
  switch (scale) {
    case 'medium':
      return 3600;
    case 'large':
      return 10800;
    case 'small':
    default:
      return 1800;
  }
}

/** Strips undefined keys cleanly before writing to Firestore. */
export function stripUndefined<T>(value: T): T {
  return JSON.parse(JSON.stringify(value)) as T;
}

/** Initializes `rounds/round_<n>` + `hiderPrivate/state` in Prep phase. */
export function createInitialRoundDocs(params: {
  roundNumber: number;
  hiderUid: string;
  seekerUids: string[];
  scale: GameScaleWire;
  unitSystem: UnitSystemWire;
  nowMs: number;
}): {
  roundId: string;
  roundDoc: RoundDocWire;
  hiderPrivateDoc: HiderPrivateStateWire;
} {
  const roundId = `round_${params.roundNumber}`;
  const zoneRadiusMeters = defaultZoneRadiusMeters(
    params.scale,
    params.unitSystem,
  );
  const prepDurationSec = 600;

  return {
    roundId,
    roundDoc: stripUndefined({
      roundId,
      roundNumber: params.roundNumber,
      hiderUid: params.hiderUid,
      seekerUids: [...params.seekerUids],
      phase: 'prep',
      scale: params.scale,
      unitSystem: params.unitSystem,
      zoneRadiusMeters,
      hidingZoneLocked: false,
      timers: {
        prepStartedAtEpochMs: params.nowMs,
        prepEndsAtEpochMs: params.nowMs + prepDurationSec * 1000,
        prepDurationSec,
        totalPausedSec: 0,
        seekingPausedSec: 0,
      },
      updatedAtEpochMs: params.nowMs,
    }),
    hiderPrivateDoc: stripUndefined({
      hiderUid: params.hiderUid,
      zoneRadiusMeters,
      updatedAtEpochMs: params.nowMs,
    }),
  };
}

/** Sets starting transit station during `prep`. */
export function applySetStartStation(
  round: RoundDocWire,
  params: { stationId: string; stationName: string; nowMs: number },
): RoundDocWire {
  if (round.phase !== 'prep') {
    throw new Error('Starting station can only be changed during Prep.');
  }
  const stationId = params.stationId.trim();
  const stationName = params.stationName.trim();
  if (!stationId || !stationName) {
    throw new Error('Valid stationId and stationName are required.');
  }
  return stripUndefined({
    ...round,
    startStationId: stationId,
    startStationName: stationName,
    updatedAtEpochMs: params.nowMs,
  });
}

/** Transitions `prep` -> `hiding` and starts the server-anchored hiding countdown. */
export function applyStartHiding(
  round: RoundDocWire,
  params: { nowMs: number; durationSec?: number },
): RoundDocWire {
  if (round.phase !== 'prep') {
    throw new Error('Can only start Hiding from the Prep phase.');
  }
  const rawDuration =
    params.durationSec ?? defaultHidingDurationSec(round.scale);
  const hidingDurationSec = Math.min(21600, Math.max(30, Math.round(rawDuration)));
  const timers: RoundTimersWire = { ...round.timers };
  delete timers.pausedAtEpochMs;

  return stripUndefined({
    ...round,
    phase: 'hiding',
    timers: {
      ...timers,
      hidingStartedAtEpochMs: params.nowMs,
      hidingEndsAtEpochMs: params.nowMs + hidingDurationSec * 1000,
      hidingDurationSec,
    },
    updatedAtEpochMs: params.nowMs,
  });
}

/**
 * Locks (or updates) the Hider's private Center Transit Station.
 * Coordinates & station name remain strictly inside `hiderPrivate/state`.
 */
export function applyLockHidingZone(
  round: RoundDocWire,
  privateState: HiderPrivateStateWire,
  params: {
    stationId: string;
    stationName: string;
    lat: number;
    lng: number;
    autoLocked?: boolean;
    nowMs: number;
  },
): { round: RoundDocWire; privateState: HiderPrivateStateWire } {
  if (round.phase !== 'hiding' && round.phase !== 'prep') {
    throw new Error('Hiding Zone can only be locked during Prep or Hiding.');
  }
  const stationId = params.stationId.trim();
  const stationName = params.stationName.trim();
  if (
    !stationId ||
    !stationName ||
    !Number.isFinite(params.lat) ||
    !Number.isFinite(params.lng)
  ) {
    throw new Error('Valid stationId, stationName, lat, and lng are required.');
  }

  return {
    round: stripUndefined({
      ...round,
      hidingZoneLocked: true,
      hidingZoneLockedAtEpochMs: params.nowMs,
      updatedAtEpochMs: params.nowMs,
    }),
    privateState: stripUndefined({
      ...privateState,
      hiderUid: round.hiderUid,
      chosenStationId: stationId,
      chosenStationName: stationName,
      zoneCenterLat: params.lat,
      zoneCenterLng: params.lng,
      zoneRadiusMeters: round.zoneRadiusMeters,
      lockedAtEpochMs: params.nowMs,
      autoLocked: params.autoLocked === true,
      updatedAtEpochMs: params.nowMs,
    }),
  };
}

/** Transitions `hiding` -> `seeking` and anchors the stopwatch start time. */
export function applyBeginSeeking(
  round: RoundDocWire,
  params: { nowMs: number },
): RoundDocWire {
  if (round.phase !== 'hiding') {
    throw new Error('Can only begin Seeking from the Hiding phase.');
  }
  if (!round.hidingZoneLocked) {
    throw new Error('Hiding Zone must be locked before Seeking begins.');
  }
  const timers: RoundTimersWire = { ...round.timers };
  delete timers.pausedAtEpochMs;
  timers.seekingStartedAtEpochMs = params.nowMs;

  return stripUndefined({
    ...round,
    phase: 'seeking',
    timers,
    updatedAtEpochMs: params.nowMs,
  });
}

/** Pauses the active round timer / rest period cleanly. */
export function applyPauseRound(
  round: RoundDocWire,
  params: { nowMs: number },
): RoundDocWire {
  if (round.phase === 'found') {
    throw new Error('Cannot pause a round that is already Found.');
  }
  if (round.timers.pausedAtEpochMs != null) {
    return round;
  }
  return stripUndefined({
    ...round,
    timers: {
      ...round.timers,
      pausedAtEpochMs: params.nowMs,
    },
    updatedAtEpochMs: params.nowMs,
  });
}

/** Resumes from a Pause / Rest period, preserving exact elapsed/remaining clocks. */
export function applyResumeRound(
  round: RoundDocWire,
  params: { nowMs: number },
): RoundDocWire {
  if (round.phase === 'found') {
    throw new Error('Cannot resume a round that is already Found.');
  }
  const pausedAt = round.timers.pausedAtEpochMs;
  if (pausedAt == null) {
    return round;
  }

  const deltaMs = Math.max(0, params.nowMs - pausedAt);
  const deltaSec = Math.round(deltaMs / 1000);
  const timers: RoundTimersWire = {
    ...round.timers,
    totalPausedSec: (round.timers.totalPausedSec ?? 0) + deltaSec,
  };
  delete timers.pausedAtEpochMs;

  if (round.phase === 'prep' && timers.prepEndsAtEpochMs != null) {
    timers.prepEndsAtEpochMs += deltaMs;
  } else if (round.phase === 'hiding' && timers.hidingEndsAtEpochMs != null) {
    timers.hidingEndsAtEpochMs += deltaMs;
  } else if (round.phase === 'seeking' || round.phase === 'endgame') {
    timers.seekingPausedSec = (timers.seekingPausedSec ?? 0) + deltaSec;
  }

  return stripUndefined({
    ...round,
    timers,
    updatedAtEpochMs: params.nowMs,
  });
}

/** Transitions `seeking` -> `endgame` (legacy public transition helper). */
export function applyTriggerEndgame(
  round: RoundDocWire,
  params: { nowMs: number },
): RoundDocWire {
  if (round.phase !== 'seeking') {
    throw new Error('Can only enter Endgame from the Seeking phase.');
  }
  return stripUndefined({
    ...round,
    phase: 'endgame',
    timers: {
      ...round.timers,
      endgameStartedAtEpochMs: params.nowMs,
    },
    updatedAtEpochMs: params.nowMs,
  });
}

/**
 * Privately activates Endgame strictly inside `hiderPrivate/state` while keeping
 * `round.phase === 'seeking'` so Seekers receive zero Endgame spoiler leak.
 */
export function applyTriggerPrivateEndgame(
  round: RoundDocWire,
  privateState: HiderPrivateStateWire,
  params: {
    nowMs: number;
    source: 'auto_gps' | 'manual';
    seekerUid?: string;
  },
): { round: RoundDocWire; privateState: HiderPrivateStateWire } {
  if (round.phase !== 'seeking') {
    throw new Error('Can only enter Endgame from the Seeking phase.');
  }
  const nextPrivate: HiderPrivateStateWire = {
    ...privateState,
    hiderUid: round.hiderUid,
    endgameTriggeredAtEpochMs: params.nowMs,
    endgameTriggerSource: params.source,
    ...(params.seekerUid
      ? { endgameTriggeredBySeekerUid: params.seekerUid }
      : {}),
    updatedAtEpochMs: params.nowMs,
  };
  delete nextPrivate.seekerDwellByUid;
  return {
    round,
    privateState: stripUndefined(nextPrivate),
  };
}

/** Clears private Endgame & Seeker dwell tracking from `hiderPrivate/state`. */
export function clearPrivateEndgameState(
  privateState: HiderPrivateStateWire,
  nowMs: number,
): HiderPrivateStateWire {
  const cleaned: HiderPrivateStateWire = {
    ...privateState,
    updatedAtEpochMs: nowMs,
  };
  delete cleaned.endgameTriggeredAtEpochMs;
  delete cleaned.endgameTriggerSource;
  delete cleaned.endgameTriggeredBySeekerUid;
  delete cleaned.seekerDwellByUid;
  return stripUndefined(cleaned);
}

/** Transitions `seeking` | `endgame` -> `found` and locks raw hiding time. */
export function applyMarkFound(
  round: RoundDocWire,
  params: { nowMs: number },
): RoundDocWire {
  if (round.phase !== 'seeking' && round.phase !== 'endgame') {
    throw new Error('Round can only be marked Found during Seeking or Endgame.');
  }
  const unpaused =
    round.timers.pausedAtEpochMs != null
      ? applyResumeRound(round, params)
      : round;
  const seekingStart =
    unpaused.timers.seekingStartedAtEpochMs ?? params.nowMs;
  const seekingPausedSec = unpaused.timers.seekingPausedSec ?? 0;
  const rawElapsedMs =
    params.nowMs - seekingStart - seekingPausedSec * 1000;
  const finalRawHidingSec = Math.max(0, Math.floor(rawElapsedMs / 1000));

  const nextRound: RoundDocWire = {
    ...unpaused,
    phase: 'found',
    finalRawHidingSec,
    timers: {
      ...unpaused.timers,
      foundAtEpochMs: params.nowMs,
    },
    updatedAtEpochMs: params.nowMs,
  };
  delete nextRound.activeQuestionId;
  delete nextRound.latePauseQuestionId;
  return stripUndefined(nextRound);
}

/**
 * Dev Test Mode ONLY: jumps forward or backward to any phase (`prep`..`found`),
 * cleanly re-anchoring or clearing phase-dependent timers.
 */
export function applyDevSetPhase(
  round: RoundDocWire,
  params: {
    targetPhase: RoundPhaseWire;
    nowMs: number;
    durationSec?: number;
  },
): RoundDocWire {
  const prepDurationSec = round.timers.prepDurationSec ?? 600;
  const hidingDurationSec = Math.min(
    21600,
    Math.max(30, Math.round(params.durationSec ?? 60)),
  );
  const timers: RoundTimersWire = {
    prepStartedAtEpochMs: round.timers.prepStartedAtEpochMs || params.nowMs,
    prepEndsAtEpochMs:
      round.timers.prepEndsAtEpochMs || params.nowMs + prepDurationSec * 1000,
    prepDurationSec,
    totalPausedSec: round.timers.totalPausedSec ?? 0,
    seekingPausedSec: round.timers.seekingPausedSec ?? 0,
  };

  const baseRound: RoundDocWire = { ...round };
  delete baseRound.activeQuestionId;
  delete baseRound.latePauseQuestionId;

  switch (params.targetPhase) {
    case 'prep':
      timers.prepStartedAtEpochMs = params.nowMs;
      timers.prepEndsAtEpochMs = params.nowMs + prepDurationSec * 1000;
      timers.totalPausedSec = 0;
      timers.seekingPausedSec = 0;
      return stripUndefined({
        ...baseRound,
        phase: 'prep',
        timers,
        updatedAtEpochMs: params.nowMs,
      });

    case 'hiding':
      timers.hidingStartedAtEpochMs = params.nowMs;
      timers.hidingEndsAtEpochMs = params.nowMs + hidingDurationSec * 1000;
      timers.hidingDurationSec = hidingDurationSec;
      timers.seekingPausedSec = 0;
      return stripUndefined({
        ...baseRound,
        phase: 'hiding',
        timers,
        updatedAtEpochMs: params.nowMs,
      });

    case 'seeking':
      timers.hidingStartedAtEpochMs =
        round.timers.hidingStartedAtEpochMs ?? params.nowMs;
      timers.hidingEndsAtEpochMs =
        round.timers.hidingEndsAtEpochMs ?? params.nowMs;
      timers.hidingDurationSec = round.timers.hidingDurationSec ?? 60;
      timers.seekingStartedAtEpochMs =
        round.timers.seekingStartedAtEpochMs ?? params.nowMs;
      return stripUndefined({
        ...round,
        phase: 'seeking',
        timers,
        updatedAtEpochMs: params.nowMs,
      });

    case 'endgame':
      timers.hidingStartedAtEpochMs =
        round.timers.hidingStartedAtEpochMs ?? params.nowMs;
      timers.hidingEndsAtEpochMs =
        round.timers.hidingEndsAtEpochMs ?? params.nowMs;
      timers.hidingDurationSec = round.timers.hidingDurationSec ?? 60;
      timers.seekingStartedAtEpochMs =
        round.timers.seekingStartedAtEpochMs ?? params.nowMs;
      timers.endgameStartedAtEpochMs = params.nowMs;
      return stripUndefined({
        ...round,
        phase: 'endgame',
        timers,
        updatedAtEpochMs: params.nowMs,
      });

    case 'found': {
      const seekingStart =
        round.timers.seekingStartedAtEpochMs ?? params.nowMs;
      const seekingPausedSec = round.timers.seekingPausedSec ?? 0;
      const finalRawHidingSec = Math.max(
        0,
        Math.floor((params.nowMs - seekingStart - seekingPausedSec * 1000) / 1000),
      );
      timers.hidingStartedAtEpochMs =
        round.timers.hidingStartedAtEpochMs ?? params.nowMs;
      timers.hidingEndsAtEpochMs =
        round.timers.hidingEndsAtEpochMs ?? params.nowMs;
      timers.hidingDurationSec = round.timers.hidingDurationSec ?? 60;
      timers.seekingStartedAtEpochMs = seekingStart;
      timers.endgameStartedAtEpochMs =
        round.timers.endgameStartedAtEpochMs ?? params.nowMs;
      timers.foundAtEpochMs = params.nowMs;
      return stripUndefined({
        ...baseRound,
        phase: 'found',
        finalRawHidingSec,
        timers,
        updatedAtEpochMs: params.nowMs,
      });
    }
  }
}

/** Dev Test Mode ONLY: immediately expires the current Prep or Hiding countdown. */
export function applyDevExpireTimer(
  round: RoundDocWire,
  params: { nowMs: number },
): RoundDocWire {
  const timers: RoundTimersWire = { ...round.timers };
  delete timers.pausedAtEpochMs;
  if (round.phase === 'prep') {
    timers.prepEndsAtEpochMs = params.nowMs - 1000;
  } else if (round.phase === 'hiding') {
    timers.hidingEndsAtEpochMs = params.nowMs - 1000;
  }
  return stripUndefined({
    ...round,
    timers,
    updatedAtEpochMs: params.nowMs,
  });
}

/** Dev Test Mode ONLY: clears any locked Hiding Zone station & coordinates. */
export function applyDevClearHidingZone(
  round: RoundDocWire,
  privateState: HiderPrivateStateWire,
  params: { nowMs: number },
): { round: RoundDocWire; privateState: HiderPrivateStateWire } {
  const cleanedRound: RoundDocWire = {
    ...round,
    hidingZoneLocked: false,
    updatedAtEpochMs: params.nowMs,
  };
  delete cleanedRound.hidingZoneLockedAtEpochMs;

  return {
    round: stripUndefined(cleanedRound),
    privateState: stripUndefined({
      hiderUid: round.hiderUid,
      zoneRadiusMeters: round.zoneRadiusMeters,
      updatedAtEpochMs: params.nowMs,
    }),
  };
}

/** Dev Test Mode ONLY: transfers Hider ownership to [newHiderUid]. */
export function applyDevSwapHider(
  round: RoundDocWire,
  privateState: HiderPrivateStateWire,
  params: { newHiderUid: string; allPlayerUids: string[]; nowMs: number },
): { round: RoundDocWire; privateState: HiderPrivateStateWire } {
  return {
    round: stripUndefined({
      ...round,
      hiderUid: params.newHiderUid,
      seekerUids: params.allPlayerUids.filter((id) => id !== params.newHiderUid),
      updatedAtEpochMs: params.nowMs,
    }),
    privateState: stripUndefined({
      ...privateState,
      hiderUid: params.newHiderUid,
      updatedAtEpochMs: params.nowMs,
    }),
  };
}

const CANCELABLE_EVAL_STATUSES = new Set([
  'awaiting_mode_choice',
  'pending_confirm',
  'pending_reaction',
  'trickster_paused',
]);

export interface PendingCancelPlan {
  questions: Array<{
    ref: DocumentReference;
    data: Record<string, unknown>;
  }>;
  evals: Array<{
    ref: DocumentReference;
    data: Record<string, unknown>;
  }>;
}

/**
 * Reads all `pending` questions and their open Hider evaluation docs in the
 * current Firestore transaction (must run BEFORE any writes in the tx).
 */
export async function readPendingQuestionsToCancelInTx(
  tx: Transaction,
  roundRef: DocumentReference,
): Promise<PendingCancelPlan> {
  const pendingSnap = await tx.get(
    roundRef.collection('questions').where('status', '==', 'pending'),
  );
  if (pendingSnap.empty) {
    return { questions: [], evals: [] };
  }
  const evalRefs = pendingSnap.docs.map((qDoc) =>
    roundRef.collection('hiderPrivate').doc(`eval_${qDoc.id}`),
  );
  const evalSnaps = await Promise.all(evalRefs.map((ref) => tx.get(ref)));
  const evals: PendingCancelPlan['evals'] = [];
  for (let i = 0; i < evalSnaps.length; i++) {
    const snap = evalSnaps[i];
    if (!snap.exists) continue;
    const data = snap.data() as Record<string, unknown>;
    if (CANCELABLE_EVAL_STATUSES.has(String(data.status ?? ''))) {
      evals.push({ ref: evalRefs[i], data });
    }
  }
  return {
    questions: pendingSnap.docs.map((d) => ({
      ref: d.ref,
      data: d.data() as Record<string, unknown>,
    })),
    evals,
  };
}

/**
 * Marks all pre-fetched pending questions as `'cancelled'` and strips
 * `autoSendAtEpochMs` from any open `hiderPrivate/eval_*` docs.
 */
export function writeCancelledQuestionsInTx(
  tx: Transaction,
  plan: PendingCancelPlan | null,
  nowMs: number,
): void {
  if (!plan) return;
  for (const q of plan.questions) {
    tx.set(
      q.ref,
      stripUndefined({
        ...q.data,
        status: 'cancelled',
        updatedAtEpochMs: nowMs,
      }),
    );
  }
  for (const ev of plan.evals) {
    const nextEval: Record<string, unknown> = {
      ...ev.data,
      status: 'cancelled',
      updatedAtEpochMs: nowMs,
    };
    delete nextEval.autoSendAtEpochMs;
    tx.set(ev.ref, stripUndefined(nextEval));
  }
}
