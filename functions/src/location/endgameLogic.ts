import type { HiderPrivateStateWire } from '../game/roundLogic';

export const OFF_TRANSIT_MAX_SPEED_MPS = 2.5;
export const ENDGAME_REQUIRED_DWELL_MS = 20_000;
export const ENDGAME_DWELL_RESET_GAP_MS = 45_000;

export type EndgameEvalReason =
  | 'already_endgame'
  | 'no_zone'
  | 'outside_zone'
  | 'transit_speed'
  | 'dwell_started'
  | 'dwelling'
  | 'triggered';

export interface EvaluateSeekerZonePingParams {
  privateState: HiderPrivateStateWire;
  seekerUid: string;
  lat: number;
  lng: number;
  speedMps: number;
  nowMs: number;
}

export interface EvaluateSeekerZonePingResult {
  shouldTrigger: boolean;
  reason: EndgameEvalReason;
  distanceM: number;
  effectiveSpeedMps: number;
  dwellMs: number;
  updatedPrivateState: HiderPrivateStateWire;
  privateStateChanged: boolean;
}

/** Great-circle Haversine distance (meters) between two WGS84 coordinates. */
export function haversineMeters(
  lat1: number,
  lng1: number,
  lat2: number,
  lng2: number,
): number {
  const R = 6_371_000;
  const toRad = Math.PI / 180;
  const dLat = (lat2 - lat1) * toRad;
  const dLng = (lng2 - lng1) * toRad;
  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(lat1 * toRad) *
      Math.cos(lat2 * toRad) *
      Math.sin(dLng / 2) *
      Math.sin(dLng / 2);
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return R * c;
}

function removeSeekerDwell(
  privateState: HiderPrivateStateWire,
  seekerUid: string,
  nowMs: number,
): HiderPrivateStateWire {
  const nextDwells = { ...(privateState.seekerDwellByUid ?? {}) };
  delete nextDwells[seekerUid];
  const updated: HiderPrivateStateWire = {
    ...privateState,
    updatedAtEpochMs: nowMs,
  };
  if (Object.keys(nextDwells).length > 0) {
    updated.seekerDwellByUid = nextDwells;
  } else {
    delete updated.seekerDwellByUid;
  }
  return updated;
}

/**
 * Pure evaluator for incoming Seeker RTDB location updates against the Hider's
 * private Hiding Zone center & radius.
 *
 * Requires Seekers to be inside `zoneRadiusMeters` AND moving at off-transit
 * walking pace (`<= 2.5 m/s`) continuously for `>= 20 seconds` so passing on
 * SkyTrain or a RapidBus at 50–80 km/h never falsely triggers Endgame.
 */
export function evaluateSeekerZonePing(
  params: EvaluateSeekerZonePingParams,
): EvaluateSeekerZonePingResult {
  const { privateState, seekerUid, lat, lng, speedMps, nowMs } = params;

  if (privateState.endgameTriggeredAtEpochMs != null) {
    return {
      shouldTrigger: false,
      reason: 'already_endgame',
      distanceM: 0,
      effectiveSpeedMps: 0,
      dwellMs: 0,
      updatedPrivateState: privateState,
      privateStateChanged: false,
    };
  }

  if (
    privateState.zoneCenterLat == null ||
    privateState.zoneCenterLng == null ||
    !Number.isFinite(privateState.zoneCenterLat) ||
    !Number.isFinite(privateState.zoneCenterLng)
  ) {
    return {
      shouldTrigger: false,
      reason: 'no_zone',
      distanceM: 0,
      effectiveSpeedMps: 0,
      dwellMs: 0,
      updatedPrivateState: privateState,
      privateStateChanged: false,
    };
  }

  const distanceM = haversineMeters(
    privateState.zoneCenterLat,
    privateState.zoneCenterLng,
    lat,
    lng,
  );
  const prev = privateState.seekerDwellByUid?.[seekerUid];

  let impliedSpeedMps = 0;
  if (prev != null) {
    const deltaSec = (nowMs - prev.lastSeenAtEpochMs) / 1000;
    if (deltaSec >= 2) {
      impliedSpeedMps =
        haversineMeters(prev.lastLat, prev.lastLng, lat, lng) / deltaSec;
    }
  }

  const reportedSpeed = Number.isFinite(speedMps) && speedMps >= 0 ? speedMps : 0;
  const effectiveSpeedMps = Math.max(reportedSpeed, impliedSpeedMps);

  if (distanceM > privateState.zoneRadiusMeters) {
    return {
      shouldTrigger: false,
      reason: 'outside_zone',
      distanceM,
      effectiveSpeedMps,
      dwellMs: 0,
      updatedPrivateState:
        prev != null ? removeSeekerDwell(privateState, seekerUid, nowMs) : privateState,
      privateStateChanged: prev != null,
    };
  }

  if (effectiveSpeedMps > OFF_TRANSIT_MAX_SPEED_MPS) {
    return {
      shouldTrigger: false,
      reason: 'transit_speed',
      distanceM,
      effectiveSpeedMps,
      dwellMs: 0,
      updatedPrivateState:
        prev != null ? removeSeekerDwell(privateState, seekerUid, nowMs) : privateState,
      privateStateChanged: prev != null,
    };
  }

  if (!prev || nowMs - prev.lastSeenAtEpochMs > ENDGAME_DWELL_RESET_GAP_MS) {
    const nextDwells = {
      ...(privateState.seekerDwellByUid ?? {}),
      [seekerUid]: {
        enteredAtEpochMs: nowMs,
        lastSeenAtEpochMs: nowMs,
        lastLat: lat,
        lastLng: lng,
        lastDistanceM: Math.round(distanceM),
        lastSpeedMps: Number(effectiveSpeedMps.toFixed(2)),
      },
    };
    return {
      shouldTrigger: false,
      reason: 'dwell_started',
      distanceM,
      effectiveSpeedMps,
      dwellMs: 0,
      updatedPrivateState: {
        ...privateState,
        seekerDwellByUid: nextDwells,
        updatedAtEpochMs: nowMs,
      },
      privateStateChanged: true,
    };
  }

  const dwellMs = Math.max(0, nowMs - prev.enteredAtEpochMs);
  if (dwellMs >= ENDGAME_REQUIRED_DWELL_MS) {
    const triggeredState: HiderPrivateStateWire = {
      ...privateState,
      endgameTriggeredAtEpochMs: nowMs,
      endgameTriggerSource: 'auto_gps',
      endgameTriggeredBySeekerUid: seekerUid,
      updatedAtEpochMs: nowMs,
    };
    delete triggeredState.seekerDwellByUid;
    return {
      shouldTrigger: true,
      reason: 'triggered',
      distanceM,
      effectiveSpeedMps,
      dwellMs,
      updatedPrivateState: triggeredState,
      privateStateChanged: true,
    };
  }

  const updatedDwells = {
    ...(privateState.seekerDwellByUid ?? {}),
    [seekerUid]: {
      ...prev,
      lastSeenAtEpochMs: nowMs,
      lastLat: lat,
      lastLng: lng,
      lastDistanceM: Math.round(distanceM),
      lastSpeedMps: Number(effectiveSpeedMps.toFixed(2)),
    },
  };
  return {
    shouldTrigger: false,
    reason: 'dwelling',
    distanceM,
    effectiveSpeedMps,
    dwellMs,
    updatedPrivateState: {
      ...privateState,
      seekerDwellByUid: updatedDwells,
      updatedAtEpochMs: nowMs,
    },
    privateStateChanged: true,
  };
}
