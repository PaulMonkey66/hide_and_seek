import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:hide_and_seek/features/gameplay/map/game_map_widget.dart';

void main() {
  late String rawMapStyleJson;
  late List<dynamic> decodedMapStyle;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
    rawMapStyleJson = await rootBundle.loadString(kUnclutteredMapStyleAsset);
    decodedMapStyle = jsonDecode(rawMapStyleJson) as List<dynamic>;
  });

  Map<String, dynamic>? findRule(String featureType, {String? elementType}) {
    for (final item in decodedMapStyle) {
      final map = item as Map<String, dynamic>;
      if (map['featureType'] == featureType &&
          (elementType == null || map['elementType'] == elementType)) {
        return map;
      }
    }
    return null;
  }

  String? stylerValue(Map<String, dynamic>? rule, String key) {
    if (rule == null) return null;
    final stylers = rule['stylers'] as List<dynamic>?;
    if (stylers == null) return null;
    for (final entry in stylers) {
      final styler = entry as Map<String, dynamic>;
      if (styler.containsKey(key)) {
        return styler[key]?.toString();
      }
    }
    return null;
  }

  group('Jet Lag Cartographic Map Style', () {
    test('uses Jet Lag water, land, and road colors', () {
      expect(decodedMapStyle, isNotEmpty);
      expect(
        stylerValue(findRule('water', elementType: 'geometry'), 'color'),
        '#9EC6DC',
      );
      expect(
        stylerValue(findRule('landscape', elementType: 'geometry'), 'color'),
        '#F5F7F8',
      );
      expect(
        stylerValue(findRule('road', elementType: 'geometry'), 'color'),
        '#D9C9A3',
      );
    });

    test('hides cluttering Google POI categories', () {
      const hiddenPoiFeatures = [
        'poi.business',
        'poi.attraction',
        'poi.government',
        'poi.medical',
        'poi.place_of_worship',
        'poi.school',
        'poi.sports_complex',
      ];
      for (final feature in hiddenPoiFeatures) {
        expect(
          stylerValue(findRule(feature), 'visibility'),
          'off',
          reason: '$feature must have visibility: off',
        );
      }
      expect(
        stylerValue(findRule('landscape', elementType: 'labels.icon'), 'visibility'),
        'off',
      );
      expect(
        stylerValue(
          findRule('landscape.natural', elementType: 'labels.icon'),
          'visibility',
        ),
        'off',
      );
      expect(
        stylerValue(
          findRule('administrative', elementType: 'geometry.fill'),
          'visibility',
        ),
        'off',
      );
      expect(
        stylerValue(
          findRule('administrative.land_parcel', elementType: 'geometry'),
          'visibility',
        ),
        'off',
      );
      expect(
        stylerValue(
          findRule('landscape.natural.landcover', elementType: 'geometry'),
          'color',
        ),
        '#F2F6F7',
      );
    });
  });

  testWidgets('GameMapWidget configures Metro Vancouver and disables Street View', (
    tester,
  ) async {
    GameMapSurfaceConfig? capturedConfig;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          unclutteredMapStyleProvider.overrideWith((ref) => rawMapStyleJson),
          gameMapSurfaceBuilderProvider.overrideWithValue((context, config) {
            capturedConfig = config;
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

    expect(capturedConfig, isNotNull);
    expect(capturedConfig!.initialCenter, const LatLng(49.2827, -123.1207));
    expect(capturedConfig!.initialZoom, 11.8);
    expect(capturedConfig!.streetViewDisabled, isTrue);
    expect(capturedConfig!.mapStyleJson, contains('#9EC6DC'));

    expect(find.text('METRO VANCOUVER TRANSIT GRID'), findsOneWidget);
    expect(find.text('ETA: OFF'), findsOneWidget);
    await tester.tap(find.text('ETA: OFF'));
    await tester.pumpAndSettle();
    expect(find.text('ETA: ON'), findsOneWidget);
    expect(find.text('STREET VIEW DISABLED • BASE STYLE'), findsOneWidget);
    expect(find.text('Mock GoogleMap Surface'), findsOneWidget);

    await tester.tap(find.byTooltip('Recenter on Metro Vancouver'));
    await tester.pump();
  });
}
