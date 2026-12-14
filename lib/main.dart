import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'app/router.dart';
import 'app/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: HideAndSeekApp()));
}

/// Root Jet Lag: Hide + Seek application widget.
class HideAndSeekApp extends StatefulWidget {
  const HideAndSeekApp({super.key, this.overrideIsWeb});

  /// Allows widget tests to simulate Web vs Mobile platform routing.
  final bool? overrideIsWeb;

  @override
  State<HideAndSeekApp> createState() => _HideAndSeekAppState();
}

class _HideAndSeekAppState extends State<HideAndSeekApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _router = createAppRouter(overrideIsWeb: widget.overrideIsWeb);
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
