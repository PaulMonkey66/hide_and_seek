import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hide_and_seek/core/models/card_def.dart';
import 'package:hide_and_seek/core/models/card_pack.dart';
import 'package:hide_and_seek/core/models/user_profile.dart';
import 'package:hide_and_seek/features/auth/auth_provider.dart';
import 'package:hide_and_seek/features/card_packs/card_pack_repository.dart';
import 'package:hide_and_seek/features/reference/reference_repository.dart';
import 'package:hide_and_seek/main.dart';

class _TestAuthRepository implements AuthRepository {
  _TestAuthRepository(this.profile);

  final UserProfile profile;
  final _controller = StreamController<UserProfile?>.broadcast();

  @override
  Stream<UserProfile?> watchSignedInUser() async* {
    yield profile;
    yield* _controller.stream;
  }

  @override
  Future<UserProfile> signInWithGoogle() async => profile;

  @override
  Future<UserProfile> signInWithApple() async => profile;

  @override
  Future<void> signOut() async {}

  void dispose() => _controller.close();
}

class _InMemoryCardPackRepository implements CardPackRepository {
  final List<CardPack> _packs = <CardPack>[];
  final _controller = StreamController<List<CardPack>>.broadcast();
  int _nextId = 1;

  @override
  Stream<List<CardPack>> watchUserPacks(String ownerUid) async* {
    yield _packs.where((p) => p.ownerUid == ownerUid).toList();
    yield* _controller.stream.map(
      (all) => all.where((p) => p.ownerUid == ownerUid).toList(),
    );
  }

  @override
  Future<CardPack> savePack(CardPack pack) async {
    final now = DateTime.now().toUtc();
    final saved = pack.copyWith(
      id: pack.id.isEmpty ? 'pack_${_nextId++}' : pack.id,
      createdAt: pack.createdAt ?? now,
      updatedAt: now,
    );
    final idx = _packs.indexWhere((p) => p.id == saved.id);
    if (idx >= 0) {
      _packs[idx] = saved;
    } else {
      _packs.insert(0, saved);
    }
    _controller.add(List<CardPack>.from(_packs));
    return saved;
  }

  @override
  Future<CardPack> duplicatePack(CardPack source, {required String ownerUid}) {
    final copyName = source.name.endsWith('(Copy)')
        ? source.name
        : '${source.name} (Copy)';
    return savePack(
      source.copyWith(
        id: '',
        ownerUid: ownerUid,
        name: copyName,
      ),
    );
  }

  @override
  Future<void> deletePack(String packId) async {
    _packs.removeWhere((p) => p.id == packId);
    _controller.add(List<CardPack>.from(_packs));
  }

  void dispose() => _controller.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late GameCatalog catalog;

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    catalog = await ReferenceRepository().loadCatalog();
  });

  group('CardPack Model & Math', () {
    test('presets compute exact counts, balance ratios, and set filters', () {
      final base = CardPack.standardBase(ownerUid: 'u1', catalog: catalog);
      expect(base.totalCardCount, 100);
      expect(base.balance.timeBonusCount, 55);
      expect(base.balance.powerUpCount, 21);
      expect(base.balance.curseCount, 24);
      expect(base.balance.timeBonusPct, closeTo(55.0, 0.01));

      final combined = CardPack.baseAndExpansion1(
        ownerUid: 'u1',
        catalog: catalog,
      );
      expect(combined.totalCardCount, 180);
      expect(combined.balance.timeBonusCount, 67);
      expect(combined.balance.powerUpCount, 39);
      expect(combined.balance.curseCount, 74);

      final noMoney = combined.withMoneyCursesHidden();
      expect(noMoney.totalCardCount, 172);
      expect(noMoney.balance.curseCount, 66);

      final toggledBaseOff = combined.copyWith(includeBase: false);
      expect(toggledBaseOff.totalCardCount, 80);
    });

    test('round-trips toJson and fromJson including custom card & rules config', () {
      final base = CardPack.baseAndExpansion1(
        ownerUid: 'u1',
        catalog: catalog,
        name: 'Metro Van Custom',
      );
      final customCurse = const CardPackEntry(
        id: 'custom_1',
        type: CardType.curse,
        title: 'Curse of the SeaBus Horn',
        set: CardSet.expansion1,
        qty: 2,
        enabled: true,
        isCustom: true,
        effect: 'Seekers must ride SeaBus once.',
        castingCost: 'Discard 1 card.',
        iconAsset: 'assets/icons/cards/curse_skull.svg',
      );
      final modified = base
          .withCustomCard(customCurse)
          .copyWith(
            id: 'pack_abc',
            cardRulesConfig: const CardRulesConfig(
              moveMinutes: [12, 24, 55],
              timeTrapPerHourMin: 15,
              nothingBehavior: NothingCardBehavior.freeDiscard,
            ),
          );

      final parsed = CardPack.fromJson('pack_abc', modified.toJson());
      expect(parsed.id, 'pack_abc');
      expect(parsed.name, 'Metro Van Custom');
      expect(parsed.totalCardCount, 182);
      expect(parsed.customCardCount, 2);
      expect(parsed.cardRulesConfig.moveMinutes, [12, 24, 55]);
      expect(parsed.cardRulesConfig.timeTrapPerHourMin, 15);
      expect(
        parsed.cardRulesConfig.nothingBehavior,
        NothingCardBehavior.freeDiscard,
      );
    });
  });

  group('Card Pack Builder Widget Flow', () {
    testWidgets(
      'creates Casual No-Spend Exp 1 pack, hides money curses, edits rules, adds custom curse, saves, duplicates & deletes',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        const testUser = UserProfile(
          uid: 'builder-1',
          displayName: 'Scott Besse',
          email: 'scott@example.com',
        );
        final authRepo = _TestAuthRepository(testUser);
        final packRepo = _InMemoryCardPackRepository();
        addTearDown(() {
          authRepo.dispose();
          packRepo.dispose();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authRepositoryProvider.overrideWithValue(authRepo),
              gameCatalogProvider.overrideWith((ref) => catalog),
              cardPackRepositoryProvider.overrideWithValue(packRepo),
            ],
            child: const HideAndSeekApp(overrideIsWeb: true),
          ),
        );
        await tester.pumpAndSettle();

        // Navigate to Card Packs tab in Web Curator Studio.
        await tester.tap(find.byIcon(Icons.style_outlined));
        await tester.pumpAndSettle();
        expect(find.text('No saved card packs yet'), findsOneWidget);

        // Create from Base + Expansion 1 (180) starter template.
        await tester.tap(find.text('BASE + EXPANSION 1 (180)'));
        await tester.pumpAndSettle();
        expect(find.text('EDIT PACK (180)'), findsOneWidget);

        // Rename pack, hide money curses -> 172 active cards.
        await tester.enterText(
          find.widgetWithText(TextField, 'Pack Name'),
          'Casual No-Spend Exp 1',
        );
        await tester.tap(find.text('Hide Money Curses'));
        await tester.pumpAndSettle();
        expect(find.text('EDIT PACK (172)'), findsOneWidget);

        // Edit Time Trap rule default to 15 min/hr.
        await tester.tap(
          find.text('CARD RULES CONFIG (MOVE, TIME TRAP, NOTHING)'),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(
            TextField,
            'Time Trap Bonus (min / hr untriggered)',
          ),
          '15',
        );
        await tester.pumpAndSettle();

        // Add 1 custom curse via modal -> 173 active cards.
        await tester.tap(find.text('ADD CUSTOM CARD'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextField, 'Card Title'),
          'Curse of the Bridge Toll',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Effect'),
          'Seekers must cross any bridge on foot.',
        );
        await tester.pumpAndSettle();
        expect(find.text('CURSE OF THE BRIDGE TOLL'), findsOneWidget);

        await tester.tap(find.text('APPLY'));
        await tester.pumpAndSettle();
        expect(find.text('EDIT PACK (173)'), findsOneWidget);

        // Save pack -> returns to list showing 173 CARDS & TIME TRAP +15m/hr.
        await tester.tap(find.text('SAVE PACK'));
        await tester.pumpAndSettle();
        expect(find.text('Casual No-Spend Exp 1'), findsOneWidget);
        expect(find.text('173 CARDS'), findsOneWidget);
        expect(find.text('TIME TRAP +15m/hr'), findsOneWidget);

        // Duplicate pack -> copy appears.
        await tester.tap(find.text('DUPLICATE'));
        await tester.pumpAndSettle();
        expect(find.text('Casual No-Spend Exp 1 (Copy)'), findsOneWidget);

        // Delete the copy -> confirm dialog -> copy removed cleanly.
        await tester.tap(find.text('DELETE').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('DELETE').last);
        await tester.pumpAndSettle();
        expect(find.text('Casual No-Spend Exp 1 (Copy)'), findsNothing);
        expect(find.text('Casual No-Spend Exp 1'), findsOneWidget);
      },
    );
  });
}
