import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:hide_and_seek/core/models/poi_item.dart';
import 'package:hide_and_seek/core/models/region_data.dart';
import 'package:hide_and_seek/core/models/transit_data.dart';

void main() {
  test('RegionData deserializes boundaries, landmasses, grid, and POIs cleanly', () {
    final sampleJson = {
      'schemaVersion': 1,
      'regionId': 'lower_mainland_bc',
      'name': 'Lower Mainland, BC',
      'country': 'CA',
      'storagePath': 'regions/lower_mainland_bc/gtfs_normalized.json',
      'updatedAtUtc': '2026-12-15T04:25:00Z',
      'elevationGrid': {
        'minLat': 49.0,
        'maxLat': 49.45,
        'minLng': -123.38,
        'maxLng': -122.4,
        'rows': 2,
        'cols': 2,
        'valuesM': [0.0, 100.0, 200.0, 300.0],
      },
      'municipalities': [
        {
          'id': 'muni_vancouver',
          'name': 'Vancouver',
          'adminLevel': 8,
          'osmId': 'relation/1852574',
          'isElectoralArea': false,
          'center': {'lat': 49.25, 'lng': -123.12},
          'bbox': {
            'minLat': 49.19,
            'maxLat': 49.31,
            'minLng': -123.22,
            'maxLng': -123.02,
          },
          'rings': [
            {
              'pts': [49.20, -123.20, 49.30, -123.20, 49.30, -123.03],
            },
          ],
        },
        {
          'id': 'muni_university_endowment_lands',
          'name': 'University Endowment Lands',
          'adminLevel': 8,
          'osmId': 'relation/999',
          'isElectoralArea': true,
          'center': {'lat': 49.26, 'lng': -123.24},
          'bbox': {
            'minLat': 49.24,
            'maxLat': 49.28,
            'minLng': -123.27,
            'maxLng': -123.22,
          },
          'rings': [
            {
              'pts': [49.24, -123.26, 49.27, -123.26, 49.27, -123.22],
            },
          ],
        },
      ],
      'neighborhoods': [
        {
          'id': 'nbhd_kitsilano',
          'name': 'Kitsilano',
          'adminLevel': 10,
          'parentMunicipality': 'Vancouver',
          'center': {'lat': 49.268, 'lng': -123.168},
          'bbox': {
            'minLat': 49.25,
            'maxLat': 49.28,
            'minLng': -123.19,
            'maxLng': -123.14,
          },
          'rings': [
            {
              'pts': [49.25, -123.18, 49.27, -123.18, 49.27, -123.15],
            },
          ],
        },
      ],
      'landmasses': [
        {
          'id': 'landmass_sea_island',
          'name': 'Sea Island',
          'osmId': 'relation/7172191',
          'isMainlandFallback': false,
          'center': {'lat': 49.19, 'lng': -123.17},
          'bbox': {
            'minLat': 49.17,
            'maxLat': 49.22,
            'minLng': -123.21,
            'maxLng': -123.13,
          },
          'rings': [
            {
              'pts': [49.18, -123.20, 49.21, -123.20, 49.21, -123.14],
            },
          ],
        },
      ],
      'defaultPois': [
        {
          'id': 'poi_yvr',
          'category': 'commercial_airport',
          'name': 'Vancouver International Airport (YVR)',
          'lat': 49.1947,
          'lng': -123.1839,
          'osmId': 'way/1234',
          'active': true,
          'elevationM': 4.0,
        },
        {
          'id': 'poi_aquarium',
          'category': 'aquarium',
          'name': 'Vancouver Aquarium',
          'lat': 49.3008,
          'lng': -123.1308,
          'osmId': 'way/5678',
          'active': true,
          'elevationM': 12.0,
        },
      ],
    };

    final decoded = jsonDecode(jsonEncode(sampleJson)) as Map<String, dynamic>;
    final region = RegionData.fromJson(decoded);

    expect(region.officialMunicipalities, hasLength(1));
    expect(region.officialMunicipalities.first.name, 'Vancouver');
    expect(region.neighborhoods, hasLength(1));
    expect(region.neighborhoods.first.parentMunicipality, 'Vancouver');
    expect(region.landmasses, hasLength(1));
    expect(region.poisByCategory[PoiCategory.commercialAirport], hasLength(1));
    expect(region.poisByCategory[PoiCategory.aquarium], hasLength(1));

    final bounds = region.officialMunicipalities.first.bbox.toLatLngBounds();
    expect(bounds.southwest, const LatLng(49.19, -123.22));
    expect(bounds.northeast, const LatLng(49.31, -123.02));

    expect(region.elevationGrid.sampleElevationM(49.0, -123.38), 0.0);
    expect(region.elevationGrid.sampleElevationM(49.45, -122.4), 300.0);
    expect(region.elevationGrid.sampleElevationM(49.225, -122.89), 150.0);

    final roundTrip = RegionData.fromJson(region.toJson());
    expect(roundTrip.summaryLabel, contains('1 municipalities'));
    expect(roundTrip.summaryLabel, contains('2 POIs'));
  });

  test('TransitHub deserializes optional elevationM cleanly', () {
    final hub = TransitHub.fromJson({
      'hubId': 'stn_waterfront',
      'name': 'Waterfront Station',
      'nameLength': 18,
      'lat': 49.2859,
      'lng': -123.1115,
      'childStopIds': ['11234'],
      'routeIds': ['30053'],
      'routeShortNames': ['Expo Line'],
      'tiers': ['rail_ferry'],
      'primaryTier': 'rail_ferry',
      'peakOnly': false,
      'elevationM': 14.5,
    });
    expect(hub.elevationM, 14.5);
  });
}
