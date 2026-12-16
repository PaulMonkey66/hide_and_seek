import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hide_and_seek/app/platform_guards.dart';
import 'package:hide_and_seek/core/models/area_pack.dart';
import 'package:hide_and_seek/core/models/card_pack.dart';
import 'package:hide_and_seek/core/models/game_session.dart';
import 'package:hide_and_seek/core/models/region_data.dart';
import 'package:hide_and_seek/core/models/user_profile.dart';
import 'package:hide_and_seek/core/utils/geo_polygon_utils.dart';
import 'package:hide_and_seek/features/area_packs/area_pack_repository.dart';
import 'package:hide_and_seek/features/area_packs/region_repository.dart';
import 'package:hide_and_seek/features/auth/auth_provider.dart';
import 'package:hide_and_seek/features/card_packs/card_pack_repository.dart';
import 'package:hide_and_seek/features/game_lobby/game_repository.dart';
import 'package:hide_and_seek/features/gameplay/map/game_map_widget.dart';
import 'package:hide_and_seek/features/reference/reference_repository.dart';
import 'package:hide_and_seek/main.dart';

class _ShellFakeCardPackRepository implements CardPackRepository {
  @override
  Stream<List<CardPack>> watchUserPacks(String ownerUid) =>
      Stream<List<CardPack>>.value(const <CardPack>[]);

  @override
  Future<CardPack> savePack(CardPack pack) async => pack;

  @override
  Future<CardPack> duplicatePack(CardPack source, {required String ownerUid}) =>
      savePack(source);

  @override
  Future<void> deletePack(String packId) async {}
}

class _ShellFakeRegionRepository implements RegionRepository {
  @override
  Future<RegionData?> loadRegion(String regionId) async => null;
}

class _ShellFakeAreaPackRepository implements AreaPackRepository {
  @override
  Stream<List<AreaPack>> watchUserPacks(String ownerUid) =>
      Stream<List<AreaPack>>.value(const <AreaPack>[]);

  @override
  Future<AreaPack> savePack(AreaPack pack) async => pack;

  @override
  Future<AreaPack> duplicatePack(AreaPack source, {required String ownerUid}) =>
      savePack(source);

  @override
  Future<void> deletePack(String packId) async {}
}

class _ShellFakeGameRepository implements GameRepository {
  @override
  Stream<List<GameSession>> watchActiveGamesForUser(String uid) =>
      Stream<List<GameSession>>.value(const <GameSession>[]);

  @override
  Stream<GameSession?> watchGame(String gameId) =>
      Stream<GameSession?>.value(null);

  @override
  Future<({String gameId, String roomCode})> createGame({
    required AreaPack areaPack,
    required CardPack cardPack,
    required GameScale scale,
    required String unitSystem,
    required AnsweringPolicy answeringPolicy,
    required bool etaDefaultEnabled,
    bool isDevMode = false,
    required String hostDisplayName,
    String? hostPhotoUrl,
  }) => throw UnimplementedError();

  @override
  Future<({String gameId, String roomCode, bool alreadyJoined})> joinGame({
    required String roomCode,
    required String displayName,
    String? photoUrl,
  }) => throw UnimplementedError();

  @override
  Future<void> updateLobby({
    required String gameId,
    required String action,
    String? targetUid,
    List<String>? rotationOrder,
  }) async {}

  @override
  Future<void> deleteGames(List<String> gameIds) async {}

  @override
  Future<AreaPack?> loadAreaPackSnapshot(String storagePath) async => null;
}

class _SignedInFakeAuthRepository implements AuthRepository {
  _SignedInFakeAuthRepository(this._currentProfile);

  UserProfile? _currentProfile;
  final StreamController<UserProfile?> _controller =
      StreamController<UserProfile?>.broadcast();

  @override
  Stream<UserProfile?> watchSignedInUser() async* {
    yield _currentProfile;
    yield* _controller.stream;
  }

  @override
  Future<UserProfile> signInWithGoogle() async {
    return _currentProfile!;
  }

  @override
  Future<UserProfile> signInWithApple() async {
    return _currentProfile!;
  }

  @override
  Future<void> signOut() async {
    _currentProfile = null;
    if (!_controller.isClosed) {
      _controller.add(null);
    }
  }

  void dispose() => _controller.close();
}

void main() {
  late GameCatalog preloadedCatalog;
  late String preloadedMapStyle;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
    preloadedCatalog = await ReferenceRepository().loadCatalog();
    preloadedMapStyle = await rootBundle.loadString(kUnclutteredMapStyleAsset);
  });

  const testUser = UserProfile(
    uid: 'user-1',
    displayName: 'Scott Besse',
    email: 'scott@example.com',
  );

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

    final fakeRepo = _SignedInFakeAuthRepository(testUser);
    addTearDown(fakeRepo.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(fakeRepo),
          gameCatalogProvider.overrideWith((ref) => preloadedCatalog),
          cardPackRepositoryProvider.overrideWithValue(
            _ShellFakeCardPackRepository(),
          ),
          regionRepositoryProvider.overrideWithValue(
            _ShellFakeRegionRepository(),
          ),
          areaPackRepositoryProvider.overrideWithValue(
            _ShellFakeAreaPackRepository(),
          ),
          gameRepositoryProvider.overrideWithValue(
            _ShellFakeGameRepository(),
          ),
          unclutteredMapStyleProvider.overrideWith((ref) => preloadedMapStyle),
          gameMapSurfaceBuilderProvider.overrideWithValue(
            (context, config) => const ColoredBox(
              color: Color(0xFF9EC6DC),
              child: Center(child: Text('Mock GoogleMap Surface')),
            ),
          ),
        ],
        child: const HideAndSeekApp(overrideIsWeb: false),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('HIDE'), findsOneWidget);
    expect(find.text('SEEK'), findsOneWidget);
    expect(find.text('SCOTT BESSE'), findsOneWidget);
    expect(find.text('CAREER STATS'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('v0.16.0+30'), 150);
    expect(find.text('v0.16.0+30'), findsOneWidget);

    await tester.tap(find.text('Live Map'));
    await tester.pumpAndSettle();
    expect(find.text('METRO VANCOUVER TRANSIT GRID'), findsOneWidget);
    expect(find.text('STREET VIEW DISABLED • BASE STYLE'), findsOneWidget);
    expect(find.text('Mock GoogleMap Surface'), findsOneWidget);

    await tester.tap(find.text('Questions'));
    await tester.pumpAndSettle();
    expect(find.text('MATCHING'), findsOneWidget);
    expect(find.text('RADAR'), findsOneWidget);

    await tester.tap(find.text('Deck'));
    await tester.pumpAndSettle();
    expect(find.text('6-SLOT HIDER HAND'), findsOneWidget);
    expect(find.text('SLOT 1'), findsOneWidget);
    expect(find.text('SLOT 6'), findsOneWidget);
    expect(find.text('FACE-DOWN DECK'), findsOneWidget);
    expect(find.text('CARD REF'), findsOneWidget);

    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('00:00:00'), findsOneWidget);
  });

  testWidgets('Web Curator shell navigates 3 routes cleanly', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final fakeRepo = _SignedInFakeAuthRepository(testUser);
    addTearDown(fakeRepo.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(fakeRepo),
          gameCatalogProvider.overrideWith((ref) => preloadedCatalog),
          cardPackRepositoryProvider.overrideWithValue(
            _ShellFakeCardPackRepository(),
          ),
          regionRepositoryProvider.overrideWithValue(
            _ShellFakeRegionRepository(),
          ),
          areaPackRepositoryProvider.overrideWithValue(
            _ShellFakeAreaPackRepository(),
          ),
          gameRepositoryProvider.overrideWithValue(
            _ShellFakeGameRepository(),
          ),
          unclutteredMapStyleProvider.overrideWith((ref) => preloadedMapStyle),
          gameMapSurfaceBuilderProvider.overrideWithValue(
            (context, config) => const ColoredBox(
              color: Color(0xFF9EC6DC),
              child: Center(child: Text('Mock GoogleMap Surface')),
            ),
          ),
        ],
        child: const HideAndSeekApp(overrideIsWeb: true),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('CURATOR STUDIO (WEB)'), findsOneWidget);
    expect(find.text('AREA PACK CURATOR STUDIO'), findsOneWidget);
    expect(find.text('SAVED AREA PACKS'), findsOneWidget);
    expect(find.text('Scott Besse'), findsOneWidget);
    expect(find.text('v0.16.0+30'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.style_outlined));
    await tester.pumpAndSettle();
    expect(find.text('CARD PACK BUILDER'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.replay_circle_filled_outlined));
    await tester.pumpAndSettle();
    expect(find.text('REPLAYS & STATS ARCHIVE'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.menu_book_outlined));
    await tester.pumpAndSettle();
    expect(find.text('QUESTION MENU'), findsOneWidget);
  });
}
