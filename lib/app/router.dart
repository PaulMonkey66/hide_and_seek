import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/models/area_pack.dart';
import '../core/models/card_pack.dart';
import '../features/area_packs/area_pack_picker_screen.dart';
import '../features/area_packs/curator/area_curator_screen.dart';
import '../features/area_packs/curator/web_curator_shell_screens.dart';
import '../features/auth/auth_provider.dart';
import '../features/auth/auth_screen.dart';
import '../features/card_packs/card_pack_editor_screen.dart';
import '../features/card_packs/card_pack_list_screen.dart';
import '../features/game_lobby/active_game_shell_screen.dart';
import '../features/game_lobby/create_game_screen.dart';
import '../features/game_lobby/join_game_screen.dart';
import '../features/game_lobby/lobby_room_screen.dart';
import '../features/home/mobile_shell_screens.dart';
import '../features/reference/reference_browser_screen.dart';
import 'platform_guards.dart';

/// Creates the application router, enforcing Firebase Auth and separating
/// Mobile Live Play (/play/*) from the Web Curator Studio (/curator/*).
GoRouter createAppRouter({
  required AuthState Function() readAuthState,
  Listenable? refreshListenable,
  bool? overrideIsWeb,
}) {
  final isWeb = PlatformGuards.isWebCurator(overrideIsWeb: overrideIsWeb);

  return GoRouter(
    initialLocation: '/auth',
    refreshListenable: refreshListenable,
    redirect: (BuildContext context, GoRouterState state) {
      final authState = readAuthState();
      return PlatformGuards.redirectForAuthAndPlatform(
        location: state.matchedLocation,
        isAuthenticated: authState.isAuthenticated,
        isAuthLoading: authState.isLoading,
        overrideIsWeb: isWeb,
      );
    },
    routes: [
      GoRoute(
        path: '/auth',
        builder: (context, state) => AuthScreen(overrideIsWeb: isWeb),
      ),
      GoRoute(
        path: '/play/reference',
        builder: (context, state) {
          final tab = state.uri.queryParameters['tab'];
          final initialIndex = switch (tab) {
            'cards' => 1,
            'rules' => 2,
            _ => 0,
          };
          return ReferenceBrowserScreen(initialTabIndex: initialIndex);
        },
      ),
      GoRoute(
        path: '/play/card-packs',
        builder: (context, state) => const CardPackListScreen(
          showScaffoldAppBar: true,
          editRoute: '/play/card-packs/edit',
        ),
      ),
      GoRoute(
        path: '/play/card-packs/edit',
        redirect: (context, state) =>
            state.extra is CardPack ? null : '/play/card-packs',
        builder: (context, state) =>
            CardPackEditorScreen(initialPack: state.extra! as CardPack),
      ),
      GoRoute(
        path: '/curator/cards/edit',
        redirect: (context, state) =>
            state.extra is CardPack ? null : '/curator/cards',
        builder: (context, state) =>
            CardPackEditorScreen(initialPack: state.extra! as CardPack),
      ),
      GoRoute(
        path: '/play/area-packs',
        builder: (context, state) => const AreaPackPickerScreen(
          isCuratorMode: false,
          showScaffoldAppBar: true,
        ),
      ),
      GoRoute(
        path: '/play/area-packs/preview',
        redirect: (context, state) =>
            state.extra is AreaPack ? null : '/play/area-packs',
        builder: (context, state) =>
            AreaPackPreviewScreen(pack: state.extra! as AreaPack),
      ),
      GoRoute(
        path: '/curator/areas/edit',
        redirect: (context, state) =>
            state.extra is AreaPack ? null : '/curator/areas',
        builder: (context, state) =>
            AreaCuratorScreen(initialPack: state.extra! as AreaPack),
      ),
      GoRoute(
        path: '/play/lobby/create',
        builder: (context, state) => const CreateGameScreen(),
      ),
      GoRoute(
        path: '/play/lobby/join',
        builder: (context, state) => const JoinGameScreen(),
      ),
      GoRoute(
        path: '/play/lobby/:gameId',
        builder: (context, state) => LobbyRoomScreen(
          gameId: state.pathParameters['gameId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/play/game/:gameId',
        builder: (context, state) => ActiveGameShellScreen(
          gameId: state.pathParameters['gameId'] ?? '',
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MobileAppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/play/home',
                builder: (context, state) => const MobileHomePlaceholderView(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/play/map',
                builder: (context, state) => const MobileMapPlaceholderView(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/play/questions',
                builder: (context, state) =>
                    const MobileQuestionsPlaceholderView(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/play/deck',
                builder: (context, state) => const MobileDeckPlaceholderView(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/play/history',
                builder: (context, state) =>
                    const MobileHistoryPlaceholderView(),
              ),
            ],
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          final blocked = state.uri.queryParameters['blocked'] == 'live_play';
          return WebCuratorShell(
            navigationShell: navigationShell,
            blockedLivePlayNotice: blocked,
          );
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/curator/areas',
                builder: (context, state) =>
                    const WebAreaPacksPlaceholderView(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/curator/cards',
                builder: (context, state) =>
                    const WebCardPacksPlaceholderView(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/curator/replays',
                builder: (context, state) => const WebReplaysPlaceholderView(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/curator/reference',
                builder: (context, state) => const WebReferenceView(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
