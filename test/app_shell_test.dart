import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hide_and_seek/app/platform_guards.dart';
import 'package:hide_and_seek/main.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('PlatformGuards', () {
    test('redirects /play routes on Web to Curator Studio', () {
      expect(
        PlatformGuards.redirectForLocation('/play/map', overrideIsWeb: true),
        '/curator/areas?blocked=live_play',
      );
      expect(
        PlatformGuards.redirectForLocation('/', overrideIsWeb: true),
        '/curator/areas',
      );
      expect(
        PlatformGuards.redirectForLocation(
          '/curator/cards',
          overrideIsWeb: true,
        ),
        isNull,
      );
    });

    test('allows /play routes on Mobile', () {
      expect(
        PlatformGuards.redirectForLocation('/play/map', overrideIsWeb: false),
        isNull,
      );
      expect(
        PlatformGuards.redirectForLocation('/', overrideIsWeb: false),
        '/play/home',
      );
    });
  });

  testWidgets('Mobile shell navigates across all 5 tabs and shows version', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const ProviderScope(child: HideAndSeekApp(overrideIsWeb: false)),
    );
    await tester.pumpAndSettle();

    expect(find.text('HIDE'), findsOneWidget);
    expect(find.text('SEEK'), findsOneWidget);
    expect(find.text('SIGNED IN AS DEV PLAYER'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('v0.1.0+1'), 150);
    expect(find.text('v0.1.0+1'), findsOneWidget);

    await tester.tap(find.text('Live Map'));
    await tester.pumpAndSettle();
    expect(find.text('Google Map Placeholder — Step 5'), findsOneWidget);

    await tester.tap(find.text('Questions'));
    await tester.pumpAndSettle();
    expect(find.text('MATCHING'), findsOneWidget);
    expect(find.text('MEASURING'), findsOneWidget);
    expect(find.text('THERMOMETER'), findsOneWidget);
    expect(find.text('RADAR'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('PHOTOS'), 200);
    expect(find.text('TENTACLES'), findsOneWidget);
    expect(find.text('PHOTOS'), findsOneWidget);

    await tester.tap(find.text('Deck'));
    await tester.pumpAndSettle();
    expect(find.text('6-SLOT HAND TRAY PREVIEW (STEP 17)'), findsOneWidget);
    expect(find.text('SLOT 1'), findsOneWidget);
    expect(find.text('SLOT 6'), findsOneWidget);

    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('00:00:00'), findsOneWidget);
  });

  testWidgets('Web Curator shell navigates 3 routes cleanly', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const ProviderScope(child: HideAndSeekApp(overrideIsWeb: true)),
    );
    await tester.pumpAndSettle();

    expect(find.text('CURATOR STUDIO (WEB)'), findsOneWidget);
    expect(find.text('AREA PACK CURATOR STUDIO'), findsOneWidget);
    expect(find.text('v0.1.0+1'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.style_outlined));
    await tester.pumpAndSettle();
    expect(find.text('CARD PACK EDITOR'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.replay_circle_filled_outlined));
    await tester.pumpAndSettle();
    expect(find.text('REPLAYS & STATS ARCHIVE'), findsOneWidget);
  });
}
