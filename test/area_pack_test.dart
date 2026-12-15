import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:hide_and_seek/app/design_tokens.dart';
import 'package:hide_and_seek/core/models/area_pack.dart';
import 'package:hide_and_seek/core/models/poi_item.dart';
import 'package:hide_and_seek/core/models/region_data.dart';
import 'package:hide_and_seek/core/models/transit_data.dart';
import 'package:hide_and_seek/core/models/user_profile.dart';
import 'package:hide_and_seek/core/utils/geo_polygon_utils.dart';
import 'package:hide_and_seek/features/area_packs/area_pack_picker_screen.dart';
import 'package:hide_and_seek/features/area_packs/area_pack_repository.dart';
import 'package:hide_and_seek/features/area_packs/curator/area_curator_screen.dart';
import 'package:hide_and_seek/features/area_packs/region_repository.dart';
import 'package:hide_and_seek/features/auth/auth_provider.dart';
import 'package:hide_and_seek/features/gameplay/map/game_map_widget.dart';
import 'package:hide_and_seek/features/gameplay/map/gtfs_repository.dart';
import 'package:hide_and_seek/features/gameplay/map/map_dot_icons.dart';
import 'package:hide_and_seek/features/gameplay/map/station_viewport_filter.dart';

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository(this._profile);

  final UserProfile _profile;

  @override
  Stream<UserProfile?> watchSignedInUser() => Stream.value(_profile);

  @override
  Future<UserProfile> signInWithGoogle() async => _profile;

  @override
  Future<UserProfile> signInWithApple() async => _profile;

  @override
  Future<void> signOut() async {}
}

class _FakeRegionRepository implements RegionRepository {
  _FakeRegionRepository(this.region);

  final RegionData region;

  @override
  Future<RegionData?> loadRegion(String regionId) async => region;
}

class _FakeGtfsRepository implements GtfsRepository {
  _FakeGtfsRepository(this.dataset);

  final GtfsDataset dataset;

  @override
  Future<GtfsDataset> loadLowerMainland() async => dataset;
}

class _FakeAreaPackRepository implements AreaPackRepository {
  _FakeAreaPackRepository([List<AreaPack>? initial])
    : _packs = List<AreaPack>.from(initial ?? const <AreaPack>[]);

  final List<AreaPack> _packs;
  final StreamController<List<AreaPack>> _controller =
      StreamController<List<AreaPack>>.broadcast();

  void _emit() {
    if (!_controller.isClosed) {
      _controller.add(List<AreaPack>.unmodifiable(_packs));
    }
  }

  @override
  Stream<List<AreaPack>> watchUserPacks(String ownerUid) async* {
    yield List<AreaPack>.unmodifiable(
      _packs.where((p) => p.ownerUid == ownerUid),
    );
    yield* _controller.stream.map(
      (list) => List<AreaPack>.unmodifiable(
        list.where((p) => p.ownerUid == ownerUid),
      ),
    );
  }

  @override
  Future<AreaPack> savePack(AreaPack pack) async {
    final saved = pack.copyWith(
      id: pack.id.isEmpty ? 'pack_${_packs.length + 1}' : pack.id,
      updatedAt: DateTime(2026, 12, 14),
    );
    final idx = _packs.indexWhere((p) => p.id == saved.id);
    if (idx >= 0) {
      _packs[idx] = saved;
    } else {
      _packs.insert(0, saved);
    }
    _emit();
    return saved;
  }

  @override
  Future<AreaPack> duplicatePack(AreaPack source, {required String ownerUid}) {
    final copy = source.copyWith(
      id: 'copy_${_packs.length + 1}',
      ownerUid: ownerUid,
      name: '${source.name} (Copy)',
    );
    return savePack(copy);
  }

  @override
  Future<void> deletePack(String packId) async {
    _packs.removeWhere((p) => p.id == packId);
    _emit();
  }

  void dispose() => _controller.close();
}

RegionData _buildSampleRegion() {
  const nsBox = GeoRing(
    points: [
      LatLng(49.30, -123.20),
      LatLng(49.38, -123.20),
      LatLng(49.38, -123.02),
      LatLng(49.30, -123.02),
    ],
  );
  const vanBox = GeoRing(
    points: [
      LatLng(49.20, -123.22),
      LatLng(49.29, -123.22),
      LatLng(49.29, -123.03),
      LatLng(49.20, -123.03),
    ],
  );
  const bbyBox = GeoRing(
    points: [
      LatLng(49.20, -123.02),
      LatLng(49.29, -123.02),
      LatLng(49.29, -122.90),
      LatLng(49.20, -122.90),
    ],
  );
  return RegionData(
    regionId: 'lower_mainland_bc',
    name: 'Lower Mainland, BC',
    country: 'CA',
    storagePath: 'regions/lower_mainland_bc/gtfs_normalized.json',
    updatedAtUtc: '2026-12-15T04:25:00Z',
    elevationGrid: const ElevationGrid(
      minLat: 49.0,
      maxLat: 49.45,
      minLng: -123.38,
      maxLng: -122.4,
      rows: 2,
      cols: 2,
      valuesM: [0.0, 100.0, 200.0, 300.0],
    ),
    municipalities: const [
      AdminBoundary(
        id: 'muni_north_vancouver',
        name: 'North Vancouver',
        adminLevel: 8,
        center: LatLng(49.32, -123.07),
        bbox: GeoBounds(minLat: 49.30, maxLat: 49.38, minLng: -123.20, maxLng: -123.02),
        rings: [nsBox],
      ),
      AdminBoundary(
        id: 'muni_vancouver',
        name: 'Vancouver',
        adminLevel: 8,
        center: LatLng(49.25, -123.12),
        bbox: GeoBounds(minLat: 49.20, maxLat: 49.29, minLng: -123.22, maxLng: -123.03),
        rings: [vanBox],
      ),
      AdminBoundary(
        id: 'muni_burnaby',
        name: 'Burnaby',
        adminLevel: 8,
        center: LatLng(49.25, -122.96),
        bbox: GeoBounds(minLat: 49.20, maxLat: 49.29, minLng: -123.02, maxLng: -122.90),
        rings: [bbyBox],
      ),
    ],
    neighborhoods: const <AdminBoundary>[],
    landmasses: const [
      LandmassPolygon(
        id: 'landmass_mainland',
        name: 'Mainland',
        isMainlandFallback: true,
        center: LatLng(49.25, -123.0),
        bbox: GeoBounds(minLat: 49.0, maxLat: 49.5, minLng: -123.4, maxLng: -122.4),
        rings: <GeoRing>[],
      ),
    ],
    defaultPois: const [
      PoiItem(
        id: 'poi_lonsdale_museum',
        category: PoiCategory.museum,
        name: 'MONOVA Museum',
        lat: 49.312,
        lng: -123.079,
      ),
      PoiItem(
        id: 'poi_yvr',
        category: PoiCategory.commercialAirport,
        name: 'Vancouver International Airport (YVR)',
        lat: 49.1947,
        lng: -123.1839,
      ),
    ],
  );
}

GtfsDataset _buildSampleGtfs() {
  return const GtfsDataset(
    regionId: 'lower_mainland_bc',
    displayName: 'Lower Mainland, BC',
    attribution: 'TransLink',
    generatedAtUtc: '2026-12-15T04:10:00Z',
    routes: <TransitRouteLine>[],
    hubs: [
      TransitHub(
        hubId: 'stn_lonsdale',
        name: 'Lonsdale Quay Station',
        nameLength: 21,
        lat: 49.310,
        lng: -123.081,
        childStopIds: ['10865'],
        routeIds: ['6771'],
        routeShortNames: ['SeaBus'],
        tiers: [TransitTier.railFerry],
        primaryTier: TransitTier.railFerry,
        peakOnly: false,
      ),
      TransitHub(
        hubId: 'stn_waterfront',
        name: 'Waterfront Station',
        nameLength: 18,
        lat: 49.2859,
        lng: -123.1115,
        childStopIds: ['11234'],
        routeIds: ['30053'],
        routeShortNames: ['Expo Line'],
        tiers: [TransitTier.railFerry],
        primaryTier: TransitTier.railFerry,
        peakOnly: false,
      ),
    ],
  );
}

void main() {
  late String preloadedMapStyle;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
    preloadedMapStyle = await rootBundle.loadString(kUnclutteredMapStyleAsset);
  });

  group('GeoPolygonUtils & AreaPack Models', () {
    test('pointInRing, isPointPlayable, bounds, area & Scale Advisor', () {
      const outer = GeoRing(
        points: [
          LatLng(49.30, -123.20),
          LatLng(49.38, -123.20),
          LatLng(49.38, -123.02),
          LatLng(49.30, -123.02),
        ],
      );
      const hole = GeoRing(
        points: [
          LatLng(49.32, -123.12),
          LatLng(49.34, -123.12),
          LatLng(49.34, -123.08),
          LatLng(49.32, -123.08),
        ],
      );

      expect(
        isPointPlayable(
          const LatLng(49.31, -123.05),
          playableRings: const [outer],
          excludedRings: const [hole],
        ),
        isTrue,
      );
      expect(
        isPointPlayable(
          const LatLng(49.33, -123.10),
          playableRings: const [outer],
          excludedRings: const [hole],
        ),
        isFalse,
      );
      expect(
        isPointPlayable(
          const LatLng(49.25, -123.10),
          playableRings: const [outer],
          excludedRings: const [hole],
        ),
        isFalse,
      );

      final bounds = computeBoundsForRings(const [outer])!;
      expect(bounds.minLat, 49.30);
      expect(bounds.maxLat, 49.38);
      expect(estimateRingsAreaSqKm(const [outer]), greaterThan(50.0));

      expect(suggestGameScale(stationCount: 55, areaSqKm: 120), GameScale.small);
      expect(suggestGameScale(stationCount: 220, areaSqKm: 250), GameScale.medium);
      expect(suggestGameScale(stationCount: 1200, areaSqKm: 2500), GameScale.large);
    });

    test('AreaPackTemplates & JSON round-trip cover the 3 starter packs', () {
      final region = _buildSampleRegion();
      final gtfs = _buildSampleGtfs();

      final ns = AreaPackTemplates.northShoreOnly(
        ownerUid: 'u1',
        region: region,
        gtfs: gtfs,
      );
      final van = AreaPackTemplates.vancouverOnly(
        ownerUid: 'u1',
        region: region,
        gtfs: gtfs,
      );
      final metro = AreaPackTemplates.metroVancouver(
        ownerUid: 'u1',
        region: region,
        gtfs: gtfs,
      );

      expect(ns.name, 'North Shore Only');
      expect(ns.cachedStationCount, 1);
      expect(ns.cachedBounds!.minLat, 49.30);
      expect(van.name, 'Vancouver Only');
      expect(van.cachedStationCount, 1);
      expect(metro.name, 'Metro Vancouver');
      expect(metro.selectedMunicipalityIds, hasLength(3));
      expect(metro.cachedStationCount, 2);

      final decoded = AreaPack.fromJson(
        jsonDecode(jsonEncode(ns.toJson())) as Map<String, dynamic>,
      );
      expect(decoded.name, 'North Shore Only');
      expect(decoded.cachedBounds!.maxLat, 49.38);
      expect(decoded.pois.length, ns.pois.length);
    });

    test('filterStationsForCamera implements Option B zoom tiers and Mountain Hwy reveal', () {
      final manyStops = <TransitHub>[
        const TransitHub(
          hubId: 'stn_seabus',
          name: 'Lonsdale Quay Station',
          nameLength: 21,
          lat: 49.310,
          lng: -123.081,
          childStopIds: [],
          routeIds: ['6771'],
          routeShortNames: ['SeaBus'],
          tiers: [TransitTier.railFerry],
          primaryTier: TransitTier.railFerry,
          peakOnly: false,
        ),
        const TransitHub(
          hubId: 'hub_r2',
          name: 'Phibbs Exchange',
          nameLength: 15,
          lat: 49.305,
          lng: -123.028,
          childStopIds: [],
          routeIds: ['38311'],
          routeShortNames: ['R2'],
          tiers: [TransitTier.rapidBus],
          primaryTier: TransitTier.rapidBus,
          peakOnly: false,
        ),
      ];

      // Add 350 FTN bus stops alphabetically ahead of Mountain Hwy (plus Mountain Hwy stops).
      for (var i = 0; i < 350; i++) {
        manyStops.add(
          TransitHub(
            hubId: 'bus_a_$i',
            name: 'Aardvark St @ $i Ave',
            nameLength: 19,
            lat: 49.325,
            lng: -123.160,
            childStopIds: const [],
            routeIds: const ['240'],
            routeShortNames: const ['240'],
            tiers: const [TransitTier.ftnBus],
            primaryTier: TransitTier.ftnBus,
            peakOnly: false,
          ),
        );
      }
      manyStops.add(
        const TransitHub(
          hubId: 'bus_mtn_coleman',
          name: 'Mountain Hwy @ Coleman St',
          nameLength: 25,
          lat: 49.3508,
          lng: -123.0377,
          childStopIds: [],
          routeIds: ['210'],
          routeShortNames: ['210'],
          tiers: [TransitTier.ftnBus],
          primaryTier: TransitTier.ftnBus,
          peakOnly: false,
        ),
      );

      // Zoomed out on Small North Shore pack: SeaBus + RapidBus visible, 351 FTN bus stops hidden.
      final zoomedOut = filterStationsForCamera(
        allStations: manyStops,
        zoom: 11.8,
        visibleRegion: null,
        packScale: GameScale.small,
      );
      expect(
        zoomedOut.visibleStations.map((h) => h.hubId),
        containsAll(['stn_seabus', 'hub_r2']),
      );
      expect(
        zoomedOut.visibleStations.any((h) => h.primaryTier == TransitTier.ftnBus),
        isFalse,
      );
      expect(zoomedOut.hiddenBusCount, 351);
      expect(zoomedOut.zoomHintText, 'Zoom in for 351 bus stops');

      // Zoomed into Mountain Hwy: Mountain Hwy stop past index 250 renders, far-west Aardvark stops excluded.
      final mtnViewport = LatLngBounds(
        southwest: const LatLng(49.345, -123.045),
        northeast: const LatLng(49.356, -123.030),
      );
      final zoomedInMtn = filterStationsForCamera(
        allStations: manyStops,
        zoom: 14.8,
        visibleRegion: mtnViewport,
        packScale: GameScale.small,
      );
      expect(
        zoomedInMtn.visibleStations.map((h) => h.hubId),
        ['bus_mtn_coleman'],
      );
      expect(zoomedInMtn.zoomHintText, isNull);
    });

    test('dotZoomBucketForZoom maps camera zoom across all 4 proportional buckets', () {
      expect(kLocalBusMinZoom, 13.5);
      expect(dotZoomBucketForZoom(10.8), MapDotZoomBucket.far);
      expect(dotZoomBucketForZoom(12.2), MapDotZoomBucket.mid);
      expect(dotZoomBucketForZoom(13.5), MapDotZoomBucket.near);
      expect(dotZoomBucketForZoom(15.2), MapDotZoomBucket.street);
    });
  });

  testWidgets(
    'AreaCuratorScreen auto-fits North Shore bounds, edits POIs, and saves',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final region = _buildSampleRegion();
      final gtfs = _buildSampleGtfs();
      final repo = _FakeAreaPackRepository();
      addTearDown(repo.dispose);
      final starter = AreaPackTemplates.northShoreOnly(
        ownerUid: 'u1',
        region: region,
        gtfs: gtfs,
      );

      GameMapSurfaceConfig? latestMapConfig;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            unclutteredMapStyleProvider.overrideWith((ref) => preloadedMapStyle),
            mapDotIconsProvider.overrideWith((ref) => MapDotIconSet.fallback()),
            regionRepositoryProvider.overrideWithValue(
              _FakeRegionRepository(region),
            ),
            gtfsRepositoryProvider.overrideWithValue(_FakeGtfsRepository(gtfs)),
            areaPackRepositoryProvider.overrideWithValue(repo),
            gameMapSurfaceBuilderProvider.overrideWithValue((context, config) {
              latestMapConfig = config;
              return const ColoredBox(
                color: Color(0xFF9EC6DC),
                child: Center(child: Text('Curator Map Surface')),
              );
            }),
          ],
          child: MaterialApp(home: AreaCuratorScreen(initialPack: starter)),
        ),
      );
      await tester.pumpAndSettle();

      expect(latestMapConfig?.initialBounds, isNotNull);
      expect(latestMapConfig!.initialBounds!.southwest.latitude, 49.30);
      expect(latestMapConfig!.initialBounds!.northeast.latitude, 49.38);
      expect(latestMapConfig!.polygons, isNotEmpty);

      await tester.tap(find.text('POIs'));
      await tester.pumpAndSettle();
      expect(find.text('MONOVA Museum'), findsOneWidget);

      await tester.tap(find.text('Add Custom POI'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'POI Name'),
        'Capilano Bridge Lookout',
      );
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(find.text('Capilano Bridge Lookout'), findsOneWidget);

      await tester.tap(find.text('SAVE PACK'));
      await tester.pumpAndSettle();

      final saved = await repo.watchUserPacks('u1').first;
      expect(saved, hasLength(1));
      expect(
        saved.first.pois.map((p) => p.name),
        contains('Capilano Bridge Lookout'),
      );
    },
  );

  testWidgets('AreaPackPickerScreen lists presets, clones pack, and previews bounds', (
    tester,
  ) async {
    final region = _buildSampleRegion();
    final gtfs = _buildSampleGtfs();
    final starter = AreaPackTemplates.northShoreOnly(
      ownerUid: 'u1',
      region: region,
      gtfs: gtfs,
    );
    final repo = _FakeAreaPackRepository([starter]);
    addTearDown(repo.dispose);
    const user = UserProfile(uid: 'u1', displayName: 'Scott', email: 's@e.com');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(_FakeAuthRepository(user)),
          regionRepositoryProvider.overrideWithValue(
            _FakeRegionRepository(region),
          ),
          gtfsRepositoryProvider.overrideWithValue(_FakeGtfsRepository(gtfs)),
          areaPackRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(
          home: AreaPackPickerScreen(isCuratorMode: false),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('North Shore Only'), findsWidgets);
    expect(find.text('Vancouver Only'), findsOneWidget);
    expect(find.text('Metro Vancouver'), findsOneWidget);

    await tester.tap(find.text('Clone'));
    await tester.pumpAndSettle();
    expect(find.text('North Shore Only (Copy)'), findsOneWidget);
  });

  testWidgets('AreaPackPreviewScreen Option 1C tier toggles enable Buses live', (
    tester,
  ) async {
    final region = _buildSampleRegion();
    const gtfsWithBus = GtfsDataset(
      regionId: 'lower_mainland_bc',
      displayName: 'Lower Mainland, BC',
      attribution: 'TransLink',
      generatedAtUtc: '2026-12-15T04:10:00Z',
      routes: <TransitRouteLine>[],
      hubs: [
        TransitHub(
          hubId: 'stn_waterfront',
          name: 'Waterfront Station',
          nameLength: 18,
          lat: 49.2859,
          lng: -123.1115,
          childStopIds: ['11234'],
          routeIds: ['30053'],
          routeShortNames: ['Expo Line'],
          tiers: [TransitTier.railFerry],
          primaryTier: TransitTier.railFerry,
          peakOnly: false,
        ),
        TransitHub(
          hubId: 'bus_broadway',
          name: 'W Broadway @ Cambie St',
          nameLength: 22,
          lat: 49.263,
          lng: -123.115,
          childStopIds: ['50221'],
          routeIds: ['009'],
          routeShortNames: ['9'],
          tiers: [TransitTier.ftnBus],
          primaryTier: TransitTier.ftnBus,
          peakOnly: false,
        ),
      ],
    );
    final vanPack = AreaPackTemplates.vancouverOnly(
      ownerUid: 'u1',
      region: region,
      gtfs: gtfsWithBus,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          unclutteredMapStyleProvider.overrideWith((ref) => preloadedMapStyle),
          mapDotIconsProvider.overrideWith((ref) => MapDotIconSet.fallback()),
          regionRepositoryProvider.overrideWithValue(
            _FakeRegionRepository(region),
          ),
          gtfsRepositoryProvider.overrideWithValue(
            _FakeGtfsRepository(gtfsWithBus),
          ),
          gameMapSurfaceBuilderProvider.overrideWithValue(
            (context, config) => const ColoredBox(color: Color(0xFF9EC6DC)),
          ),
        ],
        child: MaterialApp(home: AreaPackPreviewScreen(pack: vanPack)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('SkyTrain / SeaBus'), findsOneWidget);
    expect(find.text('RapidBus'), findsOneWidget);
    expect(find.text('Buses'), findsOneWidget);
    expect(find.textContaining('1/1 STOPS IN VIEW'), findsOneWidget);

    await tester.tap(find.text('Buses'));
    await tester.pumpAndSettle();

    expect(find.textContaining('1/2 STOPS IN VIEW'), findsOneWidget);
    expect(find.text('Zoom in for 1 bus stops'), findsOneWidget);
  });

  test(
    'buildAreaPackMapOverlays creates Fog-of-War mask with holes and subtle 1px municipality borders',
    () {
      final region = _buildSampleRegion();
      final gtfs = _buildSampleGtfs();
      final pack = AreaPackTemplates.vancouverOnly(
        ownerUid: 'u1',
        region: region,
        gtfs: gtfs,
      );
      final overlays = buildAreaPackMapOverlays(
        pack: pack,
        region: region,
        gtfs: gtfs,
        activeStations: pack.resolveActiveStations(region, gtfs),
        zoom: 13.0,
        visibleRegion: null,
        dotIcons: MapDotIconSet.fallback(),
      );
      final fogMask = overlays.polygons.firstWhere(
        (p) => p.polygonId.value == 'pack_fog_mask',
      );
      expect(fogMask.holes, isNotEmpty);
      expect(fogMask.strokeWidth, 0);
      expect(
        fogMask.fillColor.toARGB32(),
        JetLagColors.fogOfWarSlate.withValues(alpha: 0.30).toARGB32(),
      );

      final muniBorders = overlays.polygons
          .where((p) => p.polygonId.value.startsWith('pack_muni_border_'))
          .toList();
      expect(muniBorders, isNotEmpty);
      for (final border in muniBorders) {
        expect(border.fillColor, Colors.transparent);
        expect(border.strokeWidth, 1);
      }

      final perimeters = overlays.polylines
          .where((p) => p.polylineId.value.startsWith('pack_perimeter_'))
          .toList();
      expect(perimeters, isNotEmpty);
    },
  );

  test(
    'unionPlayableRings merges overlapping/nested municipality rings into 1 clean ring',
    () {
      const outer = GeoRing(
        points: [
          LatLng(49.29, -123.15),
          LatLng(49.38, -123.15),
          LatLng(49.38, -122.90),
          LatLng(49.29, -122.90),
        ],
      );
      const nested = GeoRing(
        points: [
          LatLng(49.30, -123.10),
          LatLng(49.33, -123.10),
          LatLng(49.33, -123.04),
          LatLng(49.30, -123.04),
        ],
      );

      final merged = unionPlayableRings(const [outer, nested]);
      expect(merged, hasLength(1));
      expect(merged.first.length, greaterThanOrEqualTo(4));
    },
  );
}
