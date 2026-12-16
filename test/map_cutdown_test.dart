import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:hide_and_seek/core/models/region_data.dart';
import 'package:hide_and_seek/core/models/round_state.dart';
import 'package:hide_and_seek/core/models/transit_data.dart';
import 'package:hide_and_seek/features/gameplay/map/fog_of_war_layer.dart';
import 'package:hide_and_seek/features/gameplay/map/remaining_stations_drawer.dart';
import 'package:hide_and_seek/features/gameplay/map/what_if_preview_overlay.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  const hubs = <TransitHub>[
    TransitHub(
      hubId: 'hub_waterfront',
      name: 'Waterfront Station',
      nameLength: 18,
      lat: 49.2858,
      lng: -123.1117,
      childStopIds: [],
      routeIds: ['EXPO'],
      routeShortNames: ['Expo Line'],
      tiers: [TransitTier.railFerry],
      primaryTier: TransitTier.railFerry,
      peakOnly: false,
    ),
    TransitHub(
      hubId: 'hub_commercial',
      name: 'Commercial-Broadway',
      nameLength: 19,
      lat: 49.2625,
      lng: -123.0692,
      childStopIds: [],
      routeIds: ['EXPO', '99'],
      routeShortNames: ['Expo Line', '99 B-Line'],
      tiers: [TransitTier.railFerry],
      primaryTier: TransitTier.railFerry,
      peakOnly: false,
    ),
    TransitHub(
      hubId: 'hub_metrotown',
      name: 'Metrotown Station',
      nameLength: 17,
      lat: 49.2256,
      lng: -123.0039,
      childStopIds: [],
      routeIds: ['EXPO'],
      routeShortNames: ['Expo Line'],
      tiers: [TransitTier.railFerry],
      primaryTier: TransitTier.railFerry,
      peakOnly: false,
    ),
  ];

  test('buildFogOfWarLayer builds Polygon.holes, excluded hole & hatch overlay', () {
    const cutdown = RoundCutdownState(
      appliedQuestionCount: 2,
      remainingRings: [
        GeoRing(
          points: [
            LatLng(49.20, -123.20),
            LatLng(49.20, -123.00),
            LatLng(49.30, -123.00),
            LatLng(49.30, -123.20),
          ],
        ),
      ],
      remainingExcludedRings: [
        GeoRing(
          points: [
            LatLng(49.24, -123.12),
            LatLng(49.24, -123.10),
            LatLng(49.26, -123.10),
            LatLng(49.26, -123.12),
          ],
        ),
      ],
      remainingStationIds: ['hub_commercial', 'hub_metrotown'],
      totalStationCount: 3,
      remainingAreaSqKm: 120.5,
      totalAreaSqKm: 240.0,
      lastCutSummary: '1 km Radar: No',
      updatedAtEpochMs: 1765100000000,
    );

    final layer = buildFogOfWarLayer(cutdown: cutdown, showHatchOverlay: true);
    expect(layer.polygons.length, 2); // primary mask + excluded hole
    final primaryMask = layer.polygons.firstWhere(
      (p) => p.polygonId.value == 'round_fog_of_war_mask',
    );
    expect(primaryMask.holes.length, 1);
    expect(layer.polylines.length, 2);
    expect(layer.tileOverlays.length, 1);

    final noHatch = buildFogOfWarLayer(cutdown: cutdown, showHatchOverlay: false);
    expect(noHatch.tileOverlays, isEmpty);
  });

  test('What-If Radar & Thermometer compute exact splits and balance', () {
    final radarSplit = computeRadarWhatIfSplit(
      remainingStations: hubs,
      center: const LatLng(49.2858, -123.1117), // Waterfront
      radiusMeters: 5000, // Includes Waterfront (0m) + Commercial (4.0km); excludes Metrotown
    );
    expect(radarSplit.primaryCount, 2);
    expect(radarSplit.secondaryCount, 1);
    expect(radarSplit.summaryText, contains('2 Yes / 1 No'));

    final thermSplit = computeThermometerWhatIfSplit(
      remainingStations: hubs,
      start: const LatLng(49.2858, -123.1117), // Waterfront
      end: const LatLng(49.2256, -123.0039), // Metrotown
    );
    expect(thermSplit.primaryCount, 1); // Metrotown hotter
    expect(thermSplit.secondaryCount, 2); // Waterfront + Commercial colder
    expect(thermSplit.summaryText, contains('1 Hotter / 2 Colder'));
  });

  testWidgets('RemainingStationsDrawer filters remaining/eliminated and toggles manual strikethrough', (
    tester,
  ) async {
    String? toggledHubId;
    TransitHub? zoomedHub;

    const cutdown = RoundCutdownState(
      appliedQuestionCount: 1,
      remainingStationIds: ['hub_waterfront', 'hub_commercial'],
      totalStationCount: 3,
      remainingAreaSqKm: 110.0,
      totalAreaSqKm: 200.0,
      lastCutSummary: 'Matching Municipality: Yes (Vancouver)',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RemainingStationsDrawerBody(
            allStations: hubs,
            cutdown: cutdown,
            manualStruckIds: const {},
            onToggleManualStrike: (id) => toggledHubId = id,
            onZoomToStation: (h) => zoomedHub = h,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('2 of 3 Stations Remaining'), findsOneWidget);
    expect(find.text('Waterfront Station'), findsOneWidget);
    expect(find.text('Metrotown Station'), findsNothing); // Eliminated tab

    // Cross out Waterfront manually
    await tester.tap(find.byIcon(Icons.strikethrough_s_outlined).first);
    await tester.pumpAndSettle();
    expect(toggledHubId, isNotNull);

    // Switch to Eliminated filter -> Metrotown appears & tap zooms
    await tester.tap(find.text('Eliminated (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Metrotown Station'), findsOneWidget);
    await tester.tap(find.text('Metrotown Station'));
    expect(zoomedHub?.hubId, 'hub_metrotown');
  });

  test('buildWhatIfMapOverlays renders Start pin A alone and adds End + bisector once B is placed', () {
    const start = LatLng(49.2858, -123.1117);
    const end = LatLng(49.2256, -123.0039);

    final onlyStart = buildWhatIfMapOverlays(
      seekerPin: start,
      thermStart: start,
      thermEnd: null,
    );
    expect(onlyStart.markers.length, 1);
    expect(onlyStart.markers.first.markerId.value, 'what_if_therm_start');
    expect(onlyStart.polylines, isEmpty);

    final both = buildWhatIfMapOverlays(
      seekerPin: start,
      thermStart: start,
      thermEnd: end,
    );
    expect(both.markers.length, 2);
    expect(both.polylines.length, 2);
    expect(
      formatWhatIfThermDistance(start, end, 'metric'),
      contains('km'),
    );
  });
}
