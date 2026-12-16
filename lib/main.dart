import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'app/design_tokens.dart';
import 'app/router.dart';
import 'app/theme.dart';
import 'core/services/push_notification_service.dart';
import 'features/auth/auth_provider.dart';
import 'features/auth/firebase_bootstrap.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeFirebaseServices();
  if (!kIsWeb) {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  }
  runApp(const ProviderScope(child: HideAndSeekApp()));
}

/// Root Jet Lag: Hide + Seek application widget.
class HideAndSeekApp extends ConsumerStatefulWidget {
  const HideAndSeekApp({super.key, this.overrideIsWeb});

  /// Allows widget tests to simulate Web vs Mobile platform routing.
  final bool? overrideIsWeb;

  @override
  ConsumerState<HideAndSeekApp> createState() => _HideAndSeekAppState();
}

class _HideAndSeekAppState extends ConsumerState<HideAndSeekApp> {
  late final GoRouter _router;

  bool get _isMobilePlatform => !(widget.overrideIsWeb ?? kIsWeb);

  @override
  void initState() {
    super.initState();
    final refreshListenable = ref.read(authRefreshListenableProvider);
    _router = createAppRouter(
      readAuthState: () => ref.read(authControllerProvider),
      refreshListenable: refreshListenable,
      overrideIsWeb: widget.overrideIsWeb,
    );

    if (_isMobilePlatform) {
      Future.microtask(() {
        if (!mounted) return;
        final initialUid = ref.read(authControllerProvider).profile?.uid;
        if (initialUid != null && initialUid.isNotEmpty) {
          unawaited(
            ref
                .read(pushNotificationControllerProvider.notifier)
                .initializeForUser(initialUid),
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isMobilePlatform) {
      ref.listen<AuthState>(authControllerProvider, (prev, next) {
        final uid = next.profile?.uid;
        if (uid != null && uid.isNotEmpty && prev?.profile?.uid != uid) {
          unawaited(
            ref
                .read(pushNotificationControllerProvider.notifier)
                .initializeForUser(uid),
          );
        }
      });

      ref.listen<PushNotificationState>(pushNotificationControllerProvider, (
        prev,
        next,
      ) {
        final targetGameId = next.pendingOpenGameId;
        if (targetGameId != null && targetGameId.isNotEmpty) {
          _router.go('/play/game/$targetGameId');
          ref
              .read(pushNotificationControllerProvider.notifier)
              .consumePendingOpenGameId();
        }
      });
    }

    return MaterialApp.router(
      title: 'Hide + Seek',
      debugShowCheckedModeBanner: false,
      theme: JetLagTheme.light(),
      routerConfig: _router,
      builder: (context, child) {
        if (child == null) return const SizedBox.shrink();
        return ColoredBox(
          color: JetLagColors.midnightNavy,
          child: SafeArea(
            top: false,
            left: false,
            right: false,
            bottom: true,
            child: child,
          ),
        );
      },
    );
  }
}
