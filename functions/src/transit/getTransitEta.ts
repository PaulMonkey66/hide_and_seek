import { getDatabase } from 'firebase-admin/database';
import { defineSecret } from 'firebase-functions/params';
import { HttpsError, onCall } from 'firebase-functions/v2/https';

const googleRoutesApiKey = defineSecret('GOOGLE_ROUTES_API_KEY');

const GOOGLE_ROUTES_ENDPOINT =
  'https://routes.googleapis.com/directions/v2:computeRoutes';
const ETA_CACHE_TTL_MS = 2 * 60 * 1000;

export interface TransitEtaLeg {
  mode: 'WALK' | 'TRANSIT';
  durationMin: number;
  distanceMeters: number;
  lineShortName?: string;
  lineName?: string;
  lineColorHex?: string;
  vehicleType?: string;
  headsign?: string;
  departureStop?: string;
  arrivalStop?: string;
  departureTimeIso?: string;
  stopCount?: number;
}

export interface TransitEtaPayload {
  durationSec: number;
  durationText: string;
  distanceMeters: number;
  legs: TransitEtaLeg[];
  cachedAtMs: number;
}

export interface TransitEtaResult extends TransitEtaPayload {
  cached: boolean;
}

export interface EtaCacheStore {
  get(key: string): Promise<TransitEtaPayload | null>;
  set(key: string, value: TransitEtaPayload): Promise<void>;
}

const memoryEtaCache = new Map<string, TransitEtaPayload>();

/** Quantizes coordinates to ~110m precision into an RTDB-safe key. */
export function buildEtaCacheKey(
  originLat: number,
  originLng: number,
  destLat: number,
  destLng: number,
): string {
  const fmt = (n: number) => n.toFixed(3).replace('.', '_');
  return `${fmt(originLat)}_${fmt(originLng)}__${fmt(destLat)}_${fmt(destLng)}`;
}

function parseDurationSeconds(raw: unknown): number {
  if (typeof raw !== 'string') return 0;
  const match = raw.match(/^([\d.]+)s$/);
  if (!match) return 0;
  return Math.max(0, Math.round(Number(match[1])));
}

/** Parses Google Routes API v2 `computeRoutes` TRANSIT response JSON. */
export function parseRoutesApiResponse(
  rawJson: Record<string, unknown>,
  cachedAtMs = Date.now(),
): TransitEtaPayload {
  const routes = Array.isArray(rawJson.routes) ? rawJson.routes : [];
  if (routes.length === 0) {
    return {
      durationSec: 0,
      durationText: 'No transit route found',
      distanceMeters: 0,
      legs: [],
      cachedAtMs,
    };
  }

  const route = routes[0] as Record<string, unknown>;
  const durationSec = parseDurationSeconds(route.duration);
  const totalMin = Math.max(1, Math.round(durationSec / 60));
  const durationText = `${totalMin} min`;
  const distanceMeters = Math.round(Number(route.distanceMeters ?? 0));

  const legs: TransitEtaLeg[] = [];
  const rawLegs = Array.isArray(route.legs) ? route.legs : [];
  for (const legEntry of rawLegs) {
    const legObj = legEntry as Record<string, unknown>;
    const rawSteps = Array.isArray(legObj.steps) ? legObj.steps : [];
    for (const stepEntry of rawSteps) {
      const step = stepEntry as Record<string, unknown>;
      const stepDist = Math.round(Number(step.distanceMeters ?? 0));
      const stepDurSec = parseDurationSeconds(step.staticDuration);
      const stepDurMin = Math.max(1, Math.round(stepDurSec / 60));
      const td = step.transitDetails as Record<string, unknown> | undefined;

      if (td) {
        const line = (td.transitLine as Record<string, unknown> | undefined) ?? {};
        const vehicle = (line.vehicle as Record<string, unknown> | undefined) ?? {};
        const stopDetails =
          (td.stopDetails as Record<string, unknown> | undefined) ?? {};
        const depStop =
          (stopDetails.departureStop as Record<string, unknown> | undefined) ?? {};
        const arrStop =
          (stopDetails.arrivalStop as Record<string, unknown> | undefined) ?? {};

        const transitLeg: TransitEtaLeg = {
          mode: 'TRANSIT',
          durationMin: stepDurMin,
          distanceMeters: stepDist,
        };
        const lineShortName = (line.nameShort as string | undefined)?.trim();
        if (lineShortName) transitLeg.lineShortName = lineShortName;
        const lineName = (line.name as string | undefined)?.trim();
        if (lineName) transitLeg.lineName = lineName;
        const lineColorHex = (line.color as string | undefined)?.trim();
        if (lineColorHex) transitLeg.lineColorHex = lineColorHex;
        const vehicleType = (vehicle.type as string | undefined)?.trim();
        if (vehicleType) transitLeg.vehicleType = vehicleType;
        const headsign = (td.headsign as string | undefined)?.trim();
        if (headsign) transitLeg.headsign = headsign;
        const departureStop = (depStop.name as string | undefined)?.trim();
        if (departureStop) transitLeg.departureStop = departureStop;
        const arrivalStop = (arrStop.name as string | undefined)?.trim();
        if (arrivalStop) transitLeg.arrivalStop = arrivalStop;
        const departureTimeIso = (
          stopDetails.departureTime as string | undefined
        )?.trim();
        if (departureTimeIso) transitLeg.departureTimeIso = departureTimeIso;
        if (typeof td.stopCount === 'number' && Number.isFinite(td.stopCount)) {
          transitLeg.stopCount = td.stopCount;
        }
        legs.push(transitLeg);
      } else {
        const prev = legs[legs.length - 1];
        if (prev && prev.mode === 'WALK') {
          prev.durationMin += stepDurMin;
          prev.distanceMeters += stepDist;
        } else {
          legs.push({
            mode: 'WALK',
            durationMin: stepDurMin,
            distanceMeters: stepDist,
          });
        }
      }
    }
  }

  return {
    durationSec,
    durationText,
    distanceMeters,
    legs,
    cachedAtMs,
  };
}

/**
 * Resolves point-to-point TRANSIT ETA with a shared 2-minute cache so repeated
 * taps across nearby stops reuse the previous Routes API call.
 */
export async function fetchTransitEtaWithCache(params: {
  originLat: number;
  originLng: number;
  destLat: number;
  destLng: number;
  nowMs: number;
  cacheStore: EtaCacheStore;
  fetcher: () => Promise<Record<string, unknown>>;
}): Promise<TransitEtaResult> {
  const { originLat, originLng, destLat, destLng, nowMs, cacheStore, fetcher } =
    params;
  const key = buildEtaCacheKey(originLat, originLng, destLat, destLng);

  const cached = await cacheStore.get(key);
  if (cached && nowMs - cached.cachedAtMs < ETA_CACHE_TTL_MS) {
    return { ...cached, cached: true };
  }

  const rawJson = await fetcher();
  const parsed = parseRoutesApiResponse(rawJson, nowMs);
  await cacheStore.set(key, parsed);
  return { ...parsed, cached: false };
}

/**
 * Firebase Callable (`getTransitEta`): computes live point-to-point TRANSIT
 * duration & leg breakdown via Google Routes API with a 2-minute shared cache.
 */
export const getTransitEta = onCall(
  {
    region: 'us-central1',
    invoker: 'public',
    secrets: [googleRoutesApiKey],
    memory: '256MiB',
    timeoutSeconds: 20,
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError('unauthenticated', 'Sign-in required.');
    }

    const payload = (request.data ?? {}) as Record<string, unknown>;
    const originLat = Number(payload.originLat);
    const originLng = Number(payload.originLng);
    const destLat = Number(payload.destLat);
    const destLng = Number(payload.destLng);

    if (
      ![originLat, originLng, destLat, destLng].every((v) =>
        Number.isFinite(v),
      )
    ) {
      throw new HttpsError(
        'invalid-argument',
        'originLat, originLng, destLat, and destLng must be finite numbers.',
      );
    }

    const db = getDatabase();
    const cacheStore: EtaCacheStore = {
      async get(key) {
        const mem = memoryEtaCache.get(key);
        if (mem) return mem;
        const snap = await db.ref(`transitCache/eta/${key}`).get();
        const val = snap.val() as TransitEtaPayload | null;
        if (val) memoryEtaCache.set(key, val);
        return val;
      },
      async set(key, value) {
        const sanitized = JSON.parse(JSON.stringify(value)) as TransitEtaPayload;
        memoryEtaCache.set(key, sanitized);
        await db.ref(`transitCache/eta/${key}`).set(sanitized);
      },
    };

    const apiKey = googleRoutesApiKey.value().trim();

    return fetchTransitEtaWithCache({
      originLat,
      originLng,
      destLat,
      destLng,
      nowMs: Date.now(),
      cacheStore,
      fetcher: async () => {
        const res = await fetch(GOOGLE_ROUTES_ENDPOINT, {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            'X-Goog-Api-Key': apiKey,
            'X-Goog-FieldMask':
              'routes.duration,routes.distanceMeters,routes.legs.steps.distanceMeters,routes.legs.steps.staticDuration,routes.legs.steps.transitDetails',
          },
          body: JSON.stringify({
            origin: {
              location: {
                latLng: { latitude: originLat, longitude: originLng },
              },
            },
            destination: {
              location: {
                latLng: { latitude: destLat, longitude: destLng },
              },
            },
            travelMode: 'TRANSIT',
          }),
        });
        if (!res.ok) {
          const text = await res.text();
          throw new Error(`Google Routes API HTTP ${res.status}: ${text}`);
        }
        return (await res.json()) as Record<string, unknown>;
      },
    });
  },
);
