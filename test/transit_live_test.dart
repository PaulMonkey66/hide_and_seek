import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:hide_and_seek/core/models/transit_data.dart';
import 'package:hide_and_seek/features/gameplay/transit/eta_toggle_provider.dart';
import 'package:hide_and_seek/features/gameplay/transit/stop_details_sheet.dart';
import 'package:hide_and_seek/features/gameplay/transit/transit_live_models.dart';
import 'package:hide_and_seek/features/gameplay/transit/transit_live_service.dart';

class _FakeTransitLiveService implements TransitLiveService {
  int departuresCalls = 0;
  int etaCalls = 0;

  @override
  Future<LatLng> getCurrentLocation() async =>
      const LatLng(49.2859, -123.1115);

  @override
  Future<StopDeparturesResponse> getStopDepartures({
    required TransitHub hub,
    String regionId = 'lower_mainland_bc',
    int limit = 12,
  }) async {
    departuresCalls += 1;
    final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return StopDeparturesResponse(
      regionId: regionId,
      fetchedAtEpochSec: nowSec,
      fromCache: true,
      dailyApiCalls: 1,
      departures: [
        StopDeparture(
          stopId: '10865',
          routeId: '6771',
          routeShortName: 'SeaBus',
          routeLongName: 'Lonsdale Quay / Waterfront',
          colorHex: '#746661',
          tier: 'rail_ferry',
          headsign: 'Waterfront',
          departureEpochSec: nowSec + 240,
          minutesUntil: 4,
          isRealtime: true,
        ),
        StopDeparture(
          stopId: '10865',
          routeId: '30053',
          routeShortName: 'Expo',
          routeLongName: 'Expo Line',
          colorHex: '#0033A0',
          tier: 'rail_ferry',
          headsign: 'King George',
          departureEpochSec: nowSec + 600,
          minutesUntil: 10,
          isRealtime: false,
        ),
      ],
      alerts: const [
        TransitServiceAlert(
          id: 'alert_1',
          headerText: 'Lonsdale Quay Elevator Notice',
          descriptionText: 'Use west concourse elevator for platform access.',
        ),
      ],
    );
  }

  @override
  Future<TransitEtaResult> getTransitEta({
    required LatLng origin,
    required TransitHub destination,
  }) async {
    etaCalls += 1;
    return const TransitEtaResult(
      durationSec: 1260,
      durationText: '21 min',
      distanceMeters: 4200,
      cached: false,
      legs: [
        TransitEtaLeg(mode: 'WALK', durationMin: 3, distanceMeters: 210),
        TransitEtaLeg(
          mode: 'TRANSIT',
          durationMin: 12,
          distanceMeters: 3800,
          lineShortName: 'SeaBus',
          lineColorHex: '#746661',
        ),
      ],
    );
  }
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  const sampleHub = TransitHub(
    hubId: 'stn_99958',
    name: 'Lonsdale Quay Station',
    nameLength: 21,
    lat: 49.3100,
    lng: -123.0810,
    childStopIds: ['10865', '10866'],
    routeIds: ['6771', '38311'],
    routeShortNames: ['SeaBus', 'R2'],
    tiers: [TransitTier.railFerry, TransitTier.rapidBus],
    primaryTier: TransitTier.railFerry,
    peakOnly: false,
  );

  testWidgets(
    'StopDetailsSheet renders future departures, alerts, and hides ETA button when OFF',
    (tester) async {
      final fakeService = _FakeTransitLiveService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            transitLiveServiceProvider.overrideWithValue(fakeService),
          ],
          child: const MaterialApp(
            home: Scaffold(body: StopDetailsSheet(hub: sampleHub)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(fakeService.departuresCalls, 1);
      expect(fakeService.etaCalls, 0);

      expect(find.text('Lonsdale Quay Station'), findsOneWidget);
      expect(find.text('1 Alert'), findsOneWidget);
      expect(find.text('Lonsdale Quay Elevator Notice'), findsNothing);
      expect(find.text('Waterfront'), findsOneWidget);
      expect(find.text('In 4 min'), findsOneWidget);
      expect(find.text('RT'), findsOneWidget);
      expect(find.text('SCHED'), findsOneWidget);

      // ETA toggle is OFF by default -> CTA button must NOT appear.
      expect(find.text('Transit ETA from Here'), findsNothing);

      // Tapping the compact Alert badge opens the full alert details dialog.
      await tester.tap(find.text('1 Alert'));
      await tester.pumpAndSettle();

      expect(find.text('Lonsdale Quay Elevator Notice'), findsOneWidget);
      expect(
        find.text('Use west concourse elevator for platform access.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Close').last);
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'StopDetailsSheet shows Transit ETA button when toggled ON and displays legs',
    (tester) async {
      final fakeService = _FakeTransitLiveService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            transitLiveServiceProvider.overrideWithValue(fakeService),
            etaEnabledProvider.overrideWith((ref) => true),
          ],
          child: const MaterialApp(
            home: Scaffold(body: StopDetailsSheet(hub: sampleHub)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Transit ETA from Here'), findsOneWidget);
      await tester.tap(find.text('Transit ETA from Here'));
      await tester.pumpAndSettle();

      expect(fakeService.etaCalls, 1);
      expect(find.text('21 min'), findsOneWidget);
      expect(find.text('Walk 3m'), findsOneWidget);
      expect(find.text('SeaBus 12m'), findsOneWidget);
    },
  );

  testWidgets(
    'StopDetailsSheet renders primary lock action when provided and triggers callback on tap',
    (tester) async {
      final fakeService = _FakeTransitLiveService();
      var lockedPressed = false;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            transitLiveServiceProvider.overrideWithValue(fakeService),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: StopDetailsSheet(
                hub: sampleHub,
                primaryActionLabel: 'Lock as Hiding Zone (500 m)',
                onPrimaryAction: () => lockedPressed = true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('stop_sheet_primary_action')), findsOneWidget);
      expect(find.text('Lock as Hiding Zone (500 m)'), findsOneWidget);
      await tester.tap(find.byKey(const Key('stop_sheet_primary_action')));
      await tester.pumpAndSettle();
      expect(lockedPressed, isTrue);
    },
  );
}
