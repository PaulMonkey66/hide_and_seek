import 'package:flutter/foundation.dart';

/// Platform guard helpers separating mobile live gameplay (iOS & Android)
/// from the Web Curator Studio & Replay viewer.
abstract final class PlatformGuards {
  /// Returns true when running in Web Curator mode.
  ///
  /// Accepts [overrideIsWeb] so widget tests can deterministically verify both
  /// mobile and web routing behaviors.
  static bool isWebCurator({bool? overrideIsWeb}) => overrideIsWeb ?? kIsWeb;

  /// Returns a redirect target if [location] is disallowed on the active platform.
  static String? redirectForLocation(
    String location, {
    bool? overrideIsWeb,
  }) {
    final isWeb = isWebCurator(overrideIsWeb: overrideIsWeb);

    if (isWeb) {
      if (location.startsWith('/play')) {
        return '/curator/areas?blocked=live_play';
      }
      if (location == '/' || location.isEmpty) {
        return '/curator/areas';
      }
      return null;
    }

    // Mobile platforms default into the live gameplay shell.
    if (location == '/' || location.isEmpty) {
      return '/play/home';
    }
    return null;
  }
}
