import * as turf from '@turf/turf';
import type { Database } from 'firebase-admin/database';
import type { Firestore } from 'firebase-admin/firestore';
import type { Storage } from 'firebase-admin/storage';
import type {
  AnsweringModeWire,
  AnsweringPolicyWire,
  UnitSystemWire,
} from '../game/gameLobbyLogic';
import type { HiderPrivateStateWire } from '../game/roundLogic';
import type { QuestionCategoryWire, QuestionSeekerInputWire } from './questionLogic';

export type EvalConfidenceWire = 'exact' | 'approximate' | 'fallback_manual';

export type HiderEvalStatusWire =
  | 'awaiting_mode_choice'
  | 'pending_confirm'
  | 'pending_reaction'
  | 'trickster_paused'
  | 'committed'
  | 'fallback_manual'
  | 'cancelled';

export interface LatLngPointWire {
  lat: number;
  lng: number;
}

export interface PoiWire {
  id: string;
  category: string;
  name: string;
  lat: number;
  lng: number;
  active?: boolean;
  elevationM?: number;
}

export interface GeoRingWire {
  pts: number[];
}

export interface AdminBoundaryWire {
  id: string;
  name: string;
  adminLevel: number;
  isElectoralArea?: boolean;
  center: LatLngPointWire;
  bbox?: { minLat: number; maxLat: number; minLng: number; maxLng: number };
  rings: GeoRingWire[];
}

export interface LandmassPolygonWire {
  id: string;
  name: string;
  isMainlandFallback?: boolean;
  center: LatLngPointWire;
  rings: GeoRingWire[];
}

export interface ElevationGridWire {
  minLat: number;
  maxLat: number;
  minLng: number;
  maxLng: number;
  rows: number;
  cols: number;
  valuesM: number[];
}

export interface GtfsHubWire {
  hubId: string;
  name: string;
  nameLength?: number;
  lat: number;
  lng: number;
  routeIds: string[];
  routeShortNames: string[];
  tiers: string[];
  primaryTier?: string;
}

export interface EvalRegionDataWire {
  regionId: string;
  name?: string;
  elevationGrid?: ElevationGridWire;
  municipalities: AdminBoundaryWire[];
  neighborhoods: AdminBoundaryWire[];
  landmasses: LandmassPolygonWire[];
  defaultPois: PoiWire[];
}

export interface EvalAreaPackWire {
  id?: string;
  regionId?: string;
  selectedMunicipalityIds?: string[];
  customBoundaryRings?: GeoRingWire[];
  excludedZones?: Array<{
    id: string;
    name?: string;
    ring: GeoRingWire;
  }>;
  enabledTransitTiers?: string[];
  pois?: PoiWire[];
  removedHubIds?: string[];
  addedHubIds?: string[];
  customStations?: Array<{
    hubId: string;
    name: string;
    lat: number;
    lng: number;
    tier?: string;
  }>;
}

export type TargetGeometryWire =
  | {
      type: 'radar_circle';
      centerLat: number;
      centerLng: number;
      radiusMeters: number;
      keepInside: boolean;
    }
  | {
      type: 'thermometer_bisector';
      startLat: number;
      startLng: number;
      endLat: number;
      endLng: number;
      keepCloserToEnd: boolean;
    }
  | {
      type: 'poi_voronoi_match';
      poiCategory: string;
      seekerNearestPoiId: string;
      seekerNearestPoiName: string;
      keepSame: boolean;
    }
  | {
      type: 'station_name_length';
      targetLength: number;
      keepEqual: boolean;
    }
  | {
      type: 'admin_polygon_match';
      adminLevel: number;
      boundaryId: string;
      boundaryName: string;
      keepInside: boolean;
    }
  | {
      type: 'landmass_match';
      landmassId: string;
      landmassName: string;
      keepSame: boolean;
    }
  | {
      type: 'measuring_distance';
      poiCategory: string;
      seekerDistanceMeters: number;
      keepCloser: boolean;
    }
  | {
      type: 'tentacles_reach';
      centerLat: number;
      centerLng: number;
      radiusMeters: number;
      withinReach: boolean;
      matchedPoiId?: string;
      matchedPoiName?: string;
    }
  | {
      type: 'street_match';
      streetName: string;
      keepSame: boolean;
    }
  | {
      type: 'none';
    };

export interface AutoEvalResultWire {
  calculatedAnswer: string;
  confidence: EvalConfidenceWire;
  summary: string;
  details?: Record<string, unknown>;
  targetGeometry: TargetGeometryWire;
  computedAtEpochMs: number;
}

export interface HiderQuestionEvalWire {
  questionId: string;
  hiderUid: string;
  effectiveMode: AnsweringModeWire;
  status: HiderEvalStatusWire;
  calculatedAnswer?: string;
  confidence?: EvalConfidenceWire;
  summary?: string;
  details?: Record<string, unknown>;
  targetGeometry?: TargetGeometryWire;
  autoSendAtEpochMs?: number;
  isHeldByHider: boolean;
  tricksterGuarded: boolean;
  liedViaTrickster?: boolean;
  computedAtEpochMs?: number;
  updatedAtEpochMs: number;
}

export interface EvaluateQuestionParams {
  questionDefId: string;
  category: QuestionCategoryWire;
  unitSystem: UnitSystemWire;
  seekerInput: QuestionSeekerInputWire;
  hiderLocation?: LatLngPointWire | null;
  seekerLocation?: LatLngPointWire | null;
  privateState: HiderPrivateStateWire;
  regionData: EvalRegionDataWire;
  areaPack?: EvalAreaPackWire | null;
  gtfsHubs?: GtfsHubWire[];
  nowMs: number;
  reverseGeocodeStreet?: (pt: LatLngPointWire) => Promise<string | null>;
}

const VALID_MODES = new Set<AnsweringModeWire>([
  'manual',
  'auto_suggest',
  'auto_send',
  'ask_each',
]);

export const RADAR_RADIUS_BY_DEF: Record<
  string,
  { metricM: number; imperialM: number; labelMetric: string; labelImperial: string }
> = {
  radar_01_500_m: { metricM: 500, imperialM: 402, labelMetric: '500 m', labelImperial: '0.25 mi' },
  radar_02_1_km: { metricM: 1000, imperialM: 805, labelMetric: '1 km', labelImperial: '0.5 mi' },
  radar_03_2_km: { metricM: 2000, imperialM: 1609, labelMetric: '2 km', labelImperial: '1 mi' },
  radar_04_5_km: { metricM: 5000, imperialM: 4828, labelMetric: '5 km', labelImperial: '3 mi' },
  radar_05_10_km: { metricM: 10000, imperialM: 8047, labelMetric: '10 km', labelImperial: '5 mi' },
  radar_06_15_km: { metricM: 15000, imperialM: 16093, labelMetric: '15 km', labelImperial: '10 mi' },
  radar_07_40_km: { metricM: 40000, imperialM: 40234, labelMetric: '40 km', labelImperial: '25 mi' },
  radar_08_80_km: { metricM: 80000, imperialM: 80467, labelMetric: '80 km', labelImperial: '50 mi' },
  radar_09_160_km: { metricM: 160000, imperialM: 160934, labelMetric: '160 km', labelImperial: '100 mi' },
};

export const MATCHING_POI_CATEGORY_BY_DEF: Record<string, string> = {
  matching_01_commercial_airport: 'commercial_airport',
  matching_09_mountain: 'mountain',
  matching_11_park: 'park',
  matching_12_amusement_park: 'amusement_park',
  matching_13_zoo: 'zoo',
  matching_14_aquarium: 'aquarium',
  matching_15_golf_course: 'golf_course',
  matching_16_museum: 'museum',
  matching_17_movie_theater: 'movie_theater',
  matching_18_hospital: 'hospital',
  matching_19_library: 'library',
  matching_20_foreign_consulate: 'foreign_consulate',
};

export const MEASURING_POI_CATEGORY_BY_DEF: Record<string, string> = {
  measuring_01_commercial_airport: 'commercial_airport',
  measuring_02_high_speed_train_line: 'high_speed_rail',
  measuring_08_body_of_water: 'body_of_water',
  measuring_09_coastline: 'coastline',
  measuring_10_mountain: 'mountain',
  measuring_11_park: 'park',
  measuring_12_amusement_park: 'amusement_park',
  measuring_13_zoo: 'zoo',
  measuring_14_aquarium: 'aquarium',
  measuring_15_golf_course: 'golf_course',
  measuring_16_museum: 'museum',
  measuring_17_movie_theater: 'movie_theater',
  measuring_18_hospital: 'hospital',
  measuring_19_library: 'library',
  measuring_20_foreign_consulate: 'foreign_consulate',
};

export const TENTACLES_SPEC_BY_DEF: Record<
  string,
  { metricM: number; imperialM: number; poiCategory: string }
> = {
  tentacles_01_museums: { metricM: 2000, imperialM: 1609, poiCategory: 'museum' },
  tentacles_02_libraries: { metricM: 2000, imperialM: 1609, poiCategory: 'library' },
  tentacles_03_movie_theaters: { metricM: 2000, imperialM: 1609, poiCategory: 'movie_theater' },
  tentacles_04_hospitals: { metricM: 2000, imperialM: 1609, poiCategory: 'hospital' },
  tentacles_05_metro_lines: { metricM: 25000, imperialM: 24140, poiCategory: 'metro_line' },
  tentacles_06_zoos: { metricM: 25000, imperialM: 24140, poiCategory: 'zoo' },
  tentacles_07_aquariums: { metricM: 25000, imperialM: 24140, poiCategory: 'aquarium' },
  tentacles_08_amusement_parks: { metricM: 25000, imperialM: 24140, poiCategory: 'amusement_park' },
};

// Metro Vancouver BC–Washington 49th parallel + Point Roberts peninsula border.
export const INTL_BORDER_LINE_MAIN = turf.lineString([
  [-123.35, 49.0022],
  [-122.92, 49.0022],
  [-122.65, 49.0022],
  [-122.15, 49.0022],
]);
export const INTL_BORDER_POINT_ROBERTS = turf.lineString([
  [-123.084, 49.0022],
  [-123.015, 49.0022],
]);

// Warm in-memory caches for serverless Cloud Function containers.
const regionCache = new Map<string, EvalRegionDataWire>();
const gtfsHubsCache = new Map<string, GtfsHubWire[]>();
const areaPackSnapshotCache = new Map<string, EvalAreaPackWire>();

/**
 * Resolves the authoritative answering mode for a question, enforcing:
 * - Photos are ALWAYS `manual`.
 * - Category overrides take precedence over global default.
 * - Explicit `requestedMode` is honored when valid (e.g. `Ask Each Time` override).
 */
export function resolveEffectiveAnswerMode(params: {
  policy?: AnsweringPolicyWire | null;
  category: string;
  requestedMode?: string | null;
}): AnsweringModeWire {
  const cat = params.category.trim().toLowerCase();
  if (cat === 'photo' || cat === 'photos') {
    return 'manual';
  }

  const requested = String(params.requestedMode ?? '').trim() as AnsweringModeWire;
  if (VALID_MODES.has(requested)) {
    return requested;
  }

  const policy = params.policy;
  if (!policy) return 'auto_send';

  const overrides = (policy.categoryOverrides ?? {}) as Record<string, string | undefined>;
  const catOverride = overrides[cat] as AnsweringModeWire | undefined;
  if (catOverride && VALID_MODES.has(catOverride)) {
    return catOverride;
  }

  return VALID_MODES.has(policy.defaultMode) ? policy.defaultMode : 'auto_send';
}

/**
 * Computes the Option A Auto-Send commit timestamp (`autoSendAtEpochMs`).
 * - Default reaction window: `nowMs + graceSec * 1000`, capped at `dueAtEpochMs - 5000`.
 * - `Hold (4:55)`: pushes `autoSendAtEpochMs` to `dueAtEpochMs - 5000` so the Hider
 *   gets their full legal 5-minute window and still auto-sends before timing out.
 */
export function computeAutoSendSchedule(params: {
  nowMs: number;
  dueAtEpochMs: number;
  graceSec: number;
  isHeldByHider: boolean;
}): number {
  const { nowMs, dueAtEpochMs, graceSec, isHeldByHider } = params;
  const safeDeadline = dueAtEpochMs - 5000;
  if (isHeldByHider) {
    if (safeDeadline <= nowMs) {
      return Math.max(nowMs + 2000, dueAtEpochMs - 1500);
    }
    return safeDeadline;
  }

  const candidate = nowMs + Math.max(10, graceSec) * 1000;
  if (safeDeadline > nowMs + 5000) {
    return Math.min(candidate, safeDeadline);
  }
  return Math.max(nowMs + 2000, dueAtEpochMs - 2000);
}

/**
 * Resolves `hiderPrivate/eval_{qId}` lifecycle status & auto-commit timestamp,
 * enforcing the Curse of the Trickster Safety Guard (pauses Auto-Send so
 * Hider explicitly Confirms or Lies).
 */
export function resolveAutoEvalLifecycle(params: {
  effectiveMode: AnsweringModeWire;
  confidence: EvalConfidenceWire;
  tricksterChargesRemaining: number;
  nowMs: number;
  dueAtEpochMs: number;
  graceSec: number;
}): {
  status: HiderEvalStatusWire;
  tricksterGuarded: boolean;
  autoSendAtEpochMs?: number;
} {
  const tricksterGuarded = params.tricksterChargesRemaining > 0;
  if (params.confidence === 'fallback_manual') {
    return { status: 'fallback_manual', tricksterGuarded };
  }
  if (params.effectiveMode === 'auto_send') {
    if (tricksterGuarded) {
      return { status: 'trickster_paused', tricksterGuarded: true };
    }
    return {
      status: 'pending_reaction',
      tricksterGuarded: false,
      autoSendAtEpochMs: computeAutoSendSchedule({
        nowMs: params.nowMs,
        dueAtEpochMs: params.dueAtEpochMs,
        graceSec: params.graceSec,
        isHeldByHider: false,
      }),
    };
  }
  return {
    status: tricksterGuarded ? 'trickster_paused' : 'pending_confirm',
    tricksterGuarded,
  };
}

/**
 * Bilinear DEM elevation sampler (matches client `ElevationGrid.sampleElevationM`).
 */
export function sampleElevationMeters(
  grid: ElevationGridWire | undefined,
  lat: number,
  lng: number,
): number {
  if (
    !grid ||
    grid.rows < 2 ||
    grid.cols < 2 ||
    grid.maxLat <= grid.minLat ||
    grid.maxLng <= grid.minLng ||
    grid.valuesM.length < grid.rows * grid.cols
  ) {
    return 0;
  }
  const normR = Math.min(
    grid.rows - 1,
    Math.max(0, ((lat - grid.minLat) / (grid.maxLat - grid.minLat)) * (grid.rows - 1)),
  );
  const normC = Math.min(
    grid.cols - 1,
    Math.max(0, ((lng - grid.minLng) / (grid.maxLng - grid.minLng)) * (grid.cols - 1)),
  );
  const r0 = Math.min(grid.rows - 2, Math.max(0, Math.floor(normR)));
  const c0 = Math.min(grid.cols - 2, Math.max(0, Math.floor(normC)));
  const dr = normR - r0;
  const dc = normC - c0;

  const v00 = grid.valuesM[r0 * grid.cols + c0] ?? 0;
  const v01 = grid.valuesM[r0 * grid.cols + (c0 + 1)] ?? 0;
  const v10 = grid.valuesM[(r0 + 1) * grid.cols + c0] ?? 0;
  const v11 = grid.valuesM[(r0 + 1) * grid.cols + (c0 + 1)] ?? 0;

  const top = v00 * (1 - dc) + v01 * dc;
  const bottom = v10 * (1 - dc) + v11 * dc;
  return Number((top * (1 - dr) + bottom * dr).toFixed(1));
}

function toTurfPoint(p: LatLngPointWire) {
  return turf.point([p.lng, p.lat]);
}

function metersBetweenPoints(a: LatLngPointWire, b: LatLngPointWire): number {
  return turf.distance(toTurfPoint(a), toTurfPoint(b), { units: 'meters' });
}

export function ringToCoords(ring: GeoRingWire): number[][] {
  const raw = ring?.pts ?? [];
  const coords: number[][] = [];
  for (let i = 0; i + 1 < raw.length; i += 2) {
    const lat = Number(raw[i]);
    const lng = Number(raw[i + 1]);
    if (Number.isFinite(lat) && Number.isFinite(lng)) {
      coords.push([lng, lat]);
    }
  }
  if (coords.length >= 3) {
    const first = coords[0];
    const last = coords[coords.length - 1];
    if (first[0] !== last[0] || first[1] !== last[1]) {
      coords.push([first[0], first[1]]);
    }
  }
  return coords;
}

function pointInGeoRings(point: LatLngPointWire, rings: GeoRingWire[]): boolean {
  const pt = toTurfPoint(point);
  for (const ring of rings) {
    const coords = ringToCoords(ring);
    if (coords.length < 4) continue;
    try {
      if (turf.booleanPointInPolygon(pt, turf.polygon([coords]))) {
        return true;
      }
    } catch {
      // Ignore degenerate polygons.
    }
  }
  return false;
}

export function minDistanceToBoundaryRingsMeters(
  point: LatLngPointWire,
  rings: GeoRingWire[],
): number | null {
  const pt = toTurfPoint(point);
  let best = Number.POSITIVE_INFINITY;
  for (const ring of rings) {
    const coords = ringToCoords(ring);
    if (coords.length < 2) continue;
    try {
      const dist = turf.pointToLineDistance(pt, turf.lineString(coords), {
        units: 'meters',
      });
      if (dist < best) best = dist;
    } catch {
      // Ignore degenerate line rings.
    }
  }
  return Number.isFinite(best) ? best : null;
}

function resolveHiderPoint(params: EvaluateQuestionParams): {
  point: LatLngPointWire;
  source: 'live_gps' | 'zone_center';
} {
  const live = params.hiderLocation;
  if (live && Number.isFinite(live.lat) && Number.isFinite(live.lng)) {
    return { point: live, source: 'live_gps' };
  }
  if (
    Number.isFinite(params.privateState.zoneCenterLat) &&
    Number.isFinite(params.privateState.zoneCenterLng)
  ) {
    return {
      point: {
        lat: params.privateState.zoneCenterLat!,
        lng: params.privateState.zoneCenterLng!,
      },
      source: 'zone_center',
    };
  }
  return {
    point: { lat: 49.2827, lng: -123.1207 },
    source: 'zone_center',
  };
}

function resolveSeekerPoint(params: EvaluateQuestionParams): LatLngPointWire {
  const inp = params.seekerInput;
  if (Number.isFinite(inp.seekerLat) && Number.isFinite(inp.seekerLng)) {
    return { lat: inp.seekerLat!, lng: inp.seekerLng! };
  }
  if (
    params.seekerLocation &&
    Number.isFinite(params.seekerLocation.lat) &&
    Number.isFinite(params.seekerLocation.lng)
  ) {
    return params.seekerLocation;
  }
  if (
    Number.isFinite(inp.thermometerEndLat) &&
    Number.isFinite(inp.thermometerEndLng)
  ) {
    return { lat: inp.thermometerEndLat!, lng: inp.thermometerEndLng! };
  }
  return { lat: 49.2858, lng: -123.1117 }; // Waterfront Station fallback
}

export function activePoisForCategory(
  category: string,
  regionData: EvalRegionDataWire,
  areaPack?: EvalAreaPackWire | null,
): PoiWire[] {
  const packPois = areaPack?.pois;
  if (Array.isArray(packPois) && packPois.length > 0) {
    const inPackForCat = packPois.filter((p) => p.category === category);
    if (inPackForCat.length > 0) {
      return inPackForCat.filter((p) => p.active !== false);
    }
    // High-speed rail can be explicitly blank/absent; for other geographic layers
    // such as coastline/body_of_water/mountain if omitted in compact snapshots,
    // allow falling back to regionData.defaultPois when regionData has them.
    if (category === 'high_speed_rail') {
      return [];
    }
  }
  return (regionData.defaultPois ?? []).filter(
    (p) => p.category === category && p.active !== false,
  );
}

export function findNearestPoi(
  point: LatLngPointWire,
  pois: PoiWire[],
): { poi: PoiWire; distanceMeters: number } | null {
  if (pois.length === 0) return null;
  let best: PoiWire = pois[0];
  let bestDist = Number.POSITIVE_INFINITY;
  for (const poi of pois) {
    const d = metersBetweenPoints(point, { lat: poi.lat, lng: poi.lng });
    if (d < bestDist) {
      bestDist = d;
      best = poi;
    }
  }
  return { poi: best, distanceMeters: bestDist };
}

export function activeHubs(
  gtfsHubs: GtfsHubWire[] | undefined,
  areaPack?: EvalAreaPackWire | null,
): GtfsHubWire[] {
  const removed = new Set(areaPack?.removedHubIds ?? []);
  const base = (gtfsHubs ?? []).filter((h) => !removed.has(h.hubId));
  const custom: GtfsHubWire[] = (areaPack?.customStations ?? []).map((c) => ({
    hubId: c.hubId,
    name: c.name,
    nameLength: c.name.length,
    lat: c.lat,
    lng: c.lng,
    routeIds: ['CUSTOM'],
    routeShortNames: ['Custom'],
    tiers: [c.tier ?? 'ftn_bus'],
    primaryTier: c.tier ?? 'ftn_bus',
  }));
  return [...base, ...custom];
}

export function findNearestHub(
  point: LatLngPointWire,
  hubs: GtfsHubWire[],
): { hub: GtfsHubWire; distanceMeters: number } | null {
  if (hubs.length === 0) return null;
  let best = hubs[0];
  let bestDist = Number.POSITIVE_INFINITY;
  for (const hub of hubs) {
    const d = metersBetweenPoints(point, { lat: hub.lat, lng: hub.lng });
    if (d < bestDist) {
      bestDist = d;
      best = hub;
    }
  }
  return { hub: best, distanceMeters: bestDist };
}

export function findContainingAdmin(
  point: LatLngPointWire,
  boundaries: AdminBoundaryWire[],
  allowNearestCenterFallback: boolean,
): AdminBoundaryWire | null {
  // Prefer official municipalities first before electoral areas.
  const ordered = [
    ...boundaries.filter((b) => !b.isElectoralArea),
    ...boundaries.filter((b) => b.isElectoralArea),
  ];
  for (const b of ordered) {
    if (pointInGeoRings(point, b.rings ?? [])) {
      return b;
    }
  }
  if (!allowNearestCenterFallback || ordered.length === 0) {
    return null;
  }
  // Shoreline / pier / bridge GPS tolerance: fall back to nearest boundary within 2.5 km.
  let nearest: AdminBoundaryWire | null = null;
  let nearestDist = Number.POSITIVE_INFINITY;
  for (const b of ordered) {
    const borderDist = minDistanceToBoundaryRingsMeters(point, b.rings ?? []);
    const centerDist = b.center ? metersBetweenPoints(point, b.center) : Number.POSITIVE_INFINITY;
    const d = borderDist ?? centerDist;
    if (d < nearestDist) {
      nearestDist = d;
      nearest = b;
    }
  }
  return nearestDist <= 2500 ? nearest : null;
}

export function findLandmassForPoint(
  point: LatLngPointWire,
  landmasses: LandmassPolygonWire[],
): LandmassPolygonWire | null {
  const islands = landmasses.filter((l) => !l.isMainlandFallback);
  for (const island of islands) {
    if (pointInGeoRings(point, island.rings ?? [])) {
      return island;
    }
  }
  const mainland = landmasses.find((l) => l.isMainlandFallback);
  if (mainland) {
    if (!mainland.rings?.length || pointInGeoRings(point, mainland.rings)) {
      return mainland;
    }
    return mainland;
  }
  return null;
}

export function parseCustomRadiusMeters(input: QuestionSeekerInputWire): number {
  const val = Number(input.customDistanceValue ?? 0);
  const unit = String(input.customDistanceUnit ?? 'km').trim().toLowerCase();
  if (!Number.isFinite(val) || val <= 0) return 1000;
  if (unit === 'm' || unit === 'meters' || unit === 'meter') return val;
  if (unit === 'mi' || unit === 'mile' || unit === 'miles') return val * 1609.344;
  if (unit === 'ft' || unit === 'feet' || unit === 'foot') return val * 0.3048;
  return val * 1000;
}

/**
 * Default OpenStreetMap Nominatim reverse geocode helper for `matching_04_street_or_path`
 * with a tight timeout and automatic manual fallback on ambiguity.
 */
export async function defaultReverseGeocodeStreet(
  point: LatLngPointWire,
): Promise<string | null> {
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 3500);
  try {
    const url = `https://nominatim.openstreetmap.org/reverse?format=jsonv2&lat=${point.lat.toFixed(6)}&lon=${point.lng.toFixed(6)}&zoom=17&addressdetails=1`;
    const res = await fetch(url, {
      headers: {
        'User-Agent': 'HideAndSeekLowerMainland/1.0',
        Accept: 'application/json',
      },
      signal: controller.signal,
    });
    if (!res.ok) return null;
    const data = (await res.json()) as {
      address?: {
        road?: string;
        pedestrian?: string;
        footway?: string;
        cycleway?: string;
        path?: string;
      };
    };
    const addr = data.address;
    const raw =
      addr?.road ??
      addr?.pedestrian ??
      addr?.footway ??
      addr?.cycleway ??
      addr?.path;
    return raw && raw.trim().length > 0 ? raw.trim() : null;
  } catch {
    return null;
  } finally {
    clearTimeout(timeout);
  }
}

/**
 * Fetches polyline segments for a named street/path around [seekerPt] via OSM Overpass
 * so `matching_04_street_or_path` can carve or intersect the street corridor on map cutdown.
 */
export async function fetchStreetCorridorLines(params: {
  streetName: string;
  seekerPt: LatLngPointWire;
}): Promise<Array<Array<[number, number]>>> {
  const cleanName = params.streetName.trim();
  if (!cleanName) return [];
  const escaped = cleanName.replace(/[.*+?^${}()|[\]\\"]/g, '\\$&');
  const s = (params.seekerPt.lat - 0.16).toFixed(4);
  const n = (params.seekerPt.lat + 0.16).toFixed(4);
  const w = (params.seekerPt.lng - 0.24).toFixed(4);
  const e = (params.seekerPt.lng + 0.24).toFixed(4);
  const query = `[out:json][timeout:4];way["highway"]["name"~"^${escaped}$",i](${s},${w},${n},${e});out geom;`;

  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 4500);
  try {
    const res = await fetch('https://overpass-api.de/api/interpreter', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
        'User-Agent': 'HideAndSeekLowerMainland/1.0',
        Accept: 'application/json',
      },
      body: `data=${encodeURIComponent(query)}`,
      signal: controller.signal,
    });
    if (!res.ok) return [];
    const data = (await res.json()) as {
      elements?: Array<{
        type?: string;
        geometry?: Array<{ lat: number; lon: number }>;
      }>;
    };
    const lines: Array<Array<[number, number]>> = [];
    for (const el of data.elements ?? []) {
      if (el.type !== 'way' || !Array.isArray(el.geometry) || el.geometry.length < 2) {
        continue;
      }
      const coords: Array<[number, number]> = [];
      for (const pt of el.geometry) {
        if (Number.isFinite(pt.lat) && Number.isFinite(pt.lon)) {
          coords.push([pt.lon, pt.lat]);
        }
      }
      if (coords.length >= 2) {
        lines.push(coords);
      }
      if (lines.length >= 80) break;
    }
    return lines;
  } catch {
    return [];
  } finally {
    clearTimeout(timeout);
  }
}

function formatDistLabel(meters: number, unitSystem: UnitSystemWire): string {
  if (unitSystem === 'imperial') {
    const miles = meters / 1609.344;
    return miles >= 0.25 ? `${miles.toFixed(2)} mi` : `${Math.round(meters * 3.28084)} ft`;
  }
  return meters >= 1000 ? `${(meters / 1000).toFixed(2)} km` : `${Math.round(meters)} m`;
}

/**
 * Evaluates any of the 62 auto-evaluable Jet Lag Hide + Seek questions
 * purely on server-side spatial & transit fixtures without ever exposing
 * Hider coordinates in the public `targetGeometry` or `calculatedAnswer`.
 */
export async function evaluateQuestionData(
  params: EvaluateQuestionParams,
): Promise<AutoEvalResultWire> {
  const { questionDefId, category, unitSystem, seekerInput, privateState, regionData, areaPack, gtfsHubs, nowMs } =
    params;
  const hiderResolved = resolveHiderPoint(params);
  const hiderPt = hiderResolved.point;
  const seekerPt = resolveSeekerPoint(params);

  // 1. RADAR (10 questions)
  if (category === 'radar') {
    const preset = RADAR_RADIUS_BY_DEF[questionDefId];
    const radiusM = preset
      ? unitSystem === 'imperial'
        ? preset.imperialM
        : preset.metricM
      : parseCustomRadiusMeters(seekerInput);

    const distM = metersBetweenPoints(seekerPt, hiderPt);
    const keepInside = distM <= radiusM;
    const answer = keepInside ? 'Yes' : 'No';
    const radiusLabel = preset
      ? unitSystem === 'imperial'
        ? preset.labelImperial
        : preset.labelMetric
      : `${seekerInput.customDistanceValue ?? 1} ${seekerInput.customDistanceUnit ?? 'km'}`;

    return {
      calculatedAnswer: answer,
      confidence: hiderResolved.source === 'live_gps' ? 'exact' : 'approximate',
      summary: `Hider (${hiderResolved.source === 'live_gps' ? 'Live GPS' : 'Zone center'}) is ${formatDistLabel(distM, unitSystem)} from Seeker pin vs ${radiusLabel} threshold -> ${answer}.`,
      details: {
        distanceMeters: Math.round(distM),
        radiusMeters: Math.round(radiusM),
        hiderSource: hiderResolved.source,
      },
      targetGeometry: {
        type: 'radar_circle',
        centerLat: seekerPt.lat,
        centerLng: seekerPt.lng,
        radiusMeters: Math.round(radiusM),
        keepInside,
      },
      computedAtEpochMs: nowMs,
    };
  }

  // 2. THERMOMETER (4 questions)
  if (category === 'thermometer') {
    const startPt: LatLngPointWire = {
      lat: Number(seekerInput.thermometerStartLat ?? seekerPt.lat),
      lng: Number(seekerInput.thermometerStartLng ?? seekerPt.lng),
    };
    const endPt: LatLngPointWire = {
      lat: Number(seekerInput.thermometerEndLat ?? seekerPt.lat),
      lng: Number(seekerInput.thermometerEndLng ?? seekerPt.lng),
    };
    const distFromStart = metersBetweenPoints(startPt, hiderPt);
    const distFromEnd = metersBetweenPoints(endPt, hiderPt);
    const keepCloserToEnd = distFromEnd < distFromStart;
    const answer = keepCloserToEnd ? 'Hotter' : 'Colder';

    return {
      calculatedAnswer: answer,
      confidence: hiderResolved.source === 'live_gps' ? 'exact' : 'approximate',
      summary: `End pin distance ${formatDistLabel(distFromEnd, unitSystem)} vs Start pin ${formatDistLabel(distFromStart, unitSystem)} -> ${answer}.`,
      details: {
        distFromStartMeters: Math.round(distFromStart),
        distFromEndMeters: Math.round(distFromEnd),
        hiderSource: hiderResolved.source,
      },
      targetGeometry: {
        type: 'thermometer_bisector',
        startLat: startPt.lat,
        startLng: startPt.lng,
        endLat: endPt.lat,
        endLng: endPt.lng,
        keepCloserToEnd,
      },
      computedAtEpochMs: nowMs,
    };
  }

  // 3. TENTACLES (8 questions)
  if (category === 'tentacles') {
    const spec = TENTACLES_SPEC_BY_DEF[questionDefId] ?? {
      metricM: 2000,
      imperialM: 1609,
      poiCategory: 'museum',
    };
    const reachM = unitSystem === 'imperial' ? spec.imperialM : spec.metricM;
    const distM = metersBetweenPoints(seekerPt, hiderPt);
    const withinReach = distM <= reachM;

    if (!withinReach) {
      return {
        calculatedAnswer: 'Not within reach',
        confidence: hiderResolved.source === 'live_gps' ? 'exact' : 'approximate',
        summary: `Hider is ${formatDistLabel(distM, unitSystem)} away (outside ${formatDistLabel(reachM, unitSystem)} reach).`,
        details: {
          distanceMeters: Math.round(distM),
          reachMeters: reachM,
        },
        targetGeometry: {
          type: 'tentacles_reach',
          centerLat: seekerPt.lat,
          centerLng: seekerPt.lng,
          radiusMeters: reachM,
          withinReach: false,
        },
        computedAtEpochMs: nowMs,
      };
    }

    if (spec.poiCategory === 'metro_line') {
      const hubs = activeHubs(gtfsHubs, areaPack).filter(
        (h) => h.tiers.includes('rail_ferry') || h.tiers.includes('wce'),
      );
      const chosenHub = privateState.chosenStationId
        ? hubs.find((h) => h.hubId === privateState.chosenStationId)
        : undefined;
      const nearest = chosenHub
        ? {
            hub: chosenHub,
            distanceMeters: metersBetweenPoints(hiderPt, {
              lat: chosenHub.lat,
              lng: chosenHub.lng,
            }),
          }
        : findNearestHub(hiderPt, hubs);

      if (!nearest) {
        return {
          calculatedAnswer: 'Manual Check Required',
          confidence: 'fallback_manual',
          summary: 'No metro/rail stations found in GTFS dataset; enter closest line manually.',
          targetGeometry: {
            type: 'tentacles_reach',
            centerLat: seekerPt.lat,
            centerLng: seekerPt.lng,
            radiusMeters: reachM,
            withinReach: true,
          },
          computedAtEpochMs: nowMs,
        };
      }

      const routeLabel =
        nearest.hub.routeShortNames.find((r) => r.trim().length > 0) ??
        nearest.hub.name;
      const answer = `${nearest.hub.name} (${routeLabel})`;
      return {
        calculatedAnswer: answer,
        confidence: 'exact',
        summary: `Within ${formatDistLabel(reachM, unitSystem)} (${formatDistLabel(distM, unitSystem)}) — closest rail hub/line: ${answer}.`,
        details: {
          hubId: nearest.hub.hubId,
          distanceToFeatureMeters: Math.round(nearest.distanceMeters),
        },
        targetGeometry: {
          type: 'tentacles_reach',
          centerLat: seekerPt.lat,
          centerLng: seekerPt.lng,
          radiusMeters: reachM,
          withinReach: true,
          matchedPoiId: nearest.hub.hubId,
          matchedPoiName: answer,
        },
        computedAtEpochMs: nowMs,
      };
    }

    const pois = activePoisForCategory(spec.poiCategory, regionData, areaPack);
    const nearestPoi = findNearestPoi(hiderPt, pois);
    if (!nearestPoi) {
      return {
        calculatedAnswer: 'Manual Check Required',
        confidence: 'fallback_manual',
        summary: `No active ${spec.poiCategory.replace(/_/g, ' ')} POIs in pack.`,
        targetGeometry: {
          type: 'tentacles_reach',
          centerLat: seekerPt.lat,
          centerLng: seekerPt.lng,
          radiusMeters: reachM,
          withinReach: true,
        },
        computedAtEpochMs: nowMs,
      };
    }

    return {
      calculatedAnswer: nearestPoi.poi.name,
      confidence: 'exact',
      summary: `Within ${formatDistLabel(reachM, unitSystem)} (${formatDistLabel(distM, unitSystem)}) — closest place: ${nearestPoi.poi.name}.`,
      details: {
        poiId: nearestPoi.poi.id,
        distanceToFeatureMeters: Math.round(nearestPoi.distanceMeters),
      },
      targetGeometry: {
        type: 'tentacles_reach',
        centerLat: seekerPt.lat,
        centerLng: seekerPt.lng,
        radiusMeters: reachM,
        withinReach: true,
        matchedPoiId: nearestPoi.poi.id,
        matchedPoiName: nearestPoi.poi.name,
      },
      computedAtEpochMs: nowMs,
    };
  }

  // 4. MATCHING (20 questions)
  if (category === 'matching') {
    const poiCat = MATCHING_POI_CATEGORY_BY_DEF[questionDefId];
    if (poiCat) {
      const pois = activePoisForCategory(poiCat, regionData, areaPack);
      const seekerNearest = findNearestPoi(seekerPt, pois);
      const hiderNearest = findNearestPoi(hiderPt, pois);
      if (!seekerNearest || !hiderNearest) {
        return {
          calculatedAnswer: 'Null',
          confidence: 'exact',
          summary: `No active ${poiCat.replace(/_/g, ' ')} POIs configured — Null.`,
          targetGeometry: { type: 'none' },
          computedAtEpochMs: nowMs,
        };
      }
      const keepSame = seekerNearest.poi.id === hiderNearest.poi.id;
      return {
        calculatedAnswer: keepSame ? 'Yes' : 'No',
        confidence: 'exact',
        summary: `Seeker nearest: ${seekerNearest.poi.name} vs Hider nearest: ${hiderNearest.poi.name} -> ${keepSame ? 'Yes' : 'No'}.`,
        details: {
          seekerNearestId: seekerNearest.poi.id,
          seekerNearestName: seekerNearest.poi.name,
          hiderNearestName: hiderNearest.poi.name,
        },
        targetGeometry: {
          type: 'poi_voronoi_match',
          poiCategory: poiCat,
          seekerNearestPoiId: seekerNearest.poi.id,
          seekerNearestPoiName: seekerNearest.poi.name,
          keepSame,
        },
        computedAtEpochMs: nowMs,
      };
    }

    if (questionDefId === 'matching_02_transit_line') {
      const hubs = activeHubs(gtfsHubs, areaPack);
      const hiderHub =
        (privateState.chosenStationId
          ? hubs.find((h) => h.hubId === privateState.chosenStationId)
          : undefined) ?? findNearestHub(hiderPt, hubs)?.hub;
      const seekerHub = findNearestHub(seekerPt, hubs)?.hub;

      if (!hiderHub) {
        return {
          calculatedAnswer: 'Manual Check Required',
          confidence: 'fallback_manual',
          summary: 'Hider station route list unavailable; confirm manually.',
          targetGeometry: { type: 'none' },
          computedAtEpochMs: nowMs,
        };
      }

      const noteLower = (seekerInput.clarificationNote ?? '').trim().toLowerCase();
      if (noteLower.length > 0) {
        const matched = hiderHub.routeShortNames.some((r) => {
          const clean = r.trim().toLowerCase();
          return clean.length > 0 && noteLower.includes(clean);
        });
        return {
          calculatedAnswer: matched ? 'Yes' : 'No',
          confidence: 'approximate',
          summary: `Checked "${hiderHub.name}" routes (${hiderHub.routeShortNames.join(', ')}) against seeker transit note.`,
          details: {
            hiderStationName: hiderHub.name,
            hiderRoutes: hiderHub.routeShortNames,
          },
          targetGeometry: { type: 'none' },
          computedAtEpochMs: nowMs,
        };
      }

      if (seekerHub) {
        const seekerRouteSet = new Set([
          ...seekerHub.routeIds,
          ...seekerHub.routeShortNames.map((r) => r.toLowerCase()),
        ]);
        const shared =
          hiderHub.routeIds.some((id) => seekerRouteSet.has(id)) ||
          hiderHub.routeShortNames.some((r) =>
            seekerRouteSet.has(r.toLowerCase()),
          );
        return {
          calculatedAnswer: shared ? 'Yes' : 'No',
          confidence: 'approximate',
          summary: `Compared Seeker nearest hub (${seekerHub.name}) vs Hider station (${hiderHub.name}) routes — double-check if screenshot shows a specific route.`,
          targetGeometry: { type: 'none' },
          computedAtEpochMs: nowMs,
        };
      }

      return {
        calculatedAnswer: 'Manual Check Required',
        confidence: 'fallback_manual',
        summary: 'Transit line requires inspecting Seeker transit screenshot.',
        targetGeometry: { type: 'none' },
        computedAtEpochMs: nowMs,
      };
    }

    if (questionDefId === 'matching_03_station_s_name_length') {
      const hubs = activeHubs(gtfsHubs, areaPack);
      const seekerHub = findNearestHub(seekerPt, hubs)?.hub;
      const hiderStationName =
        privateState.chosenStationName ??
        findNearestHub(hiderPt, hubs)?.hub.name;

      if (!seekerHub || !hiderStationName) {
        return {
          calculatedAnswer: 'Manual Check Required',
          confidence: 'fallback_manual',
          summary: 'Transit station names missing; enter length match manually.',
          targetGeometry: { type: 'none' },
          computedAtEpochMs: nowMs,
        };
      }

      const seekerLen = seekerHub.nameLength ?? seekerHub.name.length;
      const hiderLen = hiderStationName.length;
      const keepEqual = seekerLen === hiderLen;
      return {
        calculatedAnswer: keepEqual ? 'Yes' : 'No',
        confidence: 'exact',
        summary: `Seeker hub "${seekerHub.name}" (${seekerLen} chars) vs Hider station "${hiderStationName}" (${hiderLen} chars) -> ${keepEqual ? 'Yes' : 'No'}.`,
        details: { seekerLen, hiderLen, seekerHubName: seekerHub.name },
        targetGeometry: {
          type: 'station_name_length',
          targetLength: seekerLen,
          keepEqual,
        },
        computedAtEpochMs: nowMs,
      };
    }

    if (questionDefId === 'matching_04_street_or_path') {
      const geocode = params.reverseGeocodeStreet;
      if (geocode) {
        const [seekerStreet, hiderStreet] = await Promise.all([
          geocode(seekerPt),
          geocode(hiderPt),
        ]);
        if (seekerStreet && hiderStreet) {
          const norm = (s: string) => s.trim().toLowerCase().replace(/\s+/g, ' ');
          const same = norm(seekerStreet) === norm(hiderStreet);
          return {
            calculatedAnswer: same ? 'Yes' : 'No',
            confidence: 'approximate',
            summary: `Reverse-geocoded streets: "${seekerStreet}" vs "${hiderStreet}" -> ${same ? 'Yes' : 'No'}. Verify divided highway / alleyway edge cases.`,
            details: { seekerStreet, hiderStreet },
            targetGeometry: {
              type: 'street_match',
              streetName: seekerStreet,
              keepSame: same,
            },
            computedAtEpochMs: nowMs,
          };
        }
      }
      return {
        calculatedAnswer: 'Manual Check Required',
        confidence: 'fallback_manual',
        summary: 'Street/path reverse geocode inconclusive — confirm street name manually.',
        targetGeometry: { type: 'none' },
        computedAtEpochMs: nowMs,
      };
    }

    if (questionDefId === 'matching_05_1st_admin_division') {
      // Lower Mainland, BC: entire region lies in British Columbia unless south of 49th parallel.
      const inBc = (p: LatLngPointWire) => p.lat >= 49.0022;
      const same = inBc(seekerPt) === inBc(hiderPt);
      return {
        calculatedAnswer: same ? 'Yes' : 'No',
        confidence: 'exact',
        summary: `1st Admin Division (Province/State): Both in British Columbia -> ${same ? 'Yes' : 'No'}.`,
        targetGeometry: {
          type: 'admin_polygon_match',
          adminLevel: 4,
          boundaryId: 'bc',
          boundaryName: 'British Columbia',
          keepInside: same,
        },
        computedAtEpochMs: nowMs,
      };
    }

    if (questionDefId === 'matching_06_2nd_admin_division') {
      // Regional District level (Metro Vancouver).
      const muniSeeker = findContainingAdmin(seekerPt, regionData.municipalities, true);
      const muniHider = findContainingAdmin(hiderPt, regionData.municipalities, true);
      const same = muniSeeker != null && muniHider != null;
      return {
        calculatedAnswer: same ? 'Yes' : 'Null',
        confidence: 'exact',
        summary: same
          ? 'Both inside Metro Vancouver Regional District (2nd Admin Division) -> Yes.'
          : 'Outside 2nd Admin District boundaries -> Null.',
        targetGeometry: {
          type: 'admin_polygon_match',
          adminLevel: 6,
          boundaryId: 'metro_vancouver',
          boundaryName: 'Metro Vancouver Regional District',
          keepInside: same,
        },
        computedAtEpochMs: nowMs,
      };
    }

    if (questionDefId === 'matching_07_3rd_admin_division') {
      const seekerMuni = findContainingAdmin(seekerPt, regionData.municipalities, true);
      const hiderMuni = findContainingAdmin(hiderPt, regionData.municipalities, true);
      if (!seekerMuni || !hiderMuni) {
        return {
          calculatedAnswer: 'Null',
          confidence: 'approximate',
          summary: 'Could not map both players to a municipality polygon.',
          targetGeometry: { type: 'none' },
          computedAtEpochMs: nowMs,
        };
      }
      const keepInside = seekerMuni.id === hiderMuni.id;
      return {
        calculatedAnswer: keepInside ? 'Yes' : 'No',
        confidence: 'exact',
        summary: `Municipality: Seeker in ${seekerMuni.name} vs Hider in ${hiderMuni.name} -> ${keepInside ? 'Yes' : 'No'}.`,
        details: { seekerMuni: seekerMuni.name, hiderMuni: hiderMuni.name },
        targetGeometry: {
          type: 'admin_polygon_match',
          adminLevel: 8,
          boundaryId: seekerMuni.id,
          boundaryName: seekerMuni.name,
          keepInside,
        },
        computedAtEpochMs: nowMs,
      };
    }

    if (questionDefId === 'matching_08_4th_admin_division') {
      const seekerNb = findContainingAdmin(seekerPt, regionData.neighborhoods, false);
      const hiderNb = findContainingAdmin(hiderPt, regionData.neighborhoods, false);
      if (!seekerNb || !hiderNb) {
        return {
          calculatedAnswer: 'Null',
          confidence: 'exact',
          summary: 'One or both locations fall outside mapped neighborhood polygons -> Null.',
          targetGeometry: { type: 'none' },
          computedAtEpochMs: nowMs,
        };
      }
      const keepInside = seekerNb.id === hiderNb.id;
      return {
        calculatedAnswer: keepInside ? 'Yes' : 'No',
        confidence: 'exact',
        summary: `Neighborhood: Seeker in ${seekerNb.name} vs Hider in ${hiderNb.name} -> ${keepInside ? 'Yes' : 'No'}.`,
        targetGeometry: {
          type: 'admin_polygon_match',
          adminLevel: 10,
          boundaryId: seekerNb.id,
          boundaryName: seekerNb.name,
          keepInside,
        },
        computedAtEpochMs: nowMs,
      };
    }

    if (questionDefId === 'matching_10_landmass') {
      const seekerLm = findLandmassForPoint(seekerPt, regionData.landmasses);
      const hiderLm = findLandmassForPoint(hiderPt, regionData.landmasses);
      if (!seekerLm || !hiderLm) {
        return {
          calculatedAnswer: 'Null',
          confidence: 'approximate',
          summary: 'Landmass polygon data unavailable.',
          targetGeometry: { type: 'none' },
          computedAtEpochMs: nowMs,
        };
      }
      const keepSame = seekerLm.id === hiderLm.id;
      return {
        calculatedAnswer: keepSame ? 'Yes' : 'No',
        confidence: 'exact',
        summary: `Landmass: Seeker on ${seekerLm.name} vs Hider on ${hiderLm.name} -> ${keepSame ? 'Yes' : 'No'}.`,
        details: { seekerLandmass: seekerLm.name, hiderLandmass: hiderLm.name },
        targetGeometry: {
          type: 'landmass_match',
          landmassId: seekerLm.id,
          landmassName: seekerLm.name,
          keepSame,
        },
        computedAtEpochMs: nowMs,
      };
    }
  }

  // 5. MEASURING (20 questions)
  if (category === 'measuring') {
    const poiCat = MEASURING_POI_CATEGORY_BY_DEF[questionDefId];
    if (poiCat) {
      const pois = activePoisForCategory(poiCat, regionData, areaPack);
      const seekerNearest = findNearestPoi(seekerPt, pois);
      const hiderNearest = findNearestPoi(hiderPt, pois);
      if (!seekerNearest || !hiderNearest) {
        return {
          calculatedAnswer: 'Null',
          confidence: 'exact',
          summary: `No active ${poiCat.replace(/_/g, ' ')} features in this region/pack — Null (cards still awarded).`,
          targetGeometry: { type: 'none' },
          computedAtEpochMs: nowMs,
        };
      }
      const keepCloser = hiderNearest.distanceMeters < seekerNearest.distanceMeters;
      const answer = keepCloser ? 'Closer' : 'Further';
      return {
        calculatedAnswer: answer,
        confidence: 'exact',
        summary: `Hider ${formatDistLabel(hiderNearest.distanceMeters, unitSystem)} to ${hiderNearest.poi.name} vs Seeker ${formatDistLabel(seekerNearest.distanceMeters, unitSystem)} to ${seekerNearest.poi.name} -> ${answer}.`,
        details: {
          seekerDistanceMeters: Math.round(seekerNearest.distanceMeters),
          hiderDistanceMeters: Math.round(hiderNearest.distanceMeters),
        },
        targetGeometry: {
          type: 'measuring_distance',
          poiCategory: poiCat,
          seekerDistanceMeters: Math.round(seekerNearest.distanceMeters),
          keepCloser,
        },
        computedAtEpochMs: nowMs,
      };
    }

    if (questionDefId === 'measuring_03_rail_station') {
      const railHubs = activeHubs(gtfsHubs, areaPack).filter(
        (h) => h.tiers.includes('rail_ferry') || h.tiers.includes('wce'),
      );
      const seekerNearest = findNearestHub(seekerPt, railHubs);
      const hiderNearest = findNearestHub(hiderPt, railHubs);
      if (!seekerNearest || !hiderNearest) {
        return {
          calculatedAnswer: 'Null',
          confidence: 'exact',
          summary: 'No SkyTrain / SeaBus / WCE rail stations found -> Null.',
          targetGeometry: { type: 'none' },
          computedAtEpochMs: nowMs,
        };
      }
      const keepCloser = hiderNearest.distanceMeters < seekerNearest.distanceMeters;
      const answer = keepCloser ? 'Closer' : 'Further';
      return {
        calculatedAnswer: answer,
        confidence: 'exact',
        summary: `Hider ${formatDistLabel(hiderNearest.distanceMeters, unitSystem)} from ${hiderNearest.hub.name} vs Seeker ${formatDistLabel(seekerNearest.distanceMeters, unitSystem)} from ${seekerNearest.hub.name} -> ${answer}.`,
        targetGeometry: {
          type: 'measuring_distance',
          poiCategory: 'rail_station',
          seekerDistanceMeters: Math.round(seekerNearest.distanceMeters),
          keepCloser,
        },
        computedAtEpochMs: nowMs,
      };
    }

    if (questionDefId === 'measuring_04_international_border') {
      const distToBorder = (p: LatLngPointWire) => {
        const pt = toTurfPoint(p);
        const d1 = turf.pointToLineDistance(pt, INTL_BORDER_LINE_MAIN, {
          units: 'meters',
        });
        const d2 = turf.pointToLineDistance(pt, INTL_BORDER_POINT_ROBERTS, {
          units: 'meters',
        });
        return Math.min(d1, d2);
      };
      const seekerDist = distToBorder(seekerPt);
      const hiderDist = distToBorder(hiderPt);
      const keepCloser = hiderDist < seekerDist;
      const answer = keepCloser ? 'Closer' : 'Further';
      return {
        calculatedAnswer: answer,
        confidence: 'exact',
        summary: `49th Parallel border: Hider ${formatDistLabel(hiderDist, unitSystem)} vs Seeker ${formatDistLabel(seekerDist, unitSystem)} -> ${answer}.`,
        targetGeometry: {
          type: 'measuring_distance',
          poiCategory: 'international_border',
          seekerDistanceMeters: Math.round(seekerDist),
          keepCloser,
        },
        computedAtEpochMs: nowMs,
      };
    }

    if (questionDefId === 'measuring_05_1st_admin_border') {
      return {
        calculatedAnswer: 'Null',
        confidence: 'exact',
        summary: 'Entire Lower Mainland lies within BC with no nearby inter-provincial border -> Null (US border is International Border).',
        targetGeometry: { type: 'none' },
        computedAtEpochMs: nowMs,
      };
    }

    if (questionDefId === 'measuring_06_2nd_admin_border') {
      // Official game treats 2nd admin border for cities/municipalities when no county splits exist.
      const seekerMuni = findContainingAdmin(seekerPt, regionData.municipalities, true);
      const hiderMuni = findContainingAdmin(hiderPt, regionData.municipalities, true);
      const seekerDist = seekerMuni
        ? minDistanceToBoundaryRingsMeters(seekerPt, seekerMuni.rings)
        : null;
      const hiderDist = hiderMuni
        ? minDistanceToBoundaryRingsMeters(hiderPt, hiderMuni.rings)
        : null;

      if (seekerDist == null || hiderDist == null) {
        return {
          calculatedAnswer: 'Null',
          confidence: 'approximate',
          summary: 'Municipality border rings unavailable for one or both players.',
          targetGeometry: { type: 'none' },
          computedAtEpochMs: nowMs,
        };
      }
      const keepCloser = hiderDist < seekerDist;
      const answer = keepCloser ? 'Closer' : 'Further';
      return {
        calculatedAnswer: answer,
        confidence: 'approximate',
        summary: `Nearest municipal border: Hider ${formatDistLabel(hiderDist, unitSystem)} vs Seeker ${formatDistLabel(seekerDist, unitSystem)} -> ${answer}.`,
        targetGeometry: {
          type: 'measuring_distance',
          poiCategory: 'municipality_border',
          seekerDistanceMeters: Math.round(seekerDist),
          keepCloser,
        },
        computedAtEpochMs: nowMs,
      };
    }

    if (questionDefId === 'measuring_07_sea_level') {
      const seekerElev = sampleElevationMeters(
        regionData.elevationGrid,
        seekerPt.lat,
        seekerPt.lng,
      );
      const hiderElev = sampleElevationMeters(
        regionData.elevationGrid,
        hiderPt.lat,
        hiderPt.lng,
      );
      const keepCloser = Math.abs(hiderElev) < Math.abs(seekerElev);
      const answer = keepCloser ? 'Closer' : 'Further';
      return {
        calculatedAnswer: answer,
        confidence: 'exact',
        summary: `Elevation DEM: Hider ~${hiderElev} m vs Seeker ~${seekerElev} m -> ${answer} to sea level.`,
        details: { seekerElevationM: seekerElev, hiderElevationM: hiderElev },
        targetGeometry: {
          type: 'measuring_distance',
          poiCategory: 'sea_level',
          seekerDistanceMeters: Math.round(Math.abs(seekerElev)),
          keepCloser,
        },
        computedAtEpochMs: nowMs,
      };
    }
  }

  return {
    calculatedAnswer: 'Manual Check Required',
    confidence: 'fallback_manual',
    summary: `No automatic evaluator matched ${questionDefId}; please answer manually.`,
    targetGeometry: { type: 'none' },
    computedAtEpochMs: nowMs,
  };
}

/**
 * Loads region boundaries/POIs/DEM, GTFS normalized hubs, AreaPack snapshot,
 * and live RTDB GPS outside Firestore transactions (with container caching).
 */
export async function loadEvaluationContext(params: {
  db: Firestore;
  storage: Storage;
  rtdb: Database;
  gameId: string;
  gameData: Record<string, unknown>;
  hiderUid: string;
  seekerUid: string;
}): Promise<{
  regionData: EvalRegionDataWire;
  areaPack: EvalAreaPackWire | null;
  gtfsHubs: GtfsHubWire[];
  hiderLocation: LatLngPointWire | null;
  seekerLocation: LatLngPointWire | null;
}> {
  const { db, storage, rtdb, gameId, gameData, hiderUid, seekerUid } = params;
  const summary = (gameData.areaPackSummary ?? {}) as Record<string, unknown>;
  const regionId = String(summary.regionId ?? 'lower_mainland_bc').trim() || 'lower_mainland_bc';
  const snapshotPaths = (gameData.snapshotPaths ?? {}) as Record<string, unknown>;
  const areaPackPath = String(snapshotPaths.areaPackPath ?? '').trim();

  const bucket = storage.bucket();

  const loadRegion = async (): Promise<EvalRegionDataWire> => {
    const cached = regionCache.get(regionId);
    if (cached) return cached;
    const snap = await db.collection('regions').doc(regionId).get();
    const raw = (snap.exists ? snap.data() : {}) as Partial<EvalRegionDataWire>;
    const parsed: EvalRegionDataWire = {
      regionId,
      name: raw.name,
      elevationGrid: raw.elevationGrid,
      municipalities: Array.isArray(raw.municipalities) ? raw.municipalities : [],
      neighborhoods: Array.isArray(raw.neighborhoods) ? raw.neighborhoods : [],
      landmasses: Array.isArray(raw.landmasses) ? raw.landmasses : [],
      defaultPois: Array.isArray(raw.defaultPois) ? raw.defaultPois : [],
    };
    regionCache.set(regionId, parsed);
    return parsed;
  };

  const loadGtfsHubs = async (): Promise<GtfsHubWire[]> => {
    const cached = gtfsHubsCache.get(regionId);
    if (cached) return cached;
    try {
      const [bytes] = await bucket.file(`regions/${regionId}/gtfs_normalized.json`).download();
      const parsed = JSON.parse(bytes.toString('utf-8')) as {
        hubs?: GtfsHubWire[];
        stations?: GtfsHubWire[];
      };
      const hubs = Array.isArray(parsed.hubs)
        ? parsed.hubs
        : Array.isArray(parsed.stations)
          ? parsed.stations
          : [];
      gtfsHubsCache.set(regionId, hubs);
      return hubs;
    } catch {
      return [];
    }
  };

  const loadAreaPack = async (): Promise<EvalAreaPackWire | null> => {
    if (!areaPackPath) return null;
    const cached = areaPackSnapshotCache.get(areaPackPath);
    if (cached) return cached;
    try {
      const [bytes] = await bucket.file(areaPackPath).download();
      const parsed = JSON.parse(bytes.toString('utf-8')) as EvalAreaPackWire;
      areaPackSnapshotCache.set(areaPackPath, parsed);
      return parsed;
    } catch {
      return null;
    }
  };

  const readRtdbPoint = async (path: string): Promise<LatLngPointWire | null> => {
    try {
      const snap = await rtdb.ref(path).get();
      if (!snap.exists()) return null;
      const val = snap.val() as Record<string, unknown>;
      const lat = Number(val?.lat);
      const lng = Number(val?.lng);
      return Number.isFinite(lat) && Number.isFinite(lng) ? { lat, lng } : null;
    } catch {
      return null;
    }
  };

  const [regionData, gtfsHubs, areaPack, hiderLocation, seekerLocation] = await Promise.all([
    loadRegion(),
    loadGtfsHubs(),
    loadAreaPack(),
    readRtdbPoint(`liveLocations/${gameId}/hiderPrivate/${hiderUid}`),
    readRtdbPoint(`liveLocations/${gameId}/seekers/${seekerUid}`),
  ]);

  return {
    regionData,
    areaPack,
    gtfsHubs,
    hiderLocation,
    seekerLocation,
  };
}
