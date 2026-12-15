import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hide_and_seek/core/models/transit_data.dart';
import 'package:hide_and_seek/features/gameplay/map/game_map_widget.dart';
import 'package:hide_and_seek/features/gameplay/map/gtfs_repository.dart';

class _FakeGtfsRepository implements GtfsRepository {
  _FakeGtfsRepository(this.dataset);

  final GtfsDataset dataset;

  @override
  Future<GtfsDataset> loadLowerMainland() async => dataset;
}

void main() {
  late String preloadedMapStyle;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
    preloadedMapStyle = await rootBundle.loadString(kUnclutteredMapStyleAsset);
  });

  final samplePayload = {
    'schemaVersion': 1,
    'regionId': 'lower_mainland_bc',
    'displayName': 'Lower Mainland, BC',
    'attribution':
        'Route and arrival data used in this product or service is provided by permission of TransLink.',
    'generatedAtUtc': '2026-12-15T04:10:00Z',
    'routes': [
      {
        'routeId': '30053',
        'shortName': 'Expo Line',
        'longName': 'Expo Line',
        'tier': 'rail_ferry',
        'colorHex': '#0033A0',
        'peakOnly': false,
        'polylines': [
          [
            [49.2859, -123.1115],
            [49.2625, -123.0691],
          ],
        ],
      },
      {
        'routeId': '6770',
        'shortName': 'WCE',
        'longName': 'West Coast Express',
        'tier': 'wce',
        'colorHex': '#87189D',
        'peakOnly': true,
        'polylines': <List<List<double>>>[],
      },
    ],
    'hubs': [
      {
        'hubId': 'stn_12034',
        'name': 'Waterfront Station',
        'nameLength': 18,
        'lat': 49.2859,
        'lng': -123.1115,
        'childStopIds': ['11234', '11235'],
        'routeIds': ['30053', '6770'],
        'routeShortNames': ['Expo Line', 'WCE'],
        'tiers': ['rail_ferry', 'wce'],
        'primaryTier': 'rail_ferry',
        'peakOnly': false,
      },
      {
        'hubId': 'stn_99917',
        'name': 'Commercial-Broadway Station',
        'nameLength': 27,
        'lat': 49.2625,
        'lng': -123.0691,
        'childStopIds': ['10374'],
        'routeIds': ['30053'],
        'routeShortNames': ['Expo Line'],
        'tiers': ['rail_ferry'],
        'primaryTier': 'rail_ferry',
        'peakOnly': false,
      },
      {
        'hubId': 'stn_51001',
        'name': 'Port Coquitlam Station',
        'nameLength': 22,
        'lat': 49.2626,
        'lng': -122.7745,
        'childStopIds': ['51002'],
        'routeIds': ['6770'],
        'routeShortNames': ['WCE'],
        'tiers': ['wce'],
        'primaryTier': 'wce',
        'peakOnly': true,
      },
    ],
  };

  test('GtfsDataset deserializes routes, railFerry hubs, and peakOnly WCE', () {
    final decoded =
        jsonDecode(jsonEncode(samplePayload)) as Map<String, dynamic>;
    final dataset = GtfsDataset.fromJson(decoded);

    expect(dataset.regionId, 'lower_mainland_bc');
    expect(dataset.railFerryHubs, hasLength(2));
    expect(dataset.railFerryRoutes, hasLength(1));
    expect(dataset.railFerryRoutes.first.color, const Color(0xFF0033A0));
    expect(dataset.hubs[0].nameLength, 'Waterfront Station'.length);
    expect(dataset.hubs[2].primaryTier, TransitTier.wce);
    expect(dataset.hubs[2].peakOnly, isTrue);
  });

  testWidgets('GameMapWidget toggles SkyTrain + SeaBus overlay cleanly', (
    tester,
  ) async {
    final dataset = GtfsDataset.fromJson(samplePayload);
    GameMapSurfaceConfig? latestConfig;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          unclutteredMapStyleProvider.overrideWith((ref) => preloadedMapStyle),
          gtfsRepositoryProvider.overrideWithValue(_FakeGtfsRepository(dataset)),
          gameMapSurfaceBuilderProvider.overrideWithValue((context, config) {
            latestConfig = config;
            return const ColoredBox(
              color: Color(0xFF9EC6DC),
              child: Center(child: Text('Mock GoogleMap Surface')),
            );
          }),
        ],
        child: const MaterialApp(home: Scaffold(body: GameMapWidget())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('SKYTRAIN + SEABUS: OFF'), findsOneWidget);
    expect(latestConfig!.markers, isEmpty);
    expect(latestConfig!.polylines, isEmpty);

    await tester.tap(find.text('SKYTRAIN + SEABUS: OFF'));
    await tester.pumpAndSettle();

    expect(find.text('SKYTRAIN + SEABUS: 2'), findsOneWidget);
    expect(find.text('Data provided by permission of TransLink'), findsOneWidget);
    expect(latestConfig!.markers, hasLength(2));
    expect(latestConfig!.polylines, hasLength(1));
    expect(
      latestConfig!.markers.map((m) => m.infoWindow.title),
      containsAll(['Waterfront Station', 'Commercial-Broadway Station']),
    );
    expect(latestConfig!.polylines.first.points, hasLength(2));
  });
}
