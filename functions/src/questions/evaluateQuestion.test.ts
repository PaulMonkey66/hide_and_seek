import { describe, expect, it } from 'vitest';
import type { HiderPrivateStateWire } from '../game/roundLogic';
import {
  computeAutoSendSchedule,
  evaluateQuestionData,
  resolveAutoEvalLifecycle,
  resolveEffectiveAnswerMode,
  type EvalRegionDataWire,
  type GtfsHubWire,
} from './evaluateQuestion';

const NOW_MS = 1_765_000_000_000;

// Real Metro Vancouver geographic fixtures
const WATERFRONT = { lat: 49.2858, lng: -123.1117 };
const COMMERCIAL_BROADWAY = { lat: 49.2625, lng: -123.0692 };
const BRIDGEPORT_LULU = { lat: 49.1955, lng: -123.1261 };
const WHITE_ROCK_SOUTH = { lat: 49.0253, lng: -122.8035 };
const GROUSE_MTN_AREA = { lat: 49.3709, lng: -123.0995 };

const METRO_VAN_REGION: EvalRegionDataWire = {
  regionId: 'lower_mainland_bc',
  name: 'Lower Mainland, BC',
  elevationGrid: {
    minLat: 49.0,
    maxLat: 49.45,
    minLng: -123.35,
    maxLng: -122.4,
    rows: 2,
    cols: 2,
    // SW (coast near Richmond/Delta ~2m), SE (20m), NW (North Shore mountains 800m), NE (400m)
    valuesM: [2, 20, 800, 400],
  },
  municipalities: [
    {
      id: 'muni_van',
      name: 'Vancouver',
      adminLevel: 8,
      center: { lat: 49.25, lng: -123.12 },
      rings: [
        {
          pts: [
            49.20, -123.22,
            49.20, -123.02,
            49.30, -123.02,
            49.30, -123.22,
          ],
        },
      ],
    },
    {
      id: 'muni_richmond',
      name: 'Richmond',
      adminLevel: 8,
      center: { lat: 49.17, lng: -123.14 },
      rings: [
        {
          pts: [
            49.10, -123.22,
            49.10, -123.02,
            49.20, -123.02,
            49.20, -123.22,
          ],
        },
      ],
    },
  ],
  neighborhoods: [
    {
      id: 'nb_downtown',
      name: 'Downtown Vancouver',
      adminLevel: 10,
      center: WATERFRONT,
      rings: [
        {
          pts: [
            49.27, -123.14,
            49.27, -123.09,
            49.295, -123.09,
            49.295, -123.14,
          ],
        },
      ],
    },
  ],
  landmasses: [
    {
      id: 'lm_lulu_island',
      name: 'Lulu Island',
      isMainlandFallback: false,
      center: BRIDGEPORT_LULU,
      rings: [
        {
          pts: [
            49.12, -123.20,
            49.12, -123.02,
            49.205, -123.02,
            49.205, -123.20,
          ],
        },
      ],
    },
    {
      id: 'lm_mainland',
      name: 'Mainland',
      isMainlandFallback: true,
      center: WATERFRONT,
      rings: [],
    },
  ],
  defaultPois: [
    {
      id: 'yvr',
      category: 'commercial_airport',
      name: 'Vancouver International Airport (YVR)',
      lat: 49.1967,
      lng: -123.1815,
    },
    {
      id: 'yxx',
      category: 'commercial_airport',
      name: 'Abbotsford International Airport (YXX)',
      lat: 49.0253,
      lng: -122.3608,
    },
    {
      id: 'mus_polygon',
      category: 'museum',
      name: 'The Polygon Gallery',
      lat: 49.3099,
      lng: -123.0819,
    },
    {
      id: 'mus_moa',
      category: 'museum',
      name: 'Museum of Anthropology',
      lat: 49.2695,
      lng: -123.2594,
    },
    {
      id: 'mus_vpl_van',
      category: 'museum',
      name: 'Vancouver Art Gallery',
      lat: 49.2829,
      lng: -123.1205,
    },
    {
      id: 'hos_vgh',
      category: 'hospital',
      name: 'Vancouver General Hospital',
      lat: 49.2611,
      lng: -123.1243,
    },
  ],
};

const GTFS_HUBS: GtfsHubWire[] = [
  {
    hubId: 'hub_waterfront',
    name: 'Waterfront Station',
    nameLength: 18,
    lat: WATERFRONT.lat,
    lng: WATERFRONT.lng,
    routeIds: ['EXPO', 'CANADA'],
    routeShortNames: ['Expo Line', 'Canada Line'],
    tiers: ['rail_ferry'],
    primaryTier: 'rail_ferry',
  },
  {
    hubId: 'hub_commercial',
    name: 'Commercial-Broadway',
    nameLength: 19,
    lat: COMMERCIAL_BROADWAY.lat,
    lng: COMMERCIAL_BROADWAY.lng,
    routeIds: ['EXPO', 'MILLENNIUM'],
    routeShortNames: ['Expo Line', 'Millennium Line', '99 B-Line'],
    tiers: ['rail_ferry', 'rapidbus'],
    primaryTier: 'rail_ferry',
  },
  {
    hubId: 'hub_bridgeport',
    name: 'Bridgeport Station',
    nameLength: 18,
    lat: BRIDGEPORT_LULU.lat,
    lng: BRIDGEPORT_LULU.lng,
    routeIds: ['CANADA'],
    routeShortNames: ['Canada Line'],
    tiers: ['rail_ferry'],
    primaryTier: 'rail_ferry',
  },
];

const BASE_PRIVATE_STATE: HiderPrivateStateWire = {
  hiderUid: 'hider_1',
  chosenStationId: 'hub_commercial',
  chosenStationName: 'Commercial-Broadway',
  zoneCenterLat: COMMERCIAL_BROADWAY.lat,
  zoneCenterLng: COMMERCIAL_BROADWAY.lng,
  zoneRadiusMeters: 500,
  updatedAtEpochMs: NOW_MS,
};

describe('Step 15 Question Auto-Evaluation Engine', () => {
  it('resolves answering modes with Photos permanently locked Manual', () => {
    expect(
      resolveEffectiveAnswerMode({
        policy: {
          defaultMode: 'auto_send',
          autoSendGraceSec: 45,
          categoryOverrides: { radar: 'manual', photo: 'manual' },
        },
        category: 'photos',
      }),
    ).toBe('manual');

    expect(
      resolveEffectiveAnswerMode({
        policy: {
          defaultMode: 'auto_send',
          autoSendGraceSec: 45,
          categoryOverrides: { radar: 'manual', photo: 'manual' },
        },
        category: 'radar',
      }),
    ).toBe('manual');

    expect(
      resolveEffectiveAnswerMode({
        policy: {
          defaultMode: 'ask_each',
          autoSendGraceSec: 45,
          categoryOverrides: { photo: 'manual' },
        },
        category: 'measuring',
      }),
    ).toBe('ask_each');
  });

  it('schedules 45s auto-send and extends Hold (4:55) safely before 5:00 deadline', () => {
    const dueAt = NOW_MS + 300_000;
    expect(
      computeAutoSendSchedule({
        nowMs: NOW_MS,
        dueAtEpochMs: dueAt,
        graceSec: 45,
        isHeldByHider: false,
      }),
    ).toBe(NOW_MS + 45_000);

    expect(
      computeAutoSendSchedule({
        nowMs: NOW_MS + 20_000,
        dueAtEpochMs: dueAt,
        graceSec: 45,
        isHeldByHider: true,
      }),
    ).toBe(dueAt - 5000);
  });

  it('auto-downgrades Auto-Send when Curse of the Trickster charges remain', () => {
    const guarded = resolveAutoEvalLifecycle({
      effectiveMode: 'auto_send',
      confidence: 'exact',
      tricksterChargesRemaining: 1,
      nowMs: NOW_MS,
      dueAtEpochMs: NOW_MS + 300_000,
      graceSec: 45,
    });
    expect(guarded.status).toBe('trickster_paused');
    expect(guarded.tricksterGuarded).toBe(true);
    expect(guarded.autoSendAtEpochMs).toBeUndefined();

    const normal = resolveAutoEvalLifecycle({
      effectiveMode: 'auto_send',
      confidence: 'exact',
      tricksterChargesRemaining: 0,
      nowMs: NOW_MS,
      dueAtEpochMs: NOW_MS + 300_000,
      graceSec: 45,
    });
    expect(normal.status).toBe('pending_reaction');
    expect(normal.tricksterGuarded).toBe(false);
    expect(normal.autoSendAtEpochMs).toBe(NOW_MS + 45_000);
  });

  it('evaluates Radar with official Metric whole numbers vs Imperial cutoffs & custom unit', async () => {
    // Distance from Seeker (49.2625, -123.0692) to Hider ~450m north (~49.2665, -123.0692)
    const hiderNear = { lat: 49.2665, lng: -123.0692 }; // ~445m
    const metric500 = await evaluateQuestionData({
      questionDefId: 'radar_01_500_m',
      category: 'radar',
      unitSystem: 'metric',
      seekerInput: { seekerLat: COMMERCIAL_BROADWAY.lat, seekerLng: COMMERCIAL_BROADWAY.lng },
      hiderLocation: hiderNear,
      privateState: BASE_PRIVATE_STATE,
      regionData: METRO_VAN_REGION,
      nowMs: NOW_MS,
    });
    expect(metric500.calculatedAnswer).toBe('Yes');

    const imperialQuarterMi = await evaluateQuestionData({
      questionDefId: 'radar_01_500_m',
      category: 'radar',
      unitSystem: 'imperial',
      seekerInput: { seekerLat: COMMERCIAL_BROADWAY.lat, seekerLng: COMMERCIAL_BROADWAY.lng },
      hiderLocation: hiderNear,
      privateState: BASE_PRIVATE_STATE,
      regionData: METRO_VAN_REGION,
      nowMs: NOW_MS,
    });
    expect(imperialQuarterMi.calculatedAnswer).toBe('No'); // 445m > 402m (0.25 mi)

    const customMi = await evaluateQuestionData({
      questionDefId: 'radar_10_choose_custom',
      category: 'radar',
      unitSystem: 'imperial',
      seekerInput: {
        seekerLat: WATERFRONT.lat,
        seekerLng: WATERFRONT.lng,
        customDistanceValue: 5,
        customDistanceUnit: 'mi',
      },
      hiderLocation: COMMERCIAL_BROADWAY,
      privateState: BASE_PRIVATE_STATE,
      regionData: METRO_VAN_REGION,
      nowMs: NOW_MS,
    });
    expect(customMi.calculatedAnswer).toBe('Yes');
    expect(customMi.targetGeometry.type).toBe('radar_circle');
  });

  it('evaluates Thermometer and flips answer when Hider moves during Hold (4:55)', async () => {
    const start = WATERFRONT;
    const end = { lat: 49.275, lng: -123.07 }; // ~1.4 km north of Commercial-Broadway
    const hiderBeforeMove = { lat: 49.288, lng: -123.11 }; // Right near Waterfront start!
    const before = await evaluateQuestionData({
      questionDefId: 'thermometer_01_1_km',
      category: 'thermometer',
      unitSystem: 'metric',
      seekerInput: {
        thermometerStartLat: start.lat,
        thermometerStartLng: start.lng,
        thermometerEndLat: end.lat,
        thermometerEndLng: end.lng,
      },
      hiderLocation: hiderBeforeMove,
      privateState: BASE_PRIVATE_STATE,
      regionData: METRO_VAN_REGION,
      nowMs: NOW_MS,
    });
    expect(before.calculatedAnswer).toBe('Colder');

    const hiderAfterWalk = { lat: 49.274, lng: -123.07 }; // Walked right to End pin!
    const after = await evaluateQuestionData({
      questionDefId: 'thermometer_01_1_km',
      category: 'thermometer',
      unitSystem: 'metric',
      seekerInput: {
        thermometerStartLat: start.lat,
        thermometerStartLng: start.lng,
        thermometerEndLat: end.lat,
        thermometerEndLng: end.lng,
      },
      hiderLocation: hiderAfterWalk,
      privateState: BASE_PRIVATE_STATE,
      regionData: METRO_VAN_REGION,
      nowMs: NOW_MS,
    });
    expect(after.calculatedAnswer).toBe('Hotter');
  });

  it('evaluates Matching: Commercial Airport, Landmass, Municipality, Neighborhood Null, Station Name Length, Transit Line & Street fallback', async () => {
    const airportSame = await evaluateQuestionData({
      questionDefId: 'matching_01_commercial_airport',
      category: 'matching',
      unitSystem: 'metric',
      seekerInput: { seekerLat: WATERFRONT.lat, seekerLng: WATERFRONT.lng },
      hiderLocation: COMMERCIAL_BROADWAY,
      privateState: BASE_PRIVATE_STATE,
      regionData: METRO_VAN_REGION,
      nowMs: NOW_MS,
    });
    expect(airportSame.calculatedAnswer).toBe('Yes');

    const landmassDiff = await evaluateQuestionData({
      questionDefId: 'matching_10_landmass',
      category: 'matching',
      unitSystem: 'metric',
      seekerInput: { seekerLat: BRIDGEPORT_LULU.lat, seekerLng: BRIDGEPORT_LULU.lng },
      hiderLocation: COMMERCIAL_BROADWAY,
      privateState: BASE_PRIVATE_STATE,
      regionData: METRO_VAN_REGION,
      nowMs: NOW_MS,
    });
    expect(landmassDiff.calculatedAnswer).toBe('No');

    const muniDiff = await evaluateQuestionData({
      questionDefId: 'matching_07_3rd_admin_division',
      category: 'matching',
      unitSystem: 'metric',
      seekerInput: { seekerLat: BRIDGEPORT_LULU.lat, seekerLng: BRIDGEPORT_LULU.lng },
      hiderLocation: COMMERCIAL_BROADWAY,
      privateState: BASE_PRIVATE_STATE,
      regionData: METRO_VAN_REGION,
      nowMs: NOW_MS,
    });
    expect(muniDiff.calculatedAnswer).toBe('No');

    const nbNull = await evaluateQuestionData({
      questionDefId: 'matching_08_4th_admin_division',
      category: 'matching',
      unitSystem: 'metric',
      seekerInput: { seekerLat: WATERFRONT.lat, seekerLng: WATERFRONT.lng },
      hiderLocation: COMMERCIAL_BROADWAY, // Outside nb_downtown polygon
      privateState: BASE_PRIVATE_STATE,
      regionData: METRO_VAN_REGION,
      nowMs: NOW_MS,
    });
    expect(nbNull.calculatedAnswer).toBe('Null');

    const nameLengthSame = await evaluateQuestionData({
      questionDefId: 'matching_03_station_s_name_length',
      category: 'matching',
      unitSystem: 'metric',
      seekerInput: { seekerLat: WATERFRONT.lat, seekerLng: WATERFRONT.lng },
      hiderLocation: BRIDGEPORT_LULU,
      privateState: { ...BASE_PRIVATE_STATE, chosenStationId: 'hub_bridgeport', chosenStationName: 'Bridgeport Station' },
      regionData: METRO_VAN_REGION,
      gtfsHubs: GTFS_HUBS,
      nowMs: NOW_MS,
    });
    expect(nameLengthSame.calculatedAnswer).toBe('Yes'); // 18 === 18

    const transitLineMatch = await evaluateQuestionData({
      questionDefId: 'matching_02_transit_line',
      category: 'matching',
      unitSystem: 'metric',
      seekerInput: {
        seekerLat: WATERFRONT.lat,
        seekerLng: WATERFRONT.lng,
        clarificationNote: 'Expo Line',
      },
      hiderLocation: COMMERCIAL_BROADWAY,
      privateState: BASE_PRIVATE_STATE,
      regionData: METRO_VAN_REGION,
      gtfsHubs: GTFS_HUBS,
      nowMs: NOW_MS,
    });
    expect(transitLineMatch.calculatedAnswer).toBe('Yes');

    const streetManualFallback = await evaluateQuestionData({
      questionDefId: 'matching_04_street_or_path',
      category: 'matching',
      unitSystem: 'metric',
      seekerInput: { seekerLat: WATERFRONT.lat, seekerLng: WATERFRONT.lng },
      hiderLocation: COMMERCIAL_BROADWAY,
      privateState: BASE_PRIVATE_STATE,
      regionData: METRO_VAN_REGION,
      nowMs: NOW_MS,
      reverseGeocodeStreet: async () => null,
    });
    expect(streetManualFallback.confidence).toBe('fallback_manual');

    const streetMatched = await evaluateQuestionData({
      questionDefId: 'matching_04_street_or_path',
      category: 'matching',
      unitSystem: 'metric',
      seekerInput: { seekerLat: WATERFRONT.lat, seekerLng: WATERFRONT.lng },
      hiderLocation: COMMERCIAL_BROADWAY,
      privateState: BASE_PRIVATE_STATE,
      regionData: METRO_VAN_REGION,
      nowMs: NOW_MS,
      reverseGeocodeStreet: async () => 'Commercial Drive',
    });
    expect(streetMatched.calculatedAnswer).toBe('Yes');
  });

  it('evaluates Measuring: Sea Level DEM, High-Speed Rail Null, International Border, Muni Border & Rail Station', async () => {
    const seaLevel = await evaluateQuestionData({
      questionDefId: 'measuring_07_sea_level',
      category: 'measuring',
      unitSystem: 'metric',
      seekerInput: { seekerLat: GROUSE_MTN_AREA.lat, seekerLng: GROUSE_MTN_AREA.lng },
      hiderLocation: BRIDGEPORT_LULU,
      privateState: BASE_PRIVATE_STATE,
      regionData: METRO_VAN_REGION,
      nowMs: NOW_MS,
    });
    expect(seaLevel.calculatedAnswer).toBe('Closer');

    const hsrNull = await evaluateQuestionData({
      questionDefId: 'measuring_02_high_speed_train_line',
      category: 'measuring',
      unitSystem: 'metric',
      seekerInput: { seekerLat: WATERFRONT.lat, seekerLng: WATERFRONT.lng },
      hiderLocation: COMMERCIAL_BROADWAY,
      privateState: BASE_PRIVATE_STATE,
      regionData: METRO_VAN_REGION,
      nowMs: NOW_MS,
    });
    expect(hsrNull.calculatedAnswer).toBe('Null');

    const intlBorderCloser = await evaluateQuestionData({
      questionDefId: 'measuring_04_international_border',
      category: 'measuring',
      unitSystem: 'metric',
      seekerInput: { seekerLat: WATERFRONT.lat, seekerLng: WATERFRONT.lng },
      hiderLocation: WHITE_ROCK_SOUTH,
      privateState: BASE_PRIVATE_STATE,
      regionData: METRO_VAN_REGION,
      nowMs: NOW_MS,
    });
    expect(intlBorderCloser.calculatedAnswer).toBe('Closer');

    const railStation = await evaluateQuestionData({
      questionDefId: 'measuring_03_rail_station',
      category: 'measuring',
      unitSystem: 'metric',
      seekerInput: { seekerLat: GROUSE_MTN_AREA.lat, seekerLng: GROUSE_MTN_AREA.lng },
      hiderLocation: { lat: 49.2627, lng: -123.069 },
      privateState: BASE_PRIVATE_STATE,
      regionData: METRO_VAN_REGION,
      gtfsHubs: GTFS_HUBS,
      nowMs: NOW_MS,
    });
    expect(railStation.calculatedAnswer).toBe('Closer');

    const muniBorder = await evaluateQuestionData({
      questionDefId: 'measuring_06_2nd_admin_border',
      category: 'measuring',
      unitSystem: 'metric',
      seekerInput: { seekerLat: 49.25, lng: -123.12 }, // Deep center of Vancouver
      hiderLocation: { lat: 49.202, lng: -123.12 }, // Right near Richmond/Vancouver border (49.20)
      privateState: BASE_PRIVATE_STATE,
      regionData: METRO_VAN_REGION,
      nowMs: NOW_MS,
    });
    expect(muniBorder.calculatedAnswer).toBe('Closer');
  });

  it('evaluates Tentacles 2km / 1mi reach and 25km Metro Lines', async () => {
    const outOfReach = await evaluateQuestionData({
      questionDefId: 'tentacles_01_museums',
      category: 'tentacles',
      unitSystem: 'metric',
      seekerInput: { seekerLat: WATERFRONT.lat, seekerLng: WATERFRONT.lng },
      hiderLocation: COMMERCIAL_BROADWAY, // ~4.0 km > 2 km
      privateState: BASE_PRIVATE_STATE,
      regionData: METRO_VAN_REGION,
      nowMs: NOW_MS,
    });
    expect(outOfReach.calculatedAnswer).toBe('Not within reach');

    const withinReach = await evaluateQuestionData({
      questionDefId: 'tentacles_04_hospitals',
      category: 'tentacles',
      unitSystem: 'imperial',
      seekerInput: { seekerLat: 49.265, seekerLng: -123.12 },
      hiderLocation: { lat: 49.2615, lng: -123.124 }, // ~480m <= 1609m (1 mi)
      privateState: BASE_PRIVATE_STATE,
      regionData: METRO_VAN_REGION,
      nowMs: NOW_MS,
    });
    expect(withinReach.calculatedAnswer).toBe('Vancouver General Hospital');

    const metroLines = await evaluateQuestionData({
      questionDefId: 'tentacles_05_metro_lines',
      category: 'tentacles',
      unitSystem: 'metric',
      seekerInput: { seekerLat: WATERFRONT.lat, seekerLng: WATERFRONT.lng },
      hiderLocation: COMMERCIAL_BROADWAY, // ~4.0 km <= 25 km
      privateState: BASE_PRIVATE_STATE,
      regionData: METRO_VAN_REGION,
      gtfsHubs: GTFS_HUBS,
      nowMs: NOW_MS,
    });
    expect(metroLines.calculatedAnswer).toContain('Commercial-Broadway');
  });
});
