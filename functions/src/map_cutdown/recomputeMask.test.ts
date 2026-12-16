import { describe, expect, it } from 'vitest';
import type {
  EvalAreaPackWire,
  EvalRegionDataWire,
  GtfsHubWire,
} from '../questions/evaluateQuestion';
import type { QuestionDocWire } from '../questions/questionLogic';
import { recomputeCutdownFromQuestions } from './recomputeMask';

const NOW_MS = 1_765_100_000_000;

const TEST_REGION: EvalRegionDataWire = {
  regionId: 'lower_mainland_bc',
  name: 'Lower Mainland, BC',
  elevationGrid: {
    minLat: 49.0,
    maxLat: 49.4,
    minLng: -123.3,
    maxLng: -122.4,
    rows: 2,
    cols: 2,
    valuesM: [4, 20, 600, 300],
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
      id: 'muni_bby',
      name: 'Burnaby',
      adminLevel: 8,
      center: { lat: 49.25, lng: -122.97 },
      rings: [
        {
          pts: [
            49.20, -123.02,
            49.20, -122.90,
            49.30, -122.90,
            49.30, -123.02,
          ],
        },
      ],
    },
  ],
  neighborhoods: [],
  landmasses: [
    {
      id: 'lm_mainland',
      name: 'Mainland',
      isMainlandFallback: true,
      center: { lat: 49.25, lng: -123.1 },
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
      id: 'mus_vpl',
      category: 'museum',
      name: 'Vancouver Art Gallery',
      lat: 49.2829,
      lng: -123.1205,
    },
    {
      id: 'mus_burnaby',
      category: 'museum',
      name: 'Burnaby Village Museum',
      lat: 49.2275,
      lng: -122.9631,
    },
  ],
};

const TEST_PACK: EvalAreaPackWire = {
  id: 'pack_test',
  regionId: 'lower_mainland_bc',
  selectedMunicipalityIds: ['muni_van', 'muni_bby'],
  enabledTransitTiers: ['rail_ferry', 'rapidbus'],
};

const TEST_HUBS: GtfsHubWire[] = [
  {
    hubId: 'hub_kits',
    name: 'Kitsilano Hub',
    nameLength: 13,
    lat: 49.265,
    lng: -123.17,
    routeIds: ['99'],
    routeShortNames: ['99 B-Line'],
    tiers: ['rapidbus'],
  },
  {
    hubId: 'hub_waterfront',
    name: 'Waterfront Station',
    nameLength: 18,
    lat: 49.2858,
    lng: -123.1117,
    routeIds: ['EXPO'],
    routeShortNames: ['Expo Line'],
    tiers: ['rail_ferry'],
  },
  {
    hubId: 'hub_commercial',
    name: 'Commercial-Broadway',
    nameLength: 19,
    lat: 49.2625,
    lng: -123.0692,
    routeIds: ['EXPO'],
    routeShortNames: ['Expo Line'],
    tiers: ['rail_ferry'],
  },
  {
    hubId: 'hub_metrotown',
    name: 'Metrotown Station',
    nameLength: 17,
    lat: 49.2256,
    lng: -123.0039,
    routeIds: ['EXPO'],
    routeShortNames: ['Expo Line'],
    tiers: ['rail_ferry'],
  },
  {
    hubId: 'hub_lougheed',
    name: 'Lougheed Town Centre',
    nameLength: 20,
    lat: 49.2485,
    lng: -122.8970, // Just east of muni_bby east border (-122.90), outside pack
    routeIds: ['EXPO'],
    routeShortNames: ['Expo Line'],
    tiers: ['rail_ferry'],
  },
];

function mkAnswered(partial: Partial<QuestionDocWire> & { questionId: string; questionDefId: string; category: QuestionDocWire['category']; title: string; answerValue: string }): QuestionDocWire {
  return {
    roundId: 'round_1',
    promptText: partial.title,
    askCountForDef: 1,
    status: 'answered',
    answerModeRequested: 'auto_send',
    askedByUid: 'seeker_1',
    askedByName: 'Alice',
    askedAtEpochMs: NOW_MS + (partial.askedAtEpochMs ?? 0),
    timeLimitSec: 300,
    dueAtEpochMs: NOW_MS + 300_000,
    rewardDraw: 2,
    rewardKeep: 1,
    seekerInput: {},
    isLate: false,
    cardRewardDraw: 2,
    cardRewardKeep: 1,
    updatedAtEpochMs: NOW_MS,
    ...partial,
  };
}

describe('Step 16 Fog-of-War & Remaining-Station Recompute Engine', () => {
  it('computes initial pack stations and area with 0 questions cleanly', () => {
    const res = recomputeCutdownFromQuestions({
      questions: [],
      unitSystem: 'metric',
      regionData: TEST_REGION,
      areaPack: TEST_PACK,
      gtfsHubs: TEST_HUBS,
      nowMs: NOW_MS,
    });

    expect(res.appliedQuestionCount).toBe(0);
    expect(res.totalStationCount).toBe(4);
    expect(res.remainingStationIds).toEqual([
      'hub_commercial',
      'hub_kits',
      'hub_metrotown',
      'hub_waterfront',
    ]);
    expect(res.remainingRings.length).toBeGreaterThan(0);
    expect(res.totalAreaSqKm).toBeGreaterThan(150);
  });

  it('chains Radar Yes -> Radar No (interior hole) -> Thermometer Hotter -> Matching Voronoi -> Measuring Iso-Buffer -> Tentacles', () => {
    const questions: QuestionDocWire[] = [
      // 1. Radar 15 km from Waterfront = Yes -> keeps all 4 inside Vancouver/Metrotown
      mkAnswered({
        questionId: 'q1',
        questionDefId: 'radar_06_15_km',
        category: 'radar',
        title: '15 km Radar',
        answerValue: 'Yes',
        askedAtEpochMs: 1000,
        seekerInput: { seekerLat: 49.2625, seekerLng: -123.0692 },
      }),
      // 2. Radar 2 km around Kitsilano = No -> eliminates Kitsilano hub!
      mkAnswered({
        questionId: 'q2',
        questionDefId: 'radar_03_2_km',
        category: 'radar',
        title: '2 km Radar',
        answerValue: 'No',
        askedAtEpochMs: 2000,
        seekerInput: { seekerLat: 49.265, seekerLng: -123.17 },
      }),
      // 3. Thermometer Hotter moving West (-123.05) -> East/SE (-123.02 -> Metrotown vs Waterfront)
      // Midpoint near lng=-123.035; Waterfront (-123.1117) is eliminated!
      mkAnswered({
        questionId: 'q3',
        questionDefId: 'thermometer_01_1_km',
        category: 'thermometer',
        title: '1 km Thermometer',
        answerValue: 'Hotter',
        askedAtEpochMs: 3000,
        seekerInput: {
          thermometerStartLat: 49.25,
          thermometerStartLng: -123.08,
          thermometerEndLat: 49.24,
          thermometerEndLng: -123.03,
        },
      }),
      // 4. Matching Museum Voronoi near Metrotown -> Yes (Burnaby Village Museum vs Vancouver Art Gallery)
      mkAnswered({
        questionId: 'q4',
        questionDefId: 'matching_16_museum',
        category: 'matching',
        title: 'Matching Museum',
        answerValue: 'Yes',
        askedAtEpochMs: 4000,
        seekerInput: { seekerLat: 49.2256, seekerLng: -123.0039 },
      }),
      // 5. Tentacles 25 km Metro Lines from Commercial-Broadway -> "Metrotown Station"
      mkAnswered({
        questionId: 'q5',
        questionDefId: 'tentacles_05_metro_lines',
        category: 'tentacles',
        title: '25 km Metro Lines Tentacles',
        answerValue: 'Metrotown Station',
        askedAtEpochMs: 5000,
        seekerInput: { seekerLat: 49.2625, seekerLng: -123.0692 },
      }),
    ];

    const res = recomputeCutdownFromQuestions({
      questions,
      unitSystem: 'metric',
      regionData: TEST_REGION,
      areaPack: TEST_PACK,
      gtfsHubs: TEST_HUBS,
      nowMs: NOW_MS,
    });

    expect(res.appliedQuestionCount).toBe(5);
    expect(res.remainingStationIds).toEqual(['hub_metrotown']);
    expect(res.remainingAreaSqKm).toBeLessThan(res.totalAreaSqKm);
    expect(res.remainingRings.length).toBeGreaterThan(0);

    // Ensure simplified vertex counts stay tightly bounded for Google Maps rendering
    const vertexTotal = res.remainingRings.reduce(
      (sum, r) => sum + r.pts.length / 2,
      0,
    );
    expect(vertexTotal).toBeLessThanOrEqual(1600);
  });

  it('punches interior excluded hole when small Radar No is strictly inside playable territory', () => {
    const q = mkAnswered({
      questionId: 'q_hole',
      questionDefId: 'radar_01_500_m',
      category: 'radar',
      title: '500 m Radar',
      answerValue: 'No',
      seekerInput: { seekerLat: 49.25, seekerLng: -123.12 },
    });

    const res = recomputeCutdownFromQuestions({
      questions: [q],
      unitSystem: 'metric',
      regionData: TEST_REGION,
      areaPack: TEST_PACK,
      gtfsHubs: TEST_HUBS,
      nowMs: NOW_MS,
    });

    expect(res.remainingRings.length).toBe(1);
    expect(res.remainingExcludedRings.length).toBe(1);
  });

  it('filters stations on Measuring Rail Station iso-distance buffer & skips Null answers', () => {
    const qMeasure = mkAnswered({
      questionId: 'q_m',
      questionDefId: 'measuring_03_rail_station',
      category: 'measuring',
      title: 'Measuring Rail Station',
      answerValue: 'Closer',
      askedAtEpochMs: 1000,
      seekerInput: { seekerLat: 49.265, seekerLng: -123.17 }, // ~4.2km from Waterfront
    });
    const qNull = mkAnswered({
      questionId: 'q_n',
      questionDefId: 'measuring_02_high_speed_train_line',
      category: 'measuring',
      title: 'Measuring High-Speed Rail',
      answerValue: 'Null',
      askedAtEpochMs: 2000,
      seekerInput: { seekerLat: 49.265, seekerLng: -123.17 },
    });

    const res = recomputeCutdownFromQuestions({
      questions: [qMeasure, qNull],
      unitSystem: 'metric',
      regionData: TEST_REGION,
      areaPack: TEST_PACK,
      gtfsHubs: TEST_HUBS,
      nowMs: NOW_MS,
    });

    // Null was skipped, only Measuring applied.
    expect(res.appliedQuestionCount).toBe(1);
    expect(res.remainingStationIds).toContain('hub_metrotown');
    expect(res.remainingStationIds).not.toContain('hub_kits');
  });

  it('handles Thermometer half-plane geometry cleanly and cuts all newly wired Matching/Measuring types', () => {
    // 1. Thermometer East->West should keep West (Kits + Waterfront) and carve East (Metrotown) cleanly.
    const thermRes = recomputeCutdownFromQuestions({
      questions: [
        mkAnswered({
          questionId: 'q_therm_ew',
          questionDefId: 'thermometer_02_5_km',
          category: 'thermometer',
          title: '5 km Thermometer',
          answerValue: 'Hotter',
          seekerInput: {
            thermometerStartLat: 49.25,
            thermometerStartLng: -123.02,
            thermometerEndLat: 49.26,
            thermometerEndLng: -123.14,
          },
        }),
      ],
      unitSystem: 'metric',
      regionData: TEST_REGION,
      areaPack: TEST_PACK,
      gtfsHubs: TEST_HUBS,
      nowMs: NOW_MS,
    });
    expect(thermRes.remainingAreaSqKm).toBeGreaterThan(20);
    expect(thermRes.remainingAreaSqKm).toBeLessThan(thermRes.totalAreaSqKm);
    expect(thermRes.remainingStationIds).toContain('hub_kits');
    expect(thermRes.remainingStationIds).not.toContain('hub_metrotown');

    // 2. Matching Transit Line (99 B-Line) + Street Corridor intersect
    const transitRes = recomputeCutdownFromQuestions({
      questions: [
        mkAnswered({
          questionId: 'q_line',
          questionDefId: 'matching_02_transit_line',
          category: 'matching',
          title: 'Matching Transit Line',
          answerValue: 'Yes',
          seekerInput: {
            seekerLat: 49.265,
            seekerLng: -123.17,
            clarificationNote: '99 B-Line',
          },
        }),
      ],
      unitSystem: 'metric',
      regionData: TEST_REGION,
      areaPack: TEST_PACK,
      gtfsHubs: TEST_HUBS,
      nowMs: NOW_MS,
      zoneRadiusMeters: 500,
    });
    expect(transitRes.appliedQuestionCount).toBe(1);
    expect(transitRes.remainingStationIds).toEqual(['hub_kits']);
    // Station-filter visual fog refinement shrinks remaining polygon around surviving hub zone!
    expect(transitRes.remainingAreaSqKm).toBeLessThan(5);

    // 3. Matching Street or Path (e.g., W Broadway corridor) cuts corridor cleanly
    const streetRes = recomputeCutdownFromQuestions({
      questions: [
        mkAnswered({
          questionId: 'q_street',
          questionDefId: 'matching_04_street_or_path',
          category: 'matching',
          title: 'Matching Street or Path',
          answerValue: 'Yes',
          seekerInput: { seekerLat: 49.2645, seekerLng: -123.15 },
        }),
      ],
      unitSystem: 'metric',
      regionData: TEST_REGION,
      areaPack: TEST_PACK,
      gtfsHubs: TEST_HUBS,
      nowMs: NOW_MS,
      streetCorridorsByQuestionId: {
        q_street: {
          streetName: 'West Broadway',
          lines: [
            [
              [-123.20, 49.2645],
              [-123.06, 49.2645],
            ],
          ],
        },
      },
    });
    expect(streetRes.appliedQuestionCount).toBe(1);
    expect(streetRes.remainingAreaSqKm).toBeGreaterThan(0);
    expect(streetRes.remainingAreaSqKm).toBeLessThan(20);
    expect(streetRes.remainingStationIds).toContain('hub_kits');
    expect(streetRes.remainingStationIds).not.toContain('hub_waterfront');

    // 4. Matching 1st Admin (BC = Yes keeps pack) + Measuring 2nd Admin Border
    const adminBorderRes = recomputeCutdownFromQuestions({
      questions: [
        mkAnswered({
          questionId: 'q_admin1',
          questionDefId: 'matching_05_1st_admin_division',
          category: 'matching',
          title: '1st Admin Division',
          answerValue: 'Yes',
          seekerInput: { seekerLat: 49.25, seekerLng: -123.12 },
        }),
        mkAnswered({
          questionId: 'q_border2',
          questionDefId: 'measuring_06_2nd_admin_border',
          category: 'measuring',
          title: '2nd Admin Border',
          answerValue: 'Closer',
          seekerInput: { seekerLat: 49.25, seekerLng: -123.05 }, // ~3km from muni border
        }),
      ],
      unitSystem: 'metric',
      regionData: TEST_REGION,
      areaPack: TEST_PACK,
      gtfsHubs: TEST_HUBS,
      nowMs: NOW_MS,
    });
    expect(adminBorderRes.appliedQuestionCount).toBe(2);
    expect(adminBorderRes.remainingAreaSqKm).toBeGreaterThan(0);
    expect(adminBorderRes.remainingAreaSqKm).toBeLessThan(adminBorderRes.totalAreaSqKm);
  });
});
