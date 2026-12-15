import { getDatabase } from 'firebase-admin/database';
import { getStorage } from 'firebase-admin/storage';
import { defineSecret } from 'firebase-functions/params';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import GtfsRealtimeBindings from 'gtfs-realtime-bindings';

const translinkApiKey = defineSecret('TRANSLINK_API_KEY');

const TRANSLINK_RT_URL = 'https://gtfsapi.translink.ca/v3/gtfsrealtime';
const TRANSLINK_ALERTS_URL = 'https://gtfsapi.translink.ca/v3/gtfsalerts';
const TRANSLINK_HEADERS = {
  'User-Agent': 'Mozilla/5.0 (compatible; HideAndSeek/1.0)',
  Accept: 'application/x-protobuf,*/*',
};

const ALERTS_TTL_MS = 5 * 60 * 1000;
const SCHEDULE_HORIZON_SEC = 2 * 60 * 60;

export interface ScheduleRouteMeta {
  shortName: string;
  longName: string;
  tier: string;
  colorHex: string;
  dirHeadsigns?: Record<string, string>;
}

export interface StopScheduleEntry {
  r: string;
  h: string;
  wk: number[];
  sa: number[];
  su: number[];
}

export interface ScheduleBundle {
  regionId: string;
  timezone?: string;
  routeMeta: Record<string, ScheduleRouteMeta>;
  stopSchedules: Record<string, StopScheduleEntry[]>;
}

export interface DepartureCandidate {
  stopId: string;
  routeId: string;
  routeShortName: string;
  routeLongName: string;
  colorHex: string;
  tier: string;
  headsign: string;
  departureEpochSec: number;
  isRealtime: boolean;
  delaySeconds?: number;
}

export interface StopDepartureItem extends DepartureCandidate {
  minutesUntil: number;
}

export interface RawServiceAlert {
  id: string;
  headerText: string;
  descriptionText: string;
  effect?: string;
  cause?: string;
  activePeriods: Array<{ start?: number; end?: number }>;
  stopIds: string[];
  routeIds: string[];
}

export interface TransitAlertItem {
  id: string;
  headerText: string;
  descriptionText: string;
  effect?: string;
  cause?: string;
}

interface TransitCacheMeta {
  tripUpdatesFetchedAtMs?: number;
  alertsFetchedAtMs?: number;
  dailyDate?: string;
  dailyCalls?: number;
}

type DayBucket = 'wk' | 'sa' | 'su';

// Warm-instance in-memory caches to minimize storage/network reads.
const scheduleMemoryCache = new Map<string, ScheduleBundle>();
let rtFeedMemoryCache: {
  regionId: string;
  fetchedAtMs: number;
  rawBytes: Uint8Array;
} | null = null;
let alertsMemoryCache: {
  regionId: string;
  fetchedAtMs: number;
  alerts: RawServiceAlert[];
} | null = null;

/**
 * Adaptive polling TTL keeping total TransLink API usage safely below
 * the 1,000 requests/day ceiling. Returns `null` at >= 950 daily calls
 * so callers automatically fall back to cached RT / GTFS Static schedules.
 */
export function computeAdaptiveTtlMs(dailyCalls: number): number | null {
  if (dailyCalls >= 950) return null;
  if (dailyCalls >= 750) return 120_000;
  if (dailyCalls >= 500) return 90_000;
  return 60_000;
}

function getPacificTimeParts(epochSec: number): {
  dateStr: string;
  bucket: DayBucket;
  yesterdayBucket: DayBucket;
  tomorrowBucket: DayBucket;
  localMin: number;
  localSec: number;
} {
  const date = new Date(epochSec * 1000);
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone: 'America/Vancouver',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    weekday: 'short',
    hour: '2-digit',
    minute: '2-digit',
    second: '2-digit',
    hour12: false,
  }).formatToParts(date);

  const byType = new Map(parts.map((p) => [p.type, p.value]));
  const year = byType.get('year') ?? '1970';
  const month = byType.get('month') ?? '01';
  const day = byType.get('day') ?? '01';
  const weekday = byType.get('weekday') ?? 'Mon';
  let hour = Number(byType.get('hour') ?? '0');
  if (hour === 24) hour = 0;
  const minute = Number(byType.get('minute') ?? '0');
  const second = Number(byType.get('second') ?? '0');

  const dayToBucket = (wd: string): DayBucket => {
    if (wd === 'Sat') return 'sa';
    if (wd === 'Sun') return 'su';
    return 'wk';
  };

  const weekdayOrder = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  const idx = Math.max(0, weekdayOrder.indexOf(weekday));
  const yesterdayWd = weekdayOrder[(idx + 6) % 7];
  const tomorrowWd = weekdayOrder[(idx + 1) % 7];

  return {
    dateStr: `${year}-${month}-${day}`,
    bucket: dayToBucket(weekday),
    yesterdayBucket: dayToBucket(yesterdayWd),
    tomorrowBucket: dayToBucket(tomorrowWd),
    localMin: hour * 60 + minute,
    localSec: second,
  };
}

/**
 * Generates strictly future scheduled upcoming departures from the compact
 * GTFS Static schedule bundle (used for SkyTrain/WCE & RT gap fill).
 */
export function buildScheduledDeparturesForStops(
  bundle: ScheduleBundle,
  stopIds: string[],
  nowEpochSec: number,
  horizonSec = SCHEDULE_HORIZON_SEC,
): DepartureCandidate[] {
  const {
    bucket,
    yesterdayBucket,
    tomorrowBucket,
    localMin,
    localSec,
  } = getPacificTimeParts(nowEpochSec);
  const horizonMin = Math.ceil(horizonSec / 60);
  const results: DepartureCandidate[] = [];

  for (const stopId of stopIds) {
    const entries = bundle.stopSchedules[stopId];
    if (!entries || entries.length === 0) continue;

    for (const entry of entries) {
      const meta = bundle.routeMeta[entry.r];
      if (!meta) continue;

      const emitIfInWindow = (depOffsetSec: number) => {
        const depEpoch = Math.round(nowEpochSec + depOffsetSec);
        if (depEpoch < nowEpochSec || depEpoch > nowEpochSec + horizonSec) {
          return;
        }
        results.push({
          stopId,
          routeId: entry.r,
          routeShortName: meta.shortName || entry.r,
          routeLongName: meta.longName || '',
          colorHex: meta.colorHex || '#1E2B3A',
          tier: meta.tier || 'ftn_bus',
          headsign: entry.h || meta.longName || meta.shortName,
          departureEpochSec: depEpoch,
          isRealtime: false,
        });
      };

      // Today's service window.
      for (const schedMin of entry[bucket] ?? []) {
        if (schedMin >= localMin && schedMin <= localMin + horizonMin + 2) {
          emitIfInWindow((schedMin - localMin) * 60 - localSec);
        }
      }

      // Early morning post-midnight carry-over from yesterday's >= 24:00 trips.
      if (localMin < 240) {
        for (const schedMin of entry[yesterdayBucket] ?? []) {
          if (schedMin < 1440) continue;
          const shifted = schedMin - 1440;
          if (shifted >= localMin && shifted <= localMin + horizonMin + 2) {
            emitIfInWindow((shifted - localMin) * 60 - localSec);
          }
        }
      }

      // Late-night wrap-around into tomorrow's early trips.
      if (localMin + horizonMin >= 1440) {
        for (const schedMin of entry[tomorrowBucket] ?? []) {
          const shifted = schedMin + 1440;
          if (shifted >= localMin && shifted <= localMin + horizonMin + 2) {
            emitIfInWindow((shifted - localMin) * 60 - localSec);
          }
        }
      }
    }
  }

  return results;
}

/**
 * Merges RT & Static departures while enforcing the hard rule:
 * past departures (`departureEpochSec < nowEpochSec`) are NEVER returned.
 */
export function filterAndMergeDepartures(params: {
  rtDepartures: DepartureCandidate[];
  scheduledDepartures: DepartureCandidate[];
  nowEpochSec: number;
  limit: number;
}): StopDepartureItem[] {
  const { rtDepartures, scheduledDepartures, nowEpochSec, limit } = params;
  const futureRt = rtDepartures.filter(
    (d) => Number.isFinite(d.departureEpochSec) && d.departureEpochSec >= nowEpochSec,
  );
  const futureSched = scheduledDepartures.filter(
    (d) => Number.isFinite(d.departureEpochSec) && d.departureEpochSec >= nowEpochSec,
  );

  const normalizeHeadsign = (value: string) => value.trim().toLowerCase();

  const merged: DepartureCandidate[] = [...futureRt];
  for (const sched of futureSched) {
    const schedHead = normalizeHeadsign(sched.headsign);
    const hasNearbyRtMatch = futureRt.some((rt) => {
      if (rt.routeId !== sched.routeId) return false;
      if (Math.abs(rt.departureEpochSec - sched.departureEpochSec) > 180) {
        return false;
      }
      const rtHead = normalizeHeadsign(rt.headsign);
      return !rtHead || !schedHead || rtHead === schedHead;
    });
    if (!hasNearbyRtMatch) {
      merged.push(sched);
    }
  }

  // Deduplicate identical (routeId, headsign, departureEpochSec) entries.
  const seen = new Set<string>();
  const deduped: StopDepartureItem[] = [];
  merged.sort((a, b) => a.departureEpochSec - b.departureEpochSec);

  for (const item of merged) {
    const key = `${item.routeId}|${normalizeHeadsign(item.headsign)}|${item.departureEpochSec}`;
    if (seen.has(key)) continue;
    seen.add(key);
    deduped.push({
      ...item,
      minutesUntil: Math.max(
        0,
        Math.round((item.departureEpochSec - nowEpochSec) / 60),
      ),
    });
    if (deduped.length >= limit) break;
  }

  return deduped;
}

/** Filters active GTFS-RT service alerts relevant to a hub's stops or routes. */
export function filterActiveAlerts(
  alerts: RawServiceAlert[],
  stopIds: string[],
  routeIds: string[],
  nowEpochSec: number,
): TransitAlertItem[] {
  const stopSet = new Set(stopIds);
  const routeSet = new Set(routeIds);
  const results: TransitAlertItem[] = [];

  for (const alert of alerts) {
    const matchesEntity =
      alert.stopIds.some((id) => stopSet.has(id)) ||
      alert.routeIds.some((id) => routeSet.has(id));
    if (!matchesEntity) continue;

    if (alert.activePeriods.length > 0) {
      const isCurrentlyActive = alert.activePeriods.some((period) => {
        const startsOk =
          period.start === undefined || period.start <= nowEpochSec + 3600;
        const endsOk = period.end === undefined || period.end >= nowEpochSec;
        return startsOk && endsOk;
      });
      if (!isCurrentlyActive) continue;
    }

    if (!alert.headerText && !alert.descriptionText) continue;
    results.push({
      id: alert.id,
      headerText: alert.headerText,
      descriptionText: alert.descriptionText,
      effect: alert.effect,
      cause: alert.cause,
    });
  }

  return results;
}

function toNumEpoch(val: unknown): number | undefined {
  if (typeof val === 'number' && Number.isFinite(val)) return val;
  if (val && typeof val === 'object' && 'toNumber' in val) {
    const num = (val as { toNumber: () => number }).toNumber();
    return Number.isFinite(num) ? num : undefined;
  }
  const parsed = Number(val);
  return Number.isFinite(parsed) && parsed > 0 ? parsed : undefined;
}

function extractTranslatedText(
  translated:
    | { translation?: Array<{ text?: string | null; language?: string | null }> | null }
    | null
    | undefined,
): string {
  const list = translated?.translation ?? [];
  if (!list.length) return '';
  const en = list.find((t) => !t.language || t.language.startsWith('en'));
  return (en?.text ?? list[0]?.text ?? '').trim();
}

function decodeTripUpdatesForStops(
  rawBytes: Uint8Array,
  stopIds: string[],
  routeMeta: Record<string, ScheduleRouteMeta>,
  nowEpochSec: number,
): DepartureCandidate[] {
  const feed = GtfsRealtimeBindings.transit_realtime.FeedMessage.decode(rawBytes);
  const stopSet = new Set(stopIds);
  const out: DepartureCandidate[] = [];

  for (const entity of feed.entity ?? []) {
    const tu = entity.tripUpdate;
    if (!tu || !tu.stopTimeUpdate?.length) continue;

    const routeId = (tu.trip?.routeId ?? '').trim();
    const meta = routeMeta[routeId];
    const dirId =
      tu.trip?.directionId !== undefined && tu.trip?.directionId !== null
        ? String(tu.trip.directionId)
        : undefined;
    const headsign =
      (dirId && meta?.dirHeadsigns?.[dirId]) ||
      meta?.longName ||
      meta?.shortName ||
      'Scheduled Trip';

    for (const stu of tu.stopTimeUpdate) {
      const sid = (stu.stopId ?? '').trim();
      if (!sid || !stopSet.has(sid)) continue;
      const depTime =
        toNumEpoch(stu.departure?.time) ?? toNumEpoch(stu.arrival?.time);
      if (!depTime || depTime < nowEpochSec) continue;

      const delay =
        typeof stu.departure?.delay === 'number'
          ? stu.departure.delay
          : typeof stu.arrival?.delay === 'number'
            ? stu.arrival.delay
            : undefined;

      out.push({
        stopId: sid,
        routeId,
        routeShortName: meta?.shortName || routeId || 'Bus',
        routeLongName: meta?.longName || '',
        colorHex: meta?.colorHex || '#1E2B3A',
        tier: meta?.tier || 'ftn_bus',
        headsign,
        departureEpochSec: depTime,
        isRealtime: true,
        delaySeconds: delay,
      });
    }
  }

  return out;
}

function decodeServiceAlertsFeed(rawBytes: Uint8Array): RawServiceAlert[] {
  const feed = GtfsRealtimeBindings.transit_realtime.FeedMessage.decode(rawBytes);
  const alerts: RawServiceAlert[] = [];

  for (const entity of feed.entity ?? []) {
    const alert = entity.alert;
    if (!alert) continue;
    const stopIds = new Set<string>();
    const routeIds = new Set<string>();
    for (const ie of alert.informedEntity ?? []) {
      if (ie.stopId) stopIds.add(ie.stopId.trim());
      if (ie.routeId) routeIds.add(ie.routeId.trim());
    }
    if (stopIds.size === 0 && routeIds.size === 0) continue;

    const activePeriods = (alert.activePeriod ?? []).map((p) => ({
      start: toNumEpoch(p.start),
      end: toNumEpoch(p.end),
    }));

    alerts.push({
      id: entity.id || `alert_${alerts.length}`,
      headerText: extractTranslatedText(alert.headerText),
      descriptionText: extractTranslatedText(alert.descriptionText),
      effect: alert.effect ? String(alert.effect) : undefined,
      cause: alert.cause ? String(alert.cause) : undefined,
      activePeriods,
      stopIds: [...stopIds],
      routeIds: [...routeIds],
    });
  }

  return alerts;
}

async function loadScheduleBundle(regionId: string): Promise<ScheduleBundle> {
  const cached = scheduleMemoryCache.get(regionId);
  if (cached) return cached;

  const bucket = getStorage().bucket();
  const [bytes] = await bucket
    .file(`regions/${regionId}/gtfs_schedules.json`)
    .download();
  const parsed = JSON.parse(bytes.toString('utf-8')) as ScheduleBundle;
  scheduleMemoryCache.set(regionId, parsed);
  return parsed;
}

async function fetchTranslinkFeed(
  url: string,
  apiKey: string,
): Promise<Uint8Array> {
  const res = await fetch(`${url}?apikey=${encodeURIComponent(apiKey)}`, {
    headers: TRANSLINK_HEADERS,
  });
  if (!res.ok) {
    throw new Error(`TransLink feed HTTP ${res.status} for ${url}`);
  }
  const buf = await res.arrayBuffer();
  return new Uint8Array(buf);
}

/**
 * Firebase Callable (`getStopDepartures`): returns strictly future upcoming
 * departures (TransLink GTFS-RT + GTFS Static schedule fallback) and active
 * service alerts for a station or bus stop hub.
 */
export const getStopDepartures = onCall(
  {
    region: 'us-central1',
    invoker: 'public',
    secrets: [translinkApiKey],
    memory: '512MiB',
    timeoutSeconds: 30,
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError('unauthenticated', 'Sign-in required.');
    }

    const payload = (request.data ?? {}) as Record<string, unknown>;
    const rawStopIds = Array.isArray(payload.stopIds) ? payload.stopIds : [];
    const stopIds = rawStopIds
      .map((s) => String(s ?? '').trim())
      .filter((s) => s.length > 0)
      .slice(0, 40);

    if (stopIds.length === 0) {
      throw new HttpsError('invalid-argument', 'stopIds must be non-empty.');
    }

    const routeIds = Array.isArray(payload.routeIds)
      ? payload.routeIds.map((r) => String(r ?? '').trim()).filter(Boolean)
      : [];
    const regionId =
      typeof payload.regionId === 'string' && payload.regionId.trim()
        ? payload.regionId.trim()
        : 'lower_mainland_bc';
    const rawLimit = Number(payload.limit ?? 12);
    const limit = Number.isFinite(rawLimit)
      ? Math.min(25, Math.max(1, Math.round(rawLimit)))
      : 12;

    const nowMs = Date.now();
    const nowEpochSec = Math.floor(nowMs / 1000);
    const { dateStr } = getPacificTimeParts(nowEpochSec);

    const scheduleBundle = await loadScheduleBundle(regionId);
    const db = getDatabase();
    const metaRef = db.ref(`transitCache/${regionId}/meta`);
    const alertsRef = db.ref(`transitCache/${regionId}/alerts`);
    const metaSnap = await metaRef.get();
    const meta = (metaSnap.val() as TransitCacheMeta | null) ?? {};

    let dailyCalls = meta.dailyDate === dateStr ? Number(meta.dailyCalls ?? 0) : 0;
    const ttlMs = computeAdaptiveTtlMs(dailyCalls);
    const apiKey = translinkApiKey.value().trim();

    let rawRtBytes: Uint8Array | null = null;
    let fromCache = true;
    const tripAgeMs = nowMs - Number(meta.tripUpdatesFetchedAtMs ?? 0);

    if (
      rtFeedMemoryCache &&
      rtFeedMemoryCache.regionId === regionId &&
      ttlMs !== null &&
      nowMs - rtFeedMemoryCache.fetchedAtMs < ttlMs
    ) {
      rawRtBytes = rtFeedMemoryCache.rawBytes;
    } else if (ttlMs === null || tripAgeMs < ttlMs) {
      // Try shared Storage protobuf cache before calling TransLink.
      try {
        const [cachedBuf] = await getStorage()
          .bucket()
          .file(`transitCache/${regionId}/gtfsrealtime.pb`)
          .download();
        rawRtBytes = new Uint8Array(cachedBuf);
        rtFeedMemoryCache = {
          regionId,
          fetchedAtMs: Number(meta.tripUpdatesFetchedAtMs ?? nowMs),
          rawBytes: rawRtBytes,
        };
      } catch {
        rawRtBytes = null;
      }
    }

    const updatedMeta: TransitCacheMeta = {
      dailyDate: dateStr,
      dailyCalls,
      tripUpdatesFetchedAtMs: meta.tripUpdatesFetchedAtMs ?? 0,
      alertsFetchedAtMs: meta.alertsFetchedAtMs ?? 0,
    };
    let metaDirty = meta.dailyDate !== dateStr;

    if (!rawRtBytes && ttlMs !== null && apiKey) {
      try {
        rawRtBytes = await fetchTranslinkFeed(TRANSLINK_RT_URL, apiKey);
        fromCache = false;
        rtFeedMemoryCache = {
          regionId,
          fetchedAtMs: nowMs,
          rawBytes: rawRtBytes,
        };
        dailyCalls += 1;
        updatedMeta.dailyCalls = dailyCalls;
        updatedMeta.tripUpdatesFetchedAtMs = nowMs;
        metaDirty = true;
        await getStorage()
          .bucket()
          .file(`transitCache/${regionId}/gtfsrealtime.pb`)
          .save(Buffer.from(rawRtBytes), {
            contentType: 'application/x-protobuf',
          });
      } catch (err) {
        console.warn('GTFS-RT trip updates fetch failed; falling back to cache/static:', err);
      }
    }

    // Load or refresh service alerts (5-minute TTL).
    let rawAlerts: RawServiceAlert[] = [];
    const alertsAgeMs = nowMs - Number(meta.alertsFetchedAtMs ?? 0);
    if (
      alertsMemoryCache &&
      alertsMemoryCache.regionId === regionId &&
      nowMs - alertsMemoryCache.fetchedAtMs < ALERTS_TTL_MS
    ) {
      rawAlerts = alertsMemoryCache.alerts;
    } else if (alertsAgeMs < ALERTS_TTL_MS || ttlMs === null) {
      const snap = await alertsRef.get();
      if (Array.isArray(snap.val())) {
        rawAlerts = snap.val() as RawServiceAlert[];
        alertsMemoryCache = {
          regionId,
          fetchedAtMs: Number(meta.alertsFetchedAtMs ?? nowMs),
          alerts: rawAlerts,
        };
      }
    } else if (apiKey) {
      try {
        const alertBytes = await fetchTranslinkFeed(TRANSLINK_ALERTS_URL, apiKey);
        rawAlerts = decodeServiceAlertsFeed(alertBytes);
        alertsMemoryCache = {
          regionId,
          fetchedAtMs: nowMs,
          alerts: rawAlerts,
        };
        dailyCalls += 1;
        updatedMeta.dailyCalls = dailyCalls;
        updatedMeta.alertsFetchedAtMs = nowMs;
        metaDirty = true;
        await alertsRef.set(JSON.parse(JSON.stringify(rawAlerts)));
      } catch (err) {
        console.warn('GTFS-RT alerts fetch failed; serving cached alerts if any:', err);
        const snap = await alertsRef.get();
        if (Array.isArray(snap.val())) {
          rawAlerts = snap.val() as RawServiceAlert[];
        }
      }
    }

    if (metaDirty) {
      await metaRef.set(JSON.parse(JSON.stringify(updatedMeta)));
    }

    const rtDepartures = rawRtBytes
      ? decodeTripUpdatesForStops(
          rawRtBytes,
          stopIds,
          scheduleBundle.routeMeta,
          nowEpochSec,
        )
      : [];
    const scheduledDepartures = buildScheduledDeparturesForStops(
      scheduleBundle,
      stopIds,
      nowEpochSec,
    );

    const departures = filterAndMergeDepartures({
      rtDepartures,
      scheduledDepartures,
      nowEpochSec,
      limit,
    });
    const alerts = filterActiveAlerts(rawAlerts, stopIds, routeIds, nowEpochSec);

    return {
      regionId,
      fetchedAtEpochSec: nowEpochSec,
      fromCache,
      dailyApiCalls: dailyCalls,
      departures,
      alerts,
    };
  },
);
