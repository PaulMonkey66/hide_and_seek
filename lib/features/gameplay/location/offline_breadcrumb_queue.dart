import 'dart:convert';
import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';

/// Timestamped GPS breadcrumb buffered locally during cellular drops
/// (e.g., SkyTrain tunnels) and backfilled to RTDB in chronological order.
class LocationBreadcrumb {
  const LocationBreadcrumb({
    required this.lat,
    required this.lng,
    required this.speedMps,
    required this.heading,
    required this.accuracyM,
    required this.timestampEpochMs,
    required this.role,
  });

  final double lat;
  final double lng;
  final double speedMps;
  final double heading;
  final double accuracyM;
  final int timestampEpochMs;
  final String role; // 'hider' | 'seeker'

  Map<String, dynamic> toJson() => <String, dynamic>{
    'lat': lat,
    'lng': lng,
    'speedMps': speedMps,
    'heading': heading,
    'accuracyM': accuracyM,
    'timestampEpochMs': timestampEpochMs,
    'role': role,
  };

  factory LocationBreadcrumb.fromJson(Map<String, dynamic> json) {
    return LocationBreadcrumb(
      lat: (json['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (json['lng'] as num?)?.toDouble() ?? 0.0,
      speedMps: (json['speedMps'] as num?)?.toDouble() ?? 0.0,
      heading: (json['heading'] as num?)?.toDouble() ?? 0.0,
      accuracyM: (json['accuracyM'] as num?)?.toDouble() ?? 0.0,
      timestampEpochMs: (json['timestampEpochMs'] as num?)?.toInt() ?? 0,
      role: (json['role'] ?? 'seeker').toString(),
    );
  }
}

/// Persistence interface for the offline breadcrumb ring buffer.
abstract class BreadcrumbStorage {
  Future<List<LocationBreadcrumb>> loadAll();
  Future<void> saveAll(List<LocationBreadcrumb> items);
}

/// Persistent storage backed by `SharedPreferences`.
class SharedPreferencesBreadcrumbStorage implements BreadcrumbStorage {
  SharedPreferencesBreadcrumbStorage({String key = 'offline_breadcrumbs_v1'})
    : _key = key;

  final String _key;

  @override
  Future<List<LocationBreadcrumb>> loadAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null || raw.isEmpty) return <LocationBreadcrumb>[];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <LocationBreadcrumb>[];
      return decoded
          .whereType<Map>()
          .map((m) => LocationBreadcrumb.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return <LocationBreadcrumb>[];
    }
  }

  @override
  Future<void> saveAll(List<LocationBreadcrumb> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode(items.map((e) => e.toJson()).toList()),
      );
    } catch (_) {
      // Ignore transient preference serialization errors in restricted contexts.
    }
  }
}

/// In-memory storage for headless unit & widget tests.
class InMemoryBreadcrumbStorage implements BreadcrumbStorage {
  List<LocationBreadcrumb> _items = <LocationBreadcrumb>[];

  @override
  Future<List<LocationBreadcrumb>> loadAll() async =>
      List<LocationBreadcrumb>.from(_items);

  @override
  Future<void> saveAll(List<LocationBreadcrumb> items) async {
    _items = List<LocationBreadcrumb>.from(items);
  }
}

/// Bounded chronological offline ring buffer for SkyTrain tunnel GPS gaps.
class OfflineBreadcrumbQueue {
  OfflineBreadcrumbQueue({
    required BreadcrumbStorage storage,
    this.maxEntries = 1000,
  }) : _storage = storage;

  final BreadcrumbStorage _storage;
  final int maxEntries;

  List<LocationBreadcrumb> _buffer = <LocationBreadcrumb>[];
  bool _loaded = false;
  bool _flushing = false;

  int get pendingCount => _buffer.length;
  List<LocationBreadcrumb> get snapshot =>
      List<LocationBreadcrumb>.unmodifiable(_buffer);

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _buffer = await _storage.loadAll();
    _buffer.sort((a, b) => a.timestampEpochMs.compareTo(b.timestampEpochMs));
    _loaded = true;
  }

  /// Appends [crumb], deduplicating by [timestampEpochMs] and trimming oldest
  /// entries if capacity exceeds [maxEntries].
  Future<int> enqueue(LocationBreadcrumb crumb) async {
    await ensureLoaded();
    final idx = _buffer.indexWhere(
      (e) => e.timestampEpochMs == crumb.timestampEpochMs,
    );
    if (idx >= 0) {
      _buffer[idx] = crumb;
    } else {
      _buffer.add(crumb);
    }
    _buffer.sort((a, b) => a.timestampEpochMs.compareTo(b.timestampEpochMs));
    if (_buffer.length > maxEntries) {
      _buffer.removeRange(0, _buffer.length - maxEntries);
    }
    await _storage.saveAll(_buffer);
    return _buffer.length;
  }

  /// Flushes buffered breadcrumbs strictly in ascending timestamp order.
  /// Stops cleanly and preserves remaining entries if [writer] fails.
  Future<int> flush(
    Future<void> Function(List<LocationBreadcrumb> sortedBatch) writer, {
    int chunkSize = 50,
  }) async {
    await ensureLoaded();
    if (_flushing || _buffer.isEmpty) return 0;
    _flushing = true;
    var flushedCount = 0;

    try {
      _buffer.sort((a, b) => a.timestampEpochMs.compareTo(b.timestampEpochMs));
      while (_buffer.isNotEmpty) {
        final takeCount = math.min(chunkSize, _buffer.length);
        final batch = List<LocationBreadcrumb>.from(_buffer.take(takeCount));
        await writer(batch);
        _buffer.removeRange(0, takeCount);
        flushedCount += takeCount;
        await _storage.saveAll(_buffer);
      }
      return flushedCount;
    } finally {
      _flushing = false;
    }
  }
}
