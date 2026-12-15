import { describe, expect, it } from 'vitest';
import {
  buildEtaCacheKey,
  fetchTransitEtaWithCache,
  parseRoutesApiResponse,
  type EtaCacheStore,
  type TransitEtaPayload,
} from './getTransitEta';
import {
  buildScheduledDeparturesForStops,
  computeAdaptiveTtlMs,
  filterActiveAlerts,
  filterAndMergeDepartures,
  type RawServiceAlert,
  type ScheduleBundle,
} from './getStopDepartures';

describe('getStopDepartures helpers', () => {
  it('strictly strips past departures and prefers RT over nearby static duplicates', () => {
    const nowEpochSec = 1_797_350_400; // exact reference epoch

    const result = filterAndMergeDepartures({
      nowEpochSec,
      limit: 10,
      rtDepartures: [
        {
          stopId: '10865',
          routeId: '6771',
          routeShortName: 'SeaBus',
          routeLongName: 'Lonsdale Quay / Waterfront',
          colorHex: '#746661',
          tier: 'rail_ferry',
          headsign: 'Waterfront',
          departureEpochSec: nowEpochSec - 120, // PAST -> must be stripped
          isRealtime: true,
        },
        {
          stopId: '10865',
          routeId: '6771',
          routeShortName: 'SeaBus',
          routeLongName: 'Lonsdale Quay / Waterfront',
          colorHex: '#746661',
          tier: 'rail_ferry',
          headsign: 'Waterfront',
          departureEpochSec: nowEpochSec + 240, // +4 min RT
          isRealtime: true,
        },
      ],
      scheduledDepartures: [
        {
          stopId: '10865',
          routeId: '6771',
          routeShortName: 'SeaBus',
          routeLongName: 'Lonsdale Quay / Waterfront',
          colorHex: '#746661',
          tier: 'rail_ferry',
          headsign: 'Waterfront',
          departureEpochSec: nowEpochSec - 60, // PAST -> must be stripped
          isRealtime: false,
        },
        {
          stopId: '10865',
          routeId: '6771',
          routeShortName: 'SeaBus',
          routeLongName: 'Lonsdale Quay / Waterfront',
          colorHex: '#746661',
          tier: 'rail_ferry',
          headsign: 'Waterfront',
          departureEpochSec: nowEpochSec + 210, // Duplicate within +/-180s -> skipped
          isRealtime: false,
        },
        {
          stopId: '10865',
          routeId: '6771',
          routeShortName: 'SeaBus',
          routeLongName: 'Lonsdale Quay / Waterfront',
          colorHex: '#746661',
          tier: 'rail_ferry',
          headsign: 'Waterfront',
          departureEpochSec: nowEpochSec + 900, // +15 min static -> kept
          isRealtime: false,
        },
      ],
    });

    expect(result.every((d) => d.departureEpochSec >= nowEpochSec)).toBe(true);
    expect(result).toHaveLength(2);
    expect(result[0].isRealtime).toBe(true);
    expect(result[0].minutesUntil).toBe(4);
    expect(result[1].isRealtime).toBe(false);
    expect(result[1].minutesUntil).toBe(15);
  });

  it('builds upcoming SkyTrain static departures in Pacific time without past trips', () => {
    // 2026-12-15 10:00:00 PST (Tue) -> epoch in UTC: 18:00:00Z
    const nowEpochSec = Math.floor(Date.UTC(2026, 11, 15, 18, 0, 0) / 1000);
    const bundle: ScheduleBundle = {
      regionId: 'lower_mainland_bc',
      routeMeta: {
        '30053': {
          shortName: 'Expo Line',
          longName: 'Waterfront - King George',
          tier: 'rail_ferry',
          colorHex: '#0033A0',
        },
      },
      stopSchedules: {
        '11302': [
          {
            r: '30053',
            h: 'King George',
            wk: [595, 600, 604, 608], // 09:55 (past), 10:00 (now), 10:04, 10:08
            sa: [],
            su: [],
          },
        ],
      },
    };

    const deps = buildScheduledDeparturesForStops(
      bundle,
      ['11302'],
      nowEpochSec,
    );
    expect(deps.map((d) => d.departureEpochSec - nowEpochSec)).toEqual([
      0,
      240,
      480,
    ]);
  });

  it('widens adaptive TTL and protects the 1,000 calls/day cap', () => {
    expect(computeAdaptiveTtlMs(10)).toBe(60_000);
    expect(computeAdaptiveTtlMs(500)).toBe(90_000);
    expect(computeAdaptiveTtlMs(750)).toBe(120_000);
    expect(computeAdaptiveTtlMs(950)).toBeNull();
  });

  it('filters active service alerts by matching stopIds/routeIds and active period', () => {
    const nowEpochSec = 1_797_350_400;
    const alerts: RawServiceAlert[] = [
      {
        id: 'expired',
        headerText: 'Old detour',
        descriptionText: 'Ended',
        activePeriods: [{ end: nowEpochSec - 10 }],
        stopIds: ['11588'],
        routeIds: [],
      },
      {
        id: 'active_route',
        headerText: 'R2 RapidBus Detour',
        descriptionText: 'Marine Dr single lane.',
        activePeriods: [{ start: nowEpochSec - 600, end: nowEpochSec + 600 }],
        stopIds: [],
        routeIds: ['38311'],
      },
    ];

    const filtered = filterActiveAlerts(
      alerts,
      ['11588'],
      ['38311'],
      nowEpochSec,
    );
    expect(filtered).toHaveLength(1);
    expect(filtered[0].id).toBe('active_route');
  });
});

describe('getTransitEta helpers', () => {
  it('hits 2-minute cache on repeat requests and refreshes after expiration', async () => {
    const storeMap = new Map<string, TransitEtaPayload>();
    const cacheStore: EtaCacheStore = {
      async get(k) {
        return storeMap.get(k) ?? null;
      },
      async set(k, v) {
        storeMap.set(k, v);
      },
    };

    let fetchCount = 0;
    const sampleResponse = {
      routes: [
        {
          duration: '1260s',
          distanceMeters: 4200,
          legs: [
            {
              steps: [
                { distanceMeters: 180, staticDuration: '120s' },
                {
                  distanceMeters: 3800,
                  staticDuration: '780s',
                  transitDetails: {
                    transitLine: {
                      nameShort: 'SeaBus',
                      name: 'Lonsdale Quay / Waterfront',
                      color: '#746661',
                      vehicle: { type: 'FERRY' },
                    },
                    stopDetails: {
                      departureStop: { name: 'Waterfront SeaBus Terminal' },
                      arrivalStop: { name: 'Lonsdale Quay SeaBus Terminal' },
                      departureTime: '2026-12-15T17:15:00Z',
                    },
                    headsign: 'Lonsdale Quay',
                    stopCount: 1,
                  },
                },
              ],
            },
          ],
        },
      ],
    };

    const fetcher = async () => {
      fetchCount += 1;
      return sampleResponse;
    };

    const first = await fetchTransitEtaWithCache({
      originLat: 49.2859,
      originLng: -123.1115,
      destLat: 49.31,
      destLng: -123.081,
      nowMs: 1_000_000,
      cacheStore,
      fetcher,
    });
    expect(first.cached).toBe(false);
    expect(first.durationText).toBe('21 min');
    expect(first.legs).toHaveLength(2);
    expect(first.legs[1].lineShortName).toBe('SeaBus');
    expect(fetchCount).toBe(1);

    // Repeat call within 2 minutes -> zero additional API fetches.
    const second = await fetchTransitEtaWithCache({
      originLat: 49.2859,
      originLng: -123.1115,
      destLat: 49.31,
      destLng: -123.081,
      nowMs: 1_000_000 + 60_000,
      cacheStore,
      fetcher,
    });
    expect(second.cached).toBe(true);
    expect(fetchCount).toBe(1);

    // After 2-minute TTL expires -> refreshes upstream.
    const third = await fetchTransitEtaWithCache({
      originLat: 49.2859,
      originLng: -123.1115,
      destLat: 49.31,
      destLng: -123.081,
      nowMs: 1_000_000 + 125_000,
      cacheStore,
      fetcher,
    });
    expect(third.cached).toBe(false);
    expect(fetchCount).toBe(2);
    expect(buildEtaCacheKey(49.2859, -123.1115, 49.31, -123.081)).toBe(
      '49_286_-123_112__49_310_-123_081',
    );
  });

  it('handles empty Routes API results gracefully', () => {
    const empty = parseRoutesApiResponse({ routes: [] });
    expect(empty.durationSec).toBe(0);
    expect(empty.durationText).toBe('No transit route found');
    expect(empty.legs).toEqual([]);
  });

  it('produces zero undefined values in parsed Routes API legs (RTDB safe)', () => {
    const parsed = parseRoutesApiResponse({
      routes: [
        {
          duration: '900s',
          distanceMeters: 2500,
          legs: [
            {
              steps: [
                {
                  distanceMeters: 2500,
                  staticDuration: '900s',
                  transitDetails: {
                    transitLine: { nameShort: 'R2' },
                    stopDetails: {
                      departureStop: { name: 'Phibbs Exchange' },
                    },
                  },
                },
              ],
            },
          ],
        },
      ],
    });

    const checkNoUndefined = (obj: unknown) => {
      if (Array.isArray(obj)) {
        for (const item of obj) checkNoUndefined(item);
      } else if (obj && typeof obj === 'object') {
        for (const [k, v] of Object.entries(obj)) {
          expect(v, `key "${k}" must not be undefined`).not.toBeUndefined();
          checkNoUndefined(v);
        }
      }
    };

    checkNoUndefined(parsed);
    expect(parsed.legs).toHaveLength(1);
    expect('lineColorHex' in parsed.legs[0]).toBe(false);
  });
});
