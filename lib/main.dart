import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'app/router.dart';
import 'app/theme.dart';
import 'features/auth/auth_provider.dart';
import 'features/auth/firebase_bootstrap.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeFirebaseServices();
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

  @override
  void initState() {
    super.initState();
    final refreshListenable = ref.read(authRefreshListenableProvider);
    _router = createAppRouter(
      readAuthState: () => ref.read(authControllerProvider),
      refreshListenable: refreshListenable,
      overrideIsWeb: widget.overrideIsWeb,
    );
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Hide + Seek',
      debugShowCheckedModeBanner: false,
      theme: JetLagTheme.light(),
      routerConfig: _router,
    );
  }
}
