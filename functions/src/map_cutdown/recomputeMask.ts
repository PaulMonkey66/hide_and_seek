import * as turf from '@turf/turf';
import { getFirestore } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import type { Feature, GeoJsonProperties, MultiPolygon, Polygon } from 'geojson';
import type { UnitSystemWire } from '../game/gameLobbyLogic';
import { stripUndefined, type RoundCutdownStateWire, type RoundDocWire } from '../game/roundLogic';
import {
  INTL_BORDER_LINE_MAIN,
  INTL_BORDER_POINT_ROBERTS,
  MATCHING_POI_CATEGORY_BY_DEF,
  MEASURING_POI_CATEGORY_BY_DEF,
  RADAR_RADIUS_BY_DEF,
  TENTACLES_SPEC_BY_DEF,
  activePoisForCategory,
  defaultReverseGeocodeStreet,
  fetchStreetCorridorLines,
  findContainingAdmin,
  findLandmassForPoint,
  findNearestHub,
  findNearestPoi,
  loadEvaluationContext,
  minDistanceToBoundaryRingsMeters,
  parseCustomRadiusMeters,
  ringToCoords,
  sampleElevationMeters,
  type AdminBoundaryWire,
  type EvalAreaPackWire,
  type EvalRegionDataWire,
  type GeoRingWire,
  type GtfsHubWire,
  type LatLngPointWire,
  type PoiWire,
} from '../questions/evaluateQuestion';
import type { QuestionDocWire } from '../questions/questionLogic';

type PolyFeature = Feature<Polygon | MultiPolygon, GeoJsonProperties>;

const LOWER_MAINLAND_VORONOI_BBOX: [number, number, number, number] = [
  -124.2,
  48.6,
  -121.4,
  49.8,
];

function coordsToPolygonFeature(rings: GeoRingWire[]): PolyFeature | null {
  const polys: Feature<Polygon>[] = [];
  for (const r of rings) {
    const coords = ringToCoords(r);
    if (coords.length < 4) continue;
    try {
      polys.push(turf.polygon([coords]));
    } catch {
      // Ignore degenerate single ring.
    }
  }
  return unionPolygonFeatures(polys);
}

function unionPolygonFeatures(polys: PolyFeature[]): PolyFeature | null {
  if (polys.length === 0) return null;
  let acc: PolyFeature = polys[0];
  for (let i = 1; i < polys.length; i++) {
    try {
      const merged = turf.union(turf.featureCollection([acc, polys[i]]));
      if (merged && (merged.geometry.type === 'Polygon' || merged.geometry.type === 'MultiPolygon')) {
        acc = merged as PolyFeature;
      }
    } catch {
      // Skip malformed union step rather than aborting entire geometry.
    }
  }
  return acc;
}

function safeIntersect(a: PolyFeature | null, b: PolyFeature | null): PolyFeature | null {
  if (!a || !b) return null;
  try {
    const res = turf.intersect(turf.featureCollection([a, b]));
    if (res && (res.geometry.type === 'Polygon' || res.geometry.type === 'MultiPolygon')) {
      return res as PolyFeature;
    }
    return null;
  } catch {
    return a;
  }
}

function safeDifference(a: PolyFeature | null, b: PolyFeature | null): PolyFeature | null {
  if (!a) return null;
  if (!b) return a;
  try {
    const res = turf.difference(turf.featureCollection([a, b]));
    if (res && (res.geometry.type === 'Polygon' || res.geometry.type === 'MultiPolygon')) {
      return res as PolyFeature;
    }
    return null;
  } catch {
    return a;
  }
}

function buildHalfPlanePolygon(params: {
  start: LatLngPointWire;
  end: LatLngPointWire;
  keepCloserToEnd: boolean;
}): PolyFeature {
  const { start, end, keepCloserToEnd } = params;
  const midLat = (start.lat + end.lat) / 2.0;
  const midLng = (start.lng + end.lng) / 2.0;
  const cosLat = Math.max(0.15, Math.cos((midLat * Math.PI) / 180.0));

  const dxKm = (end.lng - start.lng) * cosLat * 111.32;
  const dyKm = (end.lat - start.lat) * 111.32;
  const len = Math.hypot(dxKm, dyKm) || 1;
  let ux = dxKm / len;
  let uy = dyKm / len;
  if (!keepCloserToEnd) {
    ux = -ux;
    uy = -uy;
  }

  // Orthogonal direction along the dividing bisector.
  const px = -uy;
  const py = ux;

  // Large 400 km half-plane safely covering the entire Metro Vancouver region.
  const extentKm = 400;
  const kmToLng = (xKm: number) => xKm / (111.32 * cosLat);
  const kmToLat = (yKm: number) => yKm / 111.32;

  const p1: [number, number] = [
    midLng + kmToLng(px * extentKm),
    midLat + kmToLat(py * extentKm),
  ];
  const p2: [number, number] = [
    midLng + kmToLng(px * extentKm + ux * extentKm),
    midLat + kmToLat(py * extentKm + uy * extentKm),
  ];
  const p3: [number, number] = [
    midLng + kmToLng(-px * extentKm + ux * extentKm),
    midLat + kmToLat(-py * extentKm + uy * extentKm),
  ];
  const p4: [number, number] = [
    midLng + kmToLng(-px * extentKm),
    midLat + kmToLat(-py * extentKm),
  ];

  return turf.polygon([[p1, p2, p3, p4, p1]]);
}

function voronoiCellForPoint(
  target: LatLngPointWire,
  candidates: Array<{ id: string; lat: number; lng: number }>,
): PolyFeature | null {
  if (candidates.length <= 1) return null;
  const pts = turf.featureCollection(
    candidates.map((c) => turf.point([c.lng, c.lat], { id: c.id })),
  );
  try {
    const vor = turf.voronoi(pts, { bbox: LOWER_MAINLAND_VORONOI_BBOX });
    const targetPt = turf.point([target.lng, target.lat]);
    for (const feat of vor.features) {
      if (!feat || feat.geometry?.type !== 'Polygon') continue;
      if (turf.booleanPointInPolygon(targetPt, feat)) {
        return feat as PolyFeature;
      }
    }
  } catch {
    // Fallback below if Voronoi fails on collinear/duplicate points.
  }
  return null;
}

function extractSimplifiedRings(geom: PolyFeature | null): {
  remainingRings: Array<{ pts: number[] }>;
  remainingExcludedRings: Array<{ pts: number[] }>;
  totalVertices: number;
} {
  if (!geom) {
    return {
      remainingRings: [],
      remainingExcludedRings: [],
      totalVertices: 0,
    };
  }

  let simplified: PolyFeature = geom;
  for (const tol of [0.00025, 0.0005, 0.001]) {
    try {
      const candidate = turf.simplify(geom, {
        tolerance: tol,
        highQuality: false,
      }) as PolyFeature;
      simplified = candidate;
      const count = countVertices(candidate);
      if (count <= 1600) break;
    } catch {
      break;
    }
  }

  const remainingRings: Array<{ pts: number[] }> = [];
  const remainingExcludedRings: Array<{ pts: number[] }> = [];
  let totalVertices = 0;

  const pushRings = (polyCoords: number[][][]) => {
    for (let rIdx = 0; rIdx < polyCoords.length; rIdx++) {
      const ring = polyCoords[rIdx];
      if (ring.length < 4) continue;
      const flat: number[] = [];
      // Drop duplicate closing point for compact Firestore GeoRing format.
      const limit =
        ring[0][0] === ring[ring.length - 1][0] &&
        ring[0][1] === ring[ring.length - 1][1]
          ? ring.length - 1
          : ring.length;
      for (let i = 0; i < limit; i++) {
        flat.push(
          Number(ring[i][1].toFixed(6)),
          Number(ring[i][0].toFixed(6)),
        );
      }
      if (flat.length < 6) continue;
      totalVertices += limit;
      if (rIdx === 0) {
        remainingRings.push({ pts: flat });
      } else {
        remainingExcludedRings.push({ pts: flat });
      }
    }
  };

  if (simplified.geometry.type === 'Polygon') {
    pushRings(simplified.geometry.coordinates);
  } else if (simplified.geometry.type === 'MultiPolygon') {
    for (const polyCoords of simplified.geometry.coordinates) {
      pushRings(polyCoords);
    }
  }

  return { remainingRings, remainingExcludedRings, totalVertices };
}

function countVertices(geom: PolyFeature): number {
  let n = 0;
  if (geom.geometry.type === 'Polygon') {
    for (const ring of geom.geometry.coordinates) n += ring.length;
  } else if (geom.geometry.type === 'MultiPolygon') {
    for (const poly of geom.geometry.coordinates) {
      for (const ring of poly) n += ring.length;
    }
  }
  return n;
}

function buildInitialPlayableGeometry(
  regionData: EvalRegionDataWire,
  areaPack?: EvalAreaPackWire | null,
): PolyFeature | null {
  const customRings = areaPack?.customBoundaryRings ?? [];
  let playable: PolyFeature | null = null;

  if (customRings.length > 0) {
    playable = coordsToPolygonFeature(customRings);
  } else {
    const selectedIds = new Set(areaPack?.selectedMunicipalityIds ?? []);
    const munis: AdminBoundaryWire[] =
      selectedIds.size > 0
        ? regionData.municipalities.filter((m) => selectedIds.has(m.id))
        : regionData.municipalities;
    const muniPolys: PolyFeature[] = [];
    for (const m of munis) {
      const poly = coordsToPolygonFeature(m.rings ?? []);
      if (poly) muniPolys.push(poly);
    }
    playable = unionPolygonFeatures(muniPolys);
  }

  if (!playable) return null;

  for (const excl of areaPack?.excludedZones ?? []) {
    const exclPoly = coordsToPolygonFeature([excl.ring]);
    if (exclPoly) {
      playable = safeDifference(playable, exclPoly);
    }
  }
  return playable;
}

function resolvePackStations(
  playableGeom: PolyFeature | null,
  gtfsHubs: GtfsHubWire[],
  areaPack?: EvalAreaPackWire | null,
): GtfsHubWire[] {
  const enabledTiers =
    areaPack?.enabledTransitTiers && areaPack.enabledTransitTiers.length > 0
      ? new Set(areaPack.enabledTransitTiers)
      : null;
  const removed = new Set(areaPack?.removedHubIds ?? []);
  const added = new Set(areaPack?.addedHubIds ?? []);

  const result: GtfsHubWire[] = [];
  for (const hub of gtfsHubs) {
    if (removed.has(hub.hubId)) continue;
    const isAdded = added.has(hub.hubId);
    if (
      enabledTiers &&
      !isAdded &&
      !hub.tiers.some((t) => enabledTiers.has(t))
    ) {
      continue;
    }
    if (playableGeom && !isAdded) {
      const pt = turf.point([hub.lng, hub.lat]);
      try {
        if (!turf.booleanPointInPolygon(pt, playableGeom)) continue;
      } catch {
        continue;
      }
    }
    result.push(hub);
  }

  for (const custom of areaPack?.customStations ?? []) {
    result.push({
      hubId: custom.hubId,
      name: custom.name,
      nameLength: custom.name.length,
      lat: custom.lat,
      lng: custom.lng,
      routeIds: ['CUSTOM'],
      routeShortNames: ['Custom'],
      tiers: [custom.tier ?? 'ftn_bus'],
      primaryTier: custom.tier ?? 'ftn_bus',
    });
  }
  return result;
}

export interface StreetCorridorCutInput {
  streetName: string;
  lines: Array<Array<[number, number]>>;
}

/**
 * Pure, deterministic Step 16 Fog-of-War & Remaining-Station cutdown engine.
 * Replays all answered non-photo questions strictly from public facts so
 * seek-team views never depend on or leak hidden Hider coordinates.
 */
export function recomputeCutdownFromQuestions(params: {
  questions: QuestionDocWire[];
  unitSystem: UnitSystemWire;
  regionData: EvalRegionDataWire;
  areaPack?: EvalAreaPackWire | null;
  gtfsHubs: GtfsHubWire[];
  nowMs: number;
  zoneRadiusMeters?: number;
  streetCorridorsByQuestionId?: Record<string, StreetCorridorCutInput>;
}): RoundCutdownStateWire {
  const {
    questions,
    unitSystem,
    regionData,
    areaPack,
    gtfsHubs,
    nowMs,
    zoneRadiusMeters,
    streetCorridorsByQuestionId,
  } = params;
  const initialGeom = buildInitialPlayableGeometry(regionData, areaPack);
  const initialStations = resolvePackStations(initialGeom, gtfsHubs, areaPack);
  const totalAreaSqKm = initialGeom
    ? Number((turf.area(initialGeom) / 1_000_000).toFixed(1))
    : 0;

  let currentGeom: PolyFeature | null = initialGeom;
  const stationFilters: Array<(hub: GtfsHubWire) => boolean> = [];
  let appliedQuestionCount = 0;
  let lastCutSummary: string | undefined;

  const answered = [...questions]
    .filter((q) => q.status === 'answered')
    .sort((a, b) => a.askedAtEpochMs - b.askedAtEpochMs);

  for (const q of answered) {
    if (q.category === 'photos') continue;
    const ans = (q.answerValue ?? '').trim();
    if (!ans || ans === 'Null' || ans === 'I cannot answer the question') {
      continue;
    }
    const ansLower = ans.toLowerCase();
    const seekerPt: LatLngPointWire | null =
      Number.isFinite(q.seekerInput?.seekerLat) &&
      Number.isFinite(q.seekerInput?.seekerLng)
        ? { lat: q.seekerInput.seekerLat!, lng: q.seekerInput.seekerLng! }
        : Number.isFinite(q.seekerInput?.thermometerEndLat) &&
            Number.isFinite(q.seekerInput?.thermometerEndLng)
          ? {
              lat: q.seekerInput.thermometerEndLat!,
              lng: q.seekerInput.thermometerEndLng!,
            }
          : null;

    if (!currentGeom) continue;

    // 1. RADAR
    if (q.category === 'radar' && seekerPt) {
      const spec = RADAR_RADIUS_BY_DEF[q.questionDefId];
      const radiusM = spec
        ? unitSystem === 'imperial'
          ? spec.imperialM
          : spec.metricM
        : parseCustomRadiusMeters(q.seekerInput ?? {});
      const circle = turf.circle([seekerPt.lng, seekerPt.lat], radiusM / 1000, {
        steps: 48,
        units: 'kilometers',
      }) as PolyFeature;
      if (ansLower === 'yes') {
        currentGeom = safeIntersect(currentGeom, circle);
        lastCutSummary = `${q.title}: Yes (kept inside)`;
        appliedQuestionCount++;
      } else if (ansLower === 'no') {
        currentGeom = safeDifference(currentGeom, circle);
        lastCutSummary = `${q.title}: No (carved circle out)`;
        appliedQuestionCount++;
      }
      continue;
    }

    // 2. THERMOMETER
    if (
      q.category === 'thermometer' &&
      Number.isFinite(q.seekerInput?.thermometerStartLat) &&
      Number.isFinite(q.seekerInput?.thermometerStartLng) &&
      Number.isFinite(q.seekerInput?.thermometerEndLat) &&
      Number.isFinite(q.seekerInput?.thermometerEndLng)
    ) {
      const keepEnd = ansLower === 'hotter';
      const halfPlane = buildHalfPlanePolygon({
        start: {
          lat: q.seekerInput.thermometerStartLat!,
          lng: q.seekerInput.thermometerStartLng!,
        },
        end: {
          lat: q.seekerInput.thermometerEndLat!,
          lng: q.seekerInput.thermometerEndLng!,
        },
        keepCloserToEnd: keepEnd,
      });
      currentGeom = safeIntersect(currentGeom, halfPlane);
      lastCutSummary = `${q.title}: ${ans} (bisector cut)`;
      appliedQuestionCount++;
      continue;
    }

    // 3. TENTACLES
    if (q.category === 'tentacles' && seekerPt) {
      const spec = TENTACLES_SPEC_BY_DEF[q.questionDefId];
      if (!spec) continue;
      const reachM = unitSystem === 'imperial' ? spec.imperialM : spec.metricM;
      const reachCircle = turf.circle(
        [seekerPt.lng, seekerPt.lat],
        reachM / 1000,
        { steps: 48, units: 'kilometers' },
      ) as PolyFeature;

      if (ansLower === 'not within reach') {
        currentGeom = safeDifference(currentGeom, reachCircle);
        lastCutSummary = `${q.title}: Not within reach`;
        appliedQuestionCount++;
      } else {
        currentGeom = safeIntersect(currentGeom, reachCircle);
        const pois: PoiWire[] =
          spec.poiCategory === 'metro_line'
            ? initialStations
                .filter(
                  (h) =>
                    h.tiers.includes('rail_ferry') || h.tiers.includes('wce'),
                )
                .map((h) => ({
                  id: h.hubId,
                  category: 'metro_line',
                  name: h.name,
                  lat: h.lat,
                  lng: h.lng,
                }))
            : activePoisForCategory(spec.poiCategory, regionData, areaPack);
        const tgMatchedId =
          q.targetGeometry?.type === 'tentacles_reach' &&
          typeof q.targetGeometry.matchedPoiId === 'string'
            ? q.targetGeometry.matchedPoiId
            : undefined;
        const matched =
          (tgMatchedId
            ? pois.find((p) => p.id === tgMatchedId)
            : undefined) ??
          pois.find(
            (p) =>
              ansLower === p.name.toLowerCase() ||
              ansLower.includes(p.name.toLowerCase()) ||
              p.name.toLowerCase().includes(ansLower),
          );
        if (matched && pois.length > 1) {
          const cell = voronoiCellForPoint(
            { lat: matched.lat, lng: matched.lng },
            pois,
          );
          if (cell) {
            currentGeom = safeIntersect(currentGeom, cell);
          }
        }
        lastCutSummary = `${q.title}: ${ans}`;
        appliedQuestionCount++;
      }
      continue;
    }

    // 4. MATCHING
    if (q.category === 'matching' && seekerPt) {
      const poiCat = MATCHING_POI_CATEGORY_BY_DEF[q.questionDefId];
      if (poiCat) {
        const pois = activePoisForCategory(poiCat, regionData, areaPack);
        const seekerNearest = findNearestPoi(seekerPt, pois);
        if (seekerNearest) {
          if (pois.length > 1) {
            const cell = voronoiCellForPoint(
              { lat: seekerNearest.poi.lat, lng: seekerNearest.poi.lng },
              pois,
            );
            if (cell) {
              currentGeom =
                ansLower === 'yes'
                  ? safeIntersect(currentGeom, cell)
                  : safeDifference(currentGeom, cell);
            }
          }
          lastCutSummary = `${q.title}: ${ans} (${seekerNearest.poi.name})`;
          appliedQuestionCount++;
        }
        continue;
      }

      if (q.questionDefId === 'matching_02_transit_line') {
        const seekerHub = findNearestHub(seekerPt, initialStations)?.hub;
        const noteLower = (q.seekerInput?.clarificationNote ?? '')
          .trim()
          .toLowerCase();
        const keepSame = ansLower === 'yes';

        let matchedRoutes: string[] = [];
        if (noteLower.length > 0 && seekerHub) {
          matchedRoutes = seekerHub.routeShortNames.filter((r) => {
            const clean = r.trim().toLowerCase();
            return clean.length > 0 && noteLower.includes(clean);
          });
        }

        if (matchedRoutes.length > 0) {
          const routeSet = new Set(
            matchedRoutes.map((r) => r.trim().toLowerCase()),
          );
          stationFilters.push((hub) => {
            const shares = hub.routeShortNames.some((r) =>
              routeSet.has(r.trim().toLowerCase()),
            );
            return keepSame ? shares : !shares;
          });
          lastCutSummary = `${q.title}: ${ans} (${matchedRoutes.join(', ')})`;
          appliedQuestionCount++;
        } else if (seekerHub) {
          const seekerRouteIds = new Set(seekerHub.routeIds);
          const seekerShorts = new Set(
            seekerHub.routeShortNames.map((r) => r.trim().toLowerCase()),
          );
          stationFilters.push((hub) => {
            const shares =
              hub.routeIds.some((id) => seekerRouteIds.has(id)) ||
              hub.routeShortNames.some((r) =>
                seekerShorts.has(r.trim().toLowerCase()),
              );
            return keepSame ? shares : !shares;
          });
          lastCutSummary = `${q.title}: ${ans} (${seekerHub.name})`;
          appliedQuestionCount++;
        }
        continue;
      }

      if (q.questionDefId === 'matching_03_station_s_name_length') {
        const tgLen =
          q.targetGeometry?.type === 'station_name_length' &&
          typeof q.targetGeometry.targetLength === 'number'
            ? q.targetGeometry.targetLength
            : null;
        const seekerHub = findNearestHub(seekerPt, initialStations)?.hub;
        const targetLen =
          tgLen ?? (seekerHub ? seekerHub.nameLength ?? seekerHub.name.length : null);
        if (targetLen != null) {
          const keepEqual = ansLower === 'yes';
          stationFilters.push((hub) => {
            const len = hub.nameLength ?? hub.name.length;
            return keepEqual ? len === targetLen : len !== targetLen;
          });
          lastCutSummary = `${q.title}: ${ans} (${targetLen} chars)`;
          appliedQuestionCount++;
        }
        continue;
      }

      if (q.questionDefId === 'matching_04_street_or_path') {
        const corridorInput = streetCorridorsByQuestionId?.[q.questionId];
        const streetName =
          corridorInput?.streetName ??
          (typeof q.targetGeometry?.streetName === 'string'
            ? q.targetGeometry.streetName
            : undefined) ??
          'Street';
        const lines = corridorInput?.lines ?? [];
        if (lines.length > 0 && (ansLower === 'yes' || ansLower === 'no')) {
          const bufferKm = ansLower === 'yes' ? 0.18 : 0.05;
          const buffered: PolyFeature[] = [];
          for (const coords of lines) {
            if (coords.length < 2) continue;
            try {
              const b = turf.buffer(turf.lineString(coords), bufferKm, {
                units: 'kilometers',
                steps: 8,
              }) as PolyFeature | undefined;
              if (b) buffered.push(b);
            } catch {
              // Skip invalid segment geometry.
            }
          }
          const corridorUnion = unionPolygonFeatures(buffered);
          if (corridorUnion) {
            currentGeom =
              ansLower === 'yes'
                ? safeIntersect(currentGeom, corridorUnion)
                : safeDifference(currentGeom, corridorUnion);
          }
        }
        lastCutSummary = `${q.title}: ${ans} (${streetName})`;
        appliedQuestionCount++;
        continue;
      }

      if (q.questionDefId === 'matching_05_1st_admin_division') {
        const seekerInBc = seekerPt.lat >= 49.0022;
        const keepSame = ansLower === 'yes';
        const wantBc = keepSame ? seekerInBc : !seekerInBc;
        const bcBox = turf.polygon([
          [
            [-125.0, 49.0022],
            [-120.0, 49.0022],
            [-120.0, 50.5],
            [-125.0, 50.5],
            [-125.0, 49.0022],
          ],
        ]) as PolyFeature;
        currentGeom = wantBc
          ? safeIntersect(currentGeom, bcBox)
          : safeDifference(currentGeom, bcBox);
        lastCutSummary = `${q.title}: ${ans} (${wantBc ? 'BC' : 'South of 49th'})`;
        appliedQuestionCount++;
        continue;
      }

      if (q.questionDefId === 'matching_06_2nd_admin_division') {
        const seekerMuni = findContainingAdmin(
          seekerPt,
          regionData.municipalities,
          true,
        );
        const districtPolys: PolyFeature[] = [];
        for (const m of regionData.municipalities) {
          const p = coordsToPolygonFeature(m.rings ?? []);
          if (p) districtPolys.push(p);
        }
        const districtUnion = unionPolygonFeatures(districtPolys);
        if (districtUnion && seekerMuni != null) {
          const keepInside = ansLower === 'yes';
          currentGeom = keepInside
            ? safeIntersect(currentGeom, districtUnion)
            : safeDifference(currentGeom, districtUnion);
          lastCutSummary = `${q.title}: ${ans} (Metro Vancouver)`;
          appliedQuestionCount++;
        }
        continue;
      }

      if (q.questionDefId === 'matching_07_3rd_admin_division') {
        const seekerMuni = findContainingAdmin(
          seekerPt,
          regionData.municipalities,
          true,
        );
        if (seekerMuni) {
          const muniPoly = coordsToPolygonFeature(seekerMuni.rings ?? []);
          if (muniPoly) {
            currentGeom =
              ansLower === 'yes'
                ? safeIntersect(currentGeom, muniPoly)
                : safeDifference(currentGeom, muniPoly);
            lastCutSummary = `${q.title}: ${ans} (${seekerMuni.name})`;
            appliedQuestionCount++;
          }
        }
        continue;
      }

      if (q.questionDefId === 'matching_08_4th_admin_division') {
        const seekerNb = findContainingAdmin(
          seekerPt,
          regionData.neighborhoods,
          false,
        );
        if (seekerNb) {
          const nbPoly = coordsToPolygonFeature(seekerNb.rings ?? []);
          if (nbPoly) {
            currentGeom =
              ansLower === 'yes'
                ? safeIntersect(currentGeom, nbPoly)
                : safeDifference(currentGeom, nbPoly);
            lastCutSummary = `${q.title}: ${ans} (${seekerNb.name})`;
            appliedQuestionCount++;
          }
        }
        continue;
      }

      if (q.questionDefId === 'matching_10_landmass') {
        const seekerLm = findLandmassForPoint(seekerPt, regionData.landmasses);
        if (seekerLm) {
          if (!seekerLm.isMainlandFallback) {
            const lmPoly = coordsToPolygonFeature(seekerLm.rings ?? []);
            if (lmPoly) {
              currentGeom =
                ansLower === 'yes'
                  ? safeIntersect(currentGeom, lmPoly)
                  : safeDifference(currentGeom, lmPoly);
              lastCutSummary = `${q.title}: ${ans} (${seekerLm.name})`;
              appliedQuestionCount++;
            }
          } else {
            const islandPolys: PolyFeature[] = [];
            for (const lm of regionData.landmasses.filter((l) => !l.isMainlandFallback)) {
              const p = coordsToPolygonFeature(lm.rings ?? []);
              if (p) islandPolys.push(p);
            }
            const islandsUnion = unionPolygonFeatures(islandPolys);
            if (islandsUnion) {
              currentGeom =
                ansLower === 'yes'
                  ? safeDifference(currentGeom, islandsUnion)
                  : safeIntersect(currentGeom, islandsUnion);
              lastCutSummary = `${q.title}: ${ans} (Mainland)`;
              appliedQuestionCount++;
            }
          }
        }
        continue;
      }
    }

    // 5. MEASURING
    if (q.category === 'measuring' && seekerPt) {
      const poiCat = MEASURING_POI_CATEGORY_BY_DEF[q.questionDefId];
      if (poiCat) {
        const pois = activePoisForCategory(poiCat, regionData, areaPack);
        const nearest = findNearestPoi(seekerPt, pois);
        if (nearest && nearest.distanceMeters > 10) {
          const radiusKm = nearest.distanceMeters / 1000;
          const circles = pois.map(
            (p) =>
              turf.circle([p.lng, p.lat], radiusKm, {
                steps: 32,
                units: 'kilometers',
              }) as PolyFeature,
          );
          const unionedBuffer = unionPolygonFeatures(circles);
          if (unionedBuffer) {
            currentGeom =
              ansLower === 'closer'
                ? safeIntersect(currentGeom, unionedBuffer)
                : safeDifference(currentGeom, unionedBuffer);
            lastCutSummary = `${q.title}: ${ans}`;
            appliedQuestionCount++;
          }
        }
        continue;
      }

      if (q.questionDefId === 'measuring_03_rail_station') {
        const railHubs = initialStations.filter(
          (h) => h.tiers.includes('rail_ferry') || h.tiers.includes('wce'),
        );
        const nearest = findNearestHub(seekerPt, railHubs);
        if (nearest && nearest.distanceMeters > 10) {
          const radiusKm = nearest.distanceMeters / 1000;
          const circles = railHubs.map(
            (h) =>
              turf.circle([h.lng, h.lat], radiusKm, {
                steps: 28,
                units: 'kilometers',
              }) as PolyFeature,
          );
          const unionedBuffer = unionPolygonFeatures(circles);
          if (unionedBuffer) {
            currentGeom =
              ansLower === 'closer'
                ? safeIntersect(currentGeom, unionedBuffer)
                : safeDifference(currentGeom, unionedBuffer);
            lastCutSummary = `${q.title}: ${ans}`;
            appliedQuestionCount++;
          }
        }
        continue;
      }

      if (q.questionDefId === 'measuring_04_international_border') {
        const sPt = turf.point([seekerPt.lng, seekerPt.lat]);
        const d1 = turf.pointToLineDistance(sPt, INTL_BORDER_LINE_MAIN, {
          units: 'kilometers',
        });
        const d2 = turf.pointToLineDistance(sPt, INTL_BORDER_POINT_ROBERTS, {
          units: 'kilometers',
        });
        const distKm = Math.min(d1, d2);
        if (distKm > 0.01) {
          const b1 = turf.buffer(INTL_BORDER_LINE_MAIN, distKm, {
            units: 'kilometers',
            steps: 16,
          }) as PolyFeature | undefined;
          const b2 = turf.buffer(INTL_BORDER_POINT_ROBERTS, distKm, {
            units: 'kilometers',
            steps: 16,
          }) as PolyFeature | undefined;
          const unioned = unionPolygonFeatures(
            [b1, b2].filter((x): x is PolyFeature => x != null),
          );
          if (unioned) {
            currentGeom =
              ansLower === 'closer'
                ? safeIntersect(currentGeom, unioned)
                : safeDifference(currentGeom, unioned);
            lastCutSummary = `${q.title}: ${ans}`;
            appliedQuestionCount++;
          }
        }
        continue;
      }

      if (q.questionDefId === 'measuring_06_2nd_admin_border') {
        const seekerMuni = findContainingAdmin(
          seekerPt,
          regionData.municipalities,
          true,
        );
        const distM = seekerMuni
          ? minDistanceToBoundaryRingsMeters(seekerPt, seekerMuni.rings ?? [])
          : null;
        if (distM != null && distM > 10) {
          const distKm = distM / 1000;
          const selectedIds = new Set(areaPack?.selectedMunicipalityIds ?? []);
          const munis =
            selectedIds.size > 0
              ? regionData.municipalities.filter((m) => selectedIds.has(m.id))
              : regionData.municipalities;
          const borderBuffers: PolyFeature[] = [];
          for (const m of munis) {
            for (const r of m.rings ?? []) {
              const coords = ringToCoords(r);
              if (coords.length < 2) continue;
              try {
                const b = turf.buffer(turf.lineString(coords), distKm, {
                  units: 'kilometers',
                  steps: 10,
                }) as PolyFeature | undefined;
                if (b) borderBuffers.push(b);
              } catch {
                // Skip invalid boundary ring.
              }
            }
          }
          const unioned = unionPolygonFeatures(borderBuffers);
          if (unioned) {
            currentGeom =
              ansLower === 'closer'
                ? safeIntersect(currentGeom, unioned)
                : safeDifference(currentGeom, unioned);
            lastCutSummary = `${q.title}: ${ans}`;
            appliedQuestionCount++;
          }
        }
        continue;
      }

      if (q.questionDefId === 'measuring_07_sea_level') {
        const seekerElevM = Math.abs(
          sampleElevationMeters(
            regionData.elevationGrid,
            seekerPt.lat,
            seekerPt.lng,
          ),
        );
        const keepCloser = ansLower === 'closer';
        stationFilters.push((hub) => {
          const hubElevM = Math.abs(
            sampleElevationMeters(regionData.elevationGrid, hub.lat, hub.lng),
          );
          return keepCloser ? hubElevM < seekerElevM : hubElevM >= seekerElevM;
        });
        lastCutSummary = `${q.title}: ${ans} (~${seekerElevM} m)`;
        appliedQuestionCount++;
        continue;
      }
    }
  }

  const remainingStations: GtfsHubWire[] = [];
  for (const hub of initialStations) {
    if (currentGeom) {
      const pt = turf.point([hub.lng, hub.lat]);
      let inside = false;
      try {
        inside = turf.booleanPointInPolygon(pt, currentGeom);
      } catch {
        inside = false;
      }
      if (!inside) continue;
    } else {
      continue;
    }
    if (!stationFilters.every((fn) => fn(hub))) continue;
    remainingStations.push(hub);
  }

  // When station-level filters (e.g. Station Name Length, Transit Line, Sea Level)
  // narrow surviving hubs down to <= 120 stops, also carve the Fog of War polygon
  // down to the unioned Hiding Zone circles around surviving hubs.
  if (stationFilters.length > 0 && currentGeom) {
    if (remainingStations.length === 0) {
      currentGeom = null;
    } else if (remainingStations.length <= 120) {
      const radiusKm = Math.max(0.25, (zoneRadiusMeters ?? 500) / 1000);
      const hubZones = remainingStations.map(
        (h) =>
          turf.circle([h.lng, h.lat], radiusKm, {
            steps: 14,
            units: 'kilometers',
          }) as PolyFeature,
      );
      const zonesUnion = unionPolygonFeatures(hubZones);
      if (zonesUnion) {
        currentGeom = safeIntersect(currentGeom, zonesUnion);
      }
    }
  }

  const { remainingRings, remainingExcludedRings } =
    extractSimplifiedRings(currentGeom);

  const remainingAreaSqKm = currentGeom
    ? Number((turf.area(currentGeom) / 1_000_000).toFixed(1))
    : 0;

  const remainingStationIds = remainingStations
    .map((h) => h.hubId)
    .sort();

  return stripUndefined({
    version: 1,
    appliedQuestionCount,
    remainingRings,
    remainingExcludedRings,
    remainingStationIds,
    totalStationCount: initialStations.length,
    remainingAreaSqKm,
    totalAreaSqKm,
    ...(lastCutSummary ? { lastCutSummary } : {}),
    updatedAtEpochMs: nowMs,
  });
}

/**
 * Loads Firestore/Storage round data outside transactions and persists
 * the recomputed public `cutdownState` onto `rounds/{roundId}`.
 */
export async function recomputeAndPersistRoundCutdown(params: {
  db: FirebaseFirestore.Firestore;
  gameId: string;
  roundId: string;
}): Promise<RoundCutdownStateWire | null> {
  const { db, gameId, roundId } = params;
  const gameRef = db.collection('games').doc(gameId);
  const roundRef = gameRef.collection('rounds').doc(roundId);
  const [gameSnap, roundSnap, qSnap] = await Promise.all([
    gameRef.get(),
    roundRef.get(),
    roundRef.collection('questions').get(),
  ]);
  if (!gameSnap.exists || !roundSnap.exists) return null;

  const gameData = gameSnap.data() as Record<string, unknown>;
  const roundDoc = roundSnap.data() as RoundDocWire;
  const questions = qSnap.docs.map((d) => d.data() as QuestionDocWire);

  // Use zero RTDB GPS reads (passing dummy rtdb helper or skipping live GPS):
  // loadEvaluationContext only loads region, gtfs, areaPack + RTDB.
  const ctx = await loadEvaluationContext({
    db,
    storage: getStorage(),
    rtdb: {
      ref: () => ({
        get: async () => ({ exists: () => false, val: () => null }),
      }),
    } as unknown as Parameters<typeof loadEvaluationContext>[0]['rtdb'],
    gameId,
    gameData,
    hiderUid: roundDoc.hiderUid,
    seekerUid: roundDoc.seekerUids[0] ?? roundDoc.hiderUid,
  });

  const streetCorridorsByQuestionId: Record<string, StreetCorridorCutInput> = {};
  const streetQuestions = questions.filter(
    (q) =>
      q.status === 'answered' &&
      q.questionDefId === 'matching_04_street_or_path' &&
      ((q.answerValue ?? '').trim().toLowerCase() === 'yes' ||
        (q.answerValue ?? '').trim().toLowerCase() === 'no'),
  );
  if (streetQuestions.length > 0) {
    await Promise.all(
      streetQuestions.map(async (q) => {
        const sLat = q.seekerInput?.seekerLat ?? q.seekerInput?.thermometerEndLat;
        const sLng = q.seekerInput?.seekerLng ?? q.seekerInput?.thermometerEndLng;
        if (!Number.isFinite(sLat) || !Number.isFinite(sLng)) return;
        const seekerPt = { lat: Number(sLat), lng: Number(sLng) };
        let streetName =
          typeof q.targetGeometry?.streetName === 'string'
            ? q.targetGeometry.streetName.trim()
            : '';
        if (!streetName) {
          streetName = (await defaultReverseGeocodeStreet(seekerPt)) ?? '';
        }
        if (!streetName) return;
        const lines = await fetchStreetCorridorLines({ streetName, seekerPt });
        streetCorridorsByQuestionId[q.questionId] = { streetName, lines };
      }),
    );
  }

  const nowMs = Date.now();
  const cutdown = recomputeCutdownFromQuestions({
    questions,
    unitSystem: roundDoc.unitSystem,
    regionData: ctx.regionData,
    areaPack: ctx.areaPack,
    gtfsHubs: ctx.gtfsHubs,
    nowMs,
    zoneRadiusMeters: roundDoc.zoneRadiusMeters,
    streetCorridorsByQuestionId,
  });

  await roundRef.update({
    cutdownState: stripUndefined(cutdown),
    updatedAtEpochMs: nowMs,
  });
  return cutdown;
}
