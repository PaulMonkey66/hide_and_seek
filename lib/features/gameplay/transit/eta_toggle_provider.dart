import 'package:flutter_riverpod/flutter_riverpod.dart';

/// User toggle controlling whether Point-to-Point Transit ETA is shown on stop sheets.
/// Defaults OFF so Google Routes API is never called unless explicitly enabled.
final etaEnabledProvider = StateProvider<bool>((ref) => false);
