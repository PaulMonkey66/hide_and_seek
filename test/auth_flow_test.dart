import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hide_and_seek/app/platform_guards.dart';
import 'package:hide_and_seek/core/models/card_pack.dart';
import 'package:hide_and_seek/core/models/user_profile.dart';
import 'package:hide_and_seek/features/auth/auth_provider.dart';
import 'package:hide_and_seek/features/auth/auth_screen.dart';
import 'package:hide_and_seek/features/card_packs/card_pack_repository.dart';
import 'package:hide_and_seek/main.dart';

class _EmptyFakeCardPackRepository implements CardPackRepository {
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

class _InteractiveFakeAuthRepository implements AuthRepository {
  _InteractiveFakeAuthRepository({UserProfile? initialProfile})
    : _currentProfile = initialProfile;

  UserProfile? _currentProfile;
  final StreamController<UserProfile?> _controller =
      StreamController<UserProfile?>.broadcast();

  static const googleUser = UserProfile(
    uid: 'uid-google-1',
    displayName: 'Alex Hider',
    email: 'alex@example.com',
    providerIds: ['google.com'],
  );

  static const appleUser = UserProfile(
    uid: 'uid-apple-1',
    displayName: 'Sam Seeker',
    email: 'sam@privaterelay.appleid.com',
    providerIds: ['apple.com'],
  );

  @override
  Stream<UserProfile?> watchSignedInUser() async* {
    yield _currentProfile;
    yield* _controller.stream;
  }

  @override
  Future<UserProfile> signInWithGoogle() async {
    _currentProfile = googleUser;
    if (!_controller.isClosed) {
      _controller.add(googleUser);
    }
    return googleUser;
  }

  @override
  Future<UserProfile> signInWithApple() async {
    _currentProfile = appleUser;
    if (!_controller.isClosed) {
      _controller.add(appleUser);
    }
    return appleUser;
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
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('PlatformGuards.redirectForAuthAndPlatform', () {
    test('redirects loading and unauthenticated sessions to /auth', () {
      for (final isWeb in [false, true]) {
        expect(
          PlatformGuards.redirectForAuthAndPlatform(
            location: '/play/home',
            isAuthenticated: false,
            isAuthLoading: true,
            overrideIsWeb: isWeb,
          ),
          '/auth',
        );
        expect(
          PlatformGuards.redirectForAuthAndPlatform(
            location: '/curator/areas',
            isAuthenticated: false,
            isAuthLoading: false,
            overrideIsWeb: isWeb,
          ),
          '/auth',
        );
        expect(
          PlatformGuards.redirectForAuthAndPlatform(
            location: '/auth',
            isAuthenticated: false,
            isAuthLoading: false,
            overrideIsWeb: isWeb,
          ),
          isNull,
        );
      }
    });

    test('redirects authenticated users away from /auth and enforces Web guard', () {
      expect(
        PlatformGuards.redirectForAuthAndPlatform(
          location: '/auth',
          isAuthenticated: true,
          isAuthLoading: false,
          overrideIsWeb: false,
        ),
        '/play/home',
      );
      expect(
        PlatformGuards.redirectForAuthAndPlatform(
          location: '/auth',
          isAuthenticated: true,
          isAuthLoading: false,
          overrideIsWeb: true,
        ),
        '/curator/areas',
      );
      expect(
        PlatformGuards.redirectForAuthAndPlatform(
          location: '/play/map',
          isAuthenticated: true,
          isAuthLoading: false,
          overrideIsWeb: true,
        ),
        '/curator/areas?blocked=live_play',
      );
      expect(
        PlatformGuards.redirectForAuthAndPlatform(
          location: '/play/map',
          isAuthenticated: true,
          isAuthLoading: false,
          overrideIsWeb: false,
        ),
        isNull,
      );
    });
  });

  group('UserProfile & CareerStats', () {
    test('round-trips toMap/fromMap and formats initials & duration', () {
      const stats = CareerStats(
        gamesPlayed: 3,
        roundsHidden: 2,
        bestHidingTimeSec: 3665,
        totalQuestionsAnswered: 14,
        totalCursesCast: 4,
        totalDistanceKm: 28.5,
      );
      expect(stats.formattedBestHidingTime, '01:01:05');

      final profile = UserProfile(
        uid: 'u1',
        displayName: 'Scott Besse',
        email: 'scott@example.com',
        photoUrl: 'https://example.com/p.png',
        providerIds: const ['google.com'],
        createdAt: DateTime.utc(2026, 12, 14),
        lastSignedInAt: DateTime.utc(2026, 12, 14, 12),
        careerStats: stats,
      );

      final parsed = UserProfile.fromMap('u1', profile.toMap());
      expect(parsed, profile);
      expect(parsed.initials, 'SB');

      const singleWord = UserProfile(uid: 'u2', displayName: 'JetLag');
      expect(singleWord.initials, 'JE');
    });
  });

  testWidgets('Mobile unauthenticated user signs in and signs out cleanly', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final repo = _InteractiveFakeAuthRepository();
    addTearDown(repo.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(repo),
          cardPackRepositoryProvider.overrideWithValue(
            _EmptyFakeCardPackRepository(),
          ),
        ],
        child: const HideAndSeekApp(overrideIsWeb: false),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('PLAYER SIGN-IN REQUIRED'), findsOneWidget);
    expect(find.text('CONTINUE WITH GOOGLE'), findsOneWidget);

    await tester.tap(find.text('CONTINUE WITH GOOGLE'));
    await tester.pumpAndSettle();

    expect(find.text('ALEX HIDER'), findsOneWidget);
    expect(find.text('CAREER STATS'), findsOneWidget);
    expect(find.text('00:00:00'), findsOneWidget);

    await tester.tap(find.text('SIGN OUT'));
    await tester.pumpAndSettle();

    expect(find.text('PLAYER SIGN-IN REQUIRED'), findsOneWidget);
  });

  testWidgets('Web unauthenticated user signs in to Curator Studio and signs out', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final repo = _InteractiveFakeAuthRepository();
    addTearDown(repo.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(repo),
          cardPackRepositoryProvider.overrideWithValue(
            _EmptyFakeCardPackRepository(),
          ),
        ],
        child: const HideAndSeekApp(overrideIsWeb: true),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('CURATOR STUDIO ACCESS'), findsOneWidget);

    await tester.tap(find.text('CONTINUE WITH GOOGLE'));
    await tester.pumpAndSettle();

    expect(find.text('CURATOR STUDIO (WEB)'), findsOneWidget);
    expect(find.text('Alex Hider'), findsOneWidget);

    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();

    expect(find.text('PLAYER SIGN-IN REQUIRED'), findsOneWidget);
  });

  testWidgets('Apple platform displays Continue with Apple alongside Google', (
    tester,
  ) async {
    final repo = _InteractiveFakeAuthRepository();
    addTearDown(repo.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(
          home: AuthScreen(showAppleSignInOverride: true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('CONTINUE WITH GOOGLE'), findsOneWidget);
    expect(find.text('CONTINUE WITH APPLE'), findsOneWidget);
  });
}
