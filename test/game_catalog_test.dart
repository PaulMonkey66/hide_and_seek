import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hide_and_seek/core/models/card_def.dart';
import 'package:hide_and_seek/core/models/question_def.dart';
import 'package:hide_and_seek/features/reference/reference_browser_screen.dart';
import 'package:hide_and_seek/features/reference/reference_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late GameCatalog preloadedCatalog;

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    preloadedCatalog = await ReferenceRepository().loadCatalog();
  });

  group('Seed JSON Catalog Integrity', () {
    test('loads exact official counts for all 80 questions and 180 cards', () async {
      final catalog = await ReferenceRepository().loadCatalog();

      expect(catalog.questions.length, 80);
      expect(catalog.optionalQuestions.length, 1);
      expect(
        catalog.questionsForCategory(QuestionCategory.matching).length,
        20,
      );
      expect(
        catalog.questionsForCategory(QuestionCategory.measuring).length,
        20,
      );
      expect(
        catalog.questionsForCategory(QuestionCategory.thermometer).length,
        4,
      );
      expect(catalog.questionsForCategory(QuestionCategory.radar).length, 10);
      expect(
        catalog.questionsForCategory(QuestionCategory.tentacles).length,
        8,
      );
      expect(catalog.questionsForCategory(QuestionCategory.photos).length, 18);

      expect(catalog.cards.length, 94);
      expect(catalog.totalCardCopies, 180);
      expect(catalog.baseCardCopies, 100);
      expect(catalog.expansion1CardCopies, 80);
      expect(catalog.timeBonusCopies, 67);
      expect(catalog.timeBonusTierCount, 8);
      expect(catalog.powerUpCopies, 39);
      expect(catalog.powerUpTypeCount, 12);
      expect(catalog.curseCount, 74);
      expect(catalog.curseCopies, 74);
      expect(
        catalog.cards
            .where((c) => c.type == CardType.curse && c.set == CardSet.base)
            .length,
        24,
      );
      expect(
        catalog.cards
            .where(
              (c) => c.type == CardType.curse && c.set == CardSet.expansion1,
            )
            .length,
        50,
      );
      expect(catalog.okaihauExpressLyrics, contains('Okaihau Express'));
      expect(catalog.okaihauExpressLyrics, contains('lake Omapere'));
    });

    test('uses official Metric Edition whole-number question cutoffs', () async {
      final catalog = await ReferenceRepository().loadCatalog();

      final thermos = catalog.questionsForCategory(QuestionCategory.thermometer);
      expect(
        thermos.map((q) => q.displayDistance(UnitSystem.metric)).toList(),
        ['1 km', '5 km', '15 km', '75 km'],
      );
      expect(
        thermos.map((q) => q.displayDistance(UnitSystem.imperial)).toList(),
        ['0.5 miles', '3 miles', '10 miles', '50 miles'],
      );

      final radars = catalog.questionsForCategory(QuestionCategory.radar);
      expect(
        radars.map((q) => q.displayDistance(UnitSystem.metric)).toList(),
        [
          '500 m',
          '1 km',
          '2 km',
          '5 km',
          '10 km',
          '15 km',
          '40 km',
          '80 km',
          '160 km',
          'Choose (Custom)',
        ],
      );

      final tentacles = catalog.questionsForCategory(QuestionCategory.tentacles);
      expect(
        tentacles.every((q) => !q.isAvailableIn(GameScale.small)),
        isTrue,
      );
      expect(tentacles.first.displayDistance(UnitSystem.metric), '2 km');
      expect(tentacles.last.displayDistance(UnitSystem.metric), '25 km');
    });
  });

  group('Dynamic S/M/L and Metric/Imperial Resolver', () {
    test('resolves paired dual-unit scale brackets and inline unit text', () {
      const raw =
          'Seekers must ask at least [S: 1 | M: 3 | L: 10] mi / [S: 2 | M: 5 | L: 15] km away, within 100 ft (30 m).';
      expect(
        resolveScaledAndUnitText(
          raw,
          scale: GameScale.small,
          units: UnitSystem.metric,
        ),
        'Seekers must ask at least 2 km away, within 30 m.',
      );
      expect(
        resolveScaledAndUnitText(
          raw,
          scale: GameScale.large,
          units: UnitSystem.imperial,
        ),
        'Seekers must ask at least 10 mi away, within 100 ft.',
      );
    });
  });

  group('Reference Browser Widget Tests', () {
    testWidgets(
      'Cards view switches Time Bonuses across S/M/L and searches Okaihau & Trickster',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(412, 915));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              gameCatalogProvider.overrideWith((ref) => preloadedCatalog),
            ],
            child: const MaterialApp(home: Scaffold(body: CardsReferenceView())),
          ),
        );
        await tester.pumpAndSettle();

        // Default is Medium -> Red Time Bonus shows 3 MINUTE BONUS.
        expect(find.text('3 MINUTE BONUS'), findsOneWidget);

        await tester.tap(find.text('S'));
        await tester.pumpAndSettle();
        expect(find.text('2 MINUTE BONUS'), findsOneWidget);

        await tester.tap(find.text('L'));
        await tester.pumpAndSettle();
        expect(find.text('5 MINUTE BONUS'), findsOneWidget);

        // Search "Okaihau", open detail sheet, verify lyrics render cleanly.
        await tester.enterText(find.byType(TextField), 'Okaihau');
        await tester.pumpAndSettle();
        expect(find.text('CURSE OF THE OKAIHAU EXPRESS'), findsOneWidget);

        await tester.tap(find.text('CURSE OF THE OKAIHAU EXPRESS'));
        await tester.pumpAndSettle();
        expect(
          find.text('OFFICIAL LYRICS: OKAIHAU EXPRESS (PETER CAPE)'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Otiria, the smallest train'),
          findsOneWidget,
        );

        // Close modal and search "Trickster".
        Navigator.of(
          tester.element(
            find.text('OFFICIAL LYRICS: OKAIHAU EXPRESS (PETER CAPE)'),
          ),
        ).pop();
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Trickster');
        await tester.pumpAndSettle();
        expect(find.text('CURSE OF THE TRICKSTER'), findsOneWidget);
      },
    );

    testWidgets(
      'Option A Question Menu switches categories, Tap-to-Preview opens Coastline, and Web renders 5-col tray',
      (tester) async {
        // Mobile Option A verification (zero scroll, dock switching, Tap-to-Preview).
        await tester.binding.setSurfaceSize(const Size(412, 915));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              gameCatalogProvider.overrideWith((ref) => preloadedCatalog),
            ],
            child: const MaterialApp(
              home: Scaffold(body: QuestionsReferenceView()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('MATCHING'), findsOneWidget);
        expect(find.text('Commercial Airport'), findsOneWidget);

        // Toggle to Scrollable Detailed View and verify detailed prompts & ALL (80) chip.
        await tester.tap(find.byTooltip('Switch to scrollable detailed view'));
        await tester.pumpAndSettle();
        expect(find.text('ALL (80)'), findsOneWidget);
        expect(
          find.textContaining('Is your nearest commercial airport'),
          findsOneWidget,
        );

        // Toggle back to sleek Option A grid view.
        await tester.tap(find.byTooltip('Switch to sleek grid view'));
        await tester.pumpAndSettle();
        expect(find.text('Commercial Airport'), findsOneWidget);

        // Switch via Category Dock to Radar -> verifies text-only orange tiles & ???? custom tile.
        await tester.tap(find.text('RADAR'));
        await tester.pumpAndSettle();
        expect(find.text('RADAR'), findsNWidgets(2));
        expect(find.text('500 m'), findsOneWidget);
        expect(find.text('????'), findsOneWidget);

        // Switch to Tentacles -> verifies embedded reach labels.
        await tester.tap(find.text('TENTACLE'));
        await tester.pumpAndSettle();
        expect(find.text('TENTACLES'), findsOneWidget);
        expect(find.text('2 km'), findsWidgets);
        expect(find.text('25 km'), findsWidgets);

        // Open collapsible Search, search Coastline, verify Tap-to-Preview -> Details modal.
        await tester.tap(find.byTooltip('Search questions'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Coastline');
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Coastline'));
        await tester.pumpAndSettle();
        expect(find.text('MEASURING — Coastline'), findsOneWidget);
        expect(find.text('DETAILS'), findsOneWidget);

        await tester.tap(find.text('DETAILS'));
        await tester.pumpAndSettle();
        expect(find.text('MEASURING: COASTLINE'), findsOneWidget);
        expect(find.textContaining('2 km'), findsWidgets);

        Navigator.of(
          tester.element(find.text('MEASURING: COASTLINE')),
        ).pop();
        await tester.pumpAndSettle();

        // Close search so wide layout shows full 5-column broadcast tray.
        await tester.tap(find.byTooltip('Search questions'));
        await tester.pumpAndSettle();

        await tester.binding.setSurfaceSize(const Size(1280, 800));
        await tester.pumpAndSettle();
        expect(find.text('MATCHING'), findsOneWidget);
        expect(find.text('MEASURING'), findsWidgets);
        expect(find.text('RADAR'), findsOneWidget);
        expect(find.text('THERMOMETER'), findsOneWidget);
        expect(find.text('TENTACLES'), findsOneWidget);
        expect(find.text('PHOTOS'), findsOneWidget);
      },
    );
  });
}
