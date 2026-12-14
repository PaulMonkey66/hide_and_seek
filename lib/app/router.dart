import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/area_packs/curator/web_curator_shell_screens.dart';
import '../features/home/mobile_shell_screens.dart';
import 'platform_guards.dart';

/// Creates the application router, separating Mobile Live Play (/play/*) from
/// the Web Curator Studio (/curator/*).
GoRouter createAppRouter({bool? overrideIsWeb}) {
  final isWeb = PlatformGuards.isWebCurator(overrideIsWeb: overrideIsWeb);

  return GoRouter(
    initialLocation: isWeb ? '/curator/areas' : '/play/home',
    redirect: (BuildContext context, GoRouterState state) {
      return PlatformGuards.redirectForLocation(
        state.matchedLocation,
        overrideIsWeb: isWeb,
      );
    },
    routes: [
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
        ],
      ),
    ],
  );
}
