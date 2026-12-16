import 'dart:async';
import 'dart:math' as math;

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'offline_breadcrumb_queue.dart';

/// Live RTDB location record for an active Seeker or private Hider.
class LivePlayerLocation {
  const LivePlayerLocation({
    required this.uid,
    required this.lat,
    required this.lng,
    required this.speedMps,
    required this.heading,
    required this.accuracyM,
    required this.updatedAtEpochMs,
    required this.role,
  });

  final String uid;
  final double lat;
  final double lng;
  final double speedMps;
  final double heading;
  final double accuracyM;
  final int updatedAtEpochMs;
  final String role;

  LatLng get latLng => LatLng(lat, lng);

  double get speedKmh => math.max(0.0, speedMps * 3.6);

  int ageSeconds(int nowEpochMs) =>
      math.max(0, (nowEpochMs - updatedAtEpochMs) ~/ 1000);

  bool isStale(int nowEpochMs) => ageSeconds(nowEpochMs) > 90;

  factory LivePlayerLocation.fromJson(String uid, Map<String, dynamic> json) {
    return LivePlayerLocation(
      uid: uid,
      lat: (json['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (json['lng'] as num?)?.toDouble() ?? 0.0,
      speedMps: (json['speedMps'] as num?)?.toDouble() ?? 0.0,
      heading: (json['heading'] as num?)?.toDouble() ?? 0.0,
      accuracyM: (json['accuracyM'] as num?)?.toDouble() ?? 0.0,
      updatedAtEpochMs: (json['updatedAtEpochMs'] as num?)?.toInt() ?? 0,
      role: (json['role'] ?? 'seeker').toString(),
    );
  }
}

/// Approximate ground distance (meters) between two WGS84 points.
double approxMetersBetween(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371000.0;
  final dLat = (lat2 - lat1) * math.pi / 180.0;
  final dLng = (lng2 - lng1) * math.pi / 180.0;
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(lat1 * math.pi / 180.0) *
          math.cos(lat2 * math.pi / 180.0) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  return r * c;
}

bool _meetsPingThreshold({
  required LivePlayerLocation? previous,
  required double lat,
  required double lng,
  required int nowEpochMs,
  required int minIntervalMs,
  required double minDistanceM,
}) {
  if (previous == null) return true;
  final elapsedMs = nowEpochMs - previous.updatedAtEpochMs;
  if (elapsedMs >= minIntervalMs) return true;
  final movedM = approxMetersBetween(previous.lat, previous.lng, lat, lng);
  return movedM >= minDistanceM;
}

/// Throttles real-time RTDB `liveLocations` writes:
/// - Normal phases: `>= 2s` elapsed OR `>= 3 m` moved.
/// - Endgame phase: `>= 1s` elapsed OR `>= 2 m` moved.
bool shouldPublishLocationPing({
  required LivePlayerLocation? lastSent,
  required double lat,
  required double lng,
  required int nowEpochMs,
  required bool isEndgame,
}) {
  return _meetsPingThreshold(
    previous: lastSent,
    lat: lat,
    lng: lng,
    nowEpochMs: nowEpochMs,
    minIntervalMs: isEndgame ? 1000 : 2000,
    minDistanceM: isEndgame ? 2.0 : 3.0,
  );
}

/// Throttles historical `liveBreadcrumbs` writes to keep replay trails compact:
/// - Normal phases: `>= 10s` elapsed OR `>= 25 m` moved.
/// - Endgame phase: `>= 5s` elapsed OR `>= 10 m` moved.
bool shouldRecordBreadcrumb({
  required LivePlayerLocation? lastRecorded,
  required double lat,
  required double lng,
  required int nowEpochMs,
  required bool isEndgame,
}) {
  return _meetsPingThreshold(
    previous: lastRecorded,
    lat: lat,
    lng: lng,
    nowEpochMs: nowEpochMs,
    minIntervalMs: isEndgame ? 5000 : 10000,
    minDistanceM: isEndgame ? 10.0 : 25.0,
  );
}

/// Abstract repository for RTDB live GPS positions & breadcrumb backfills.
abstract class LiveLocationRepository {
  Stream<Map<String, LivePlayerLocation>> watchSeekerLocations(String gameId);

  Stream<LivePlayerLocation?> watchHiderPrivateLocation(
    String gameId,
    String hiderUid,
  );

  Stream<bool> watchConnected();

  Future<void> ensureLiveMetaSynced(String gameId);

  Future<void> setPresenceOnline({
    required String gameId,
    required String uid,
  });

  Future<void> publishLiveLocation({
    required String gameId,
    required String roundId,
    required String uid,
    required bool isHider,
    required LocationBreadcrumb breadcrumb,
    bool writeBreadcrumb = true,
  });

  Future<void> flushBreadcrumbs({
    required String gameId,
    required String roundId,
    required String uid,
    required bool isHider,
    required List<LocationBreadcrumb> batch,
  });
}

/// Production RTDB-backed GPS tracking repository.
class FirebaseLiveLocationRepository implements LiveLocationRepository {
  FirebaseLiveLocationRepository({
    FirebaseDatabase? database,
    FirebaseFunctions? functions,
  }) : _database = database,
       _functions = functions;

  final FirebaseDatabase? _database;
  final FirebaseFunctions? _functions;

  FirebaseDatabase get _rtdb => _database ?? FirebaseDatabase.instance;

  FirebaseFunctions get _fn =>
      _functions ?? FirebaseFunctions.instanceFor(region: 'us-central1');

  @override
  Stream<Map<String, LivePlayerLocation>> watchSeekerLocations(String gameId) {
    if (gameId.isEmpty) {
      return Stream<Map<String, LivePlayerLocation>>.value(
        const <String, LivePlayerLocation>{},
      );
    }
    return _rtdb
        .ref('liveLocations/$gameId/seekers')
        .onValue
        .map((event) {
          final raw = event.snapshot.value;
          if (raw is! Map) return const <String, LivePlayerLocation>{};
          final result = <String, LivePlayerLocation>{};
          for (final entry in raw.entries) {
            if (entry.value is Map) {
              final uid = entry.key.toString();
              result[uid] = LivePlayerLocation.fromJson(
                uid,
                Map<String, dynamic>.from(entry.value as Map),
              );
            }
          }
          return result;
        })
        .handleError((_, _) {});
  }

  @override
  Stream<LivePlayerLocation?> watchHiderPrivateLocation(
    String gameId,
    String hiderUid,
  ) {
    if (gameId.isEmpty || hiderUid.isEmpty) {
      return Stream<LivePlayerLocation?>.value(null);
    }
    return _rtdb
        .ref('liveLocations/$gameId/hiderPrivate/$hiderUid')
        .onValue
        .map((event) {
          final raw = event.snapshot.value;
          if (raw is! Map) return null;
          return LivePlayerLocation.fromJson(
            hiderUid,
            Map<String, dynamic>.from(raw),
          );
        })
        .handleError((_, _) {});
  }

  @override
  Stream<bool> watchConnected() async* {
    yield true;
    try {
      await for (final event in _rtdb.ref('.info/connected').onValue) {
        yield event.snapshot.value == true;
      }
    } catch (_) {
      yield true;
    }
  }

  @override
  Future<void> ensureLiveMetaSynced(String gameId) async {
    if (gameId.isEmpty) return;
    try {
      await _fn.httpsCallable('roundTransition').call<Map<String, dynamic>>({
        'gameId': gameId,
        'action': 'sync_live_meta',
      });
    } catch (_) {
      // Ignore if offline; will retry on next tracking start.
    }
  }

  @override
  Future<void> setPresenceOnline({
    required String gameId,
    required String uid,
  }) async {
    if (gameId.isEmpty || uid.isEmpty) return;
    final ref = _rtdb.ref('presence/$gameId/$uid');
    await ref.onDisconnect().set(<String, dynamic>{
      'online': false,
      'lastSeen': ServerValue.timestamp,
    });
    await ref.set(<String, dynamic>{
      'online': true,
      'lastSeen': ServerValue.timestamp,
    });
  }

  String _bucketForRole(bool isHider) => isHider ? 'hiderPrivate' : 'seekers';

  @override
  Future<void> publishLiveLocation({
    required String gameId,
    required String roundId,
    required String uid,
    required bool isHider,
    required LocationBreadcrumb breadcrumb,
    bool writeBreadcrumb = true,
  }) async {
    final bucket = _bucketForRole(isHider);
    final payload = <String, dynamic>{
      'lat': breadcrumb.lat,
      'lng': breadcrumb.lng,
      'speedMps': breadcrumb.speedMps,
      'heading': breadcrumb.heading,
      'accuracyM': breadcrumb.accuracyM,
      'updatedAtEpochMs': breadcrumb.timestampEpochMs,
      'role': breadcrumb.role,
    };
    final liveRef = _rtdb.ref('liveLocations/$gameId/$bucket/$uid');
    if (!writeBreadcrumb) {
      await liveRef.set(payload);
      return;
    }
    await Future.wait([
      liveRef.set(payload),
      _rtdb
          .ref(
            'liveBreadcrumbs/$gameId/$roundId/$bucket/$uid/${breadcrumb.timestampEpochMs}',
          )
          .set(breadcrumb.toJson()),
    ]);
  }

  @override
  Future<void> flushBreadcrumbs({
    required String gameId,
    required String roundId,
    required String uid,
    required bool isHider,
    required List<LocationBreadcrumb> batch,
  }) async {
    if (batch.isEmpty) return;
    final bucket = _bucketForRole(isHider);
    final crumbUpdates = <String, dynamic>{
      for (final crumb in batch) '${crumb.timestampEpochMs}': crumb.toJson(),
    };
    final newest = batch.last;
    final latestPayload = <String, dynamic>{
      'lat': newest.lat,
      'lng': newest.lng,
      'speedMps': newest.speedMps,
      'heading': newest.heading,
      'accuracyM': newest.accuracyM,
      'updatedAtEpochMs': newest.timestampEpochMs,
      'role': newest.role,
    };
    await Future.wait([
      _rtdb
          .ref('liveBreadcrumbs/$gameId/$roundId/$bucket/$uid')
          .update(crumbUpdates),
      _rtdb.ref('liveLocations/$gameId/$bucket/$uid').set(latestPayload),
    ]);
  }
}

/// UI-facing background GPS status for the active round.
class LocationTrackingState {
  const LocationTrackingState({
    this.isTracking = false,
    this.isBusy = false,
    this.isOnline = true,
    this.permission = LocationPermission.denied,
    this.pendingBufferedCount = 0,
    this.lastPublished,
    this.errorMessage,
    this.activeGameId,
  });

  final bool isTracking;
  final bool isBusy;
  final bool isOnline;
  final LocationPermission permission;
  final int pendingBufferedCount;
  final LivePlayerLocation? lastPublished;
  final String? errorMessage;
  final String? activeGameId;

  bool get needsBackgroundUpgrade => permission == LocationPermission.whileInUse;

  bool get isPermanentlyDenied =>
      permission == LocationPermission.deniedForever;

  LocationTrackingState copyWith({
    bool? isTracking,
    bool? isBusy,
    bool? isOnline,
    LocationPermission? permission,
    int? pendingBufferedCount,
    LivePlayerLocation? lastPublished,
    String? errorMessage,
    bool clearError = false,
    String? activeGameId,
  }) {
    return LocationTrackingState(
      isTracking: isTracking ?? this.isTracking,
      isBusy: isBusy ?? this.isBusy,
      isOnline: isOnline ?? this.isOnline,
      permission: permission ?? this.permission,
      pendingBufferedCount: pendingBufferedCount ?? this.pendingBufferedCount,
      lastPublished: lastPublished ?? this.lastPublished,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      activeGameId: activeGameId ?? this.activeGameId,
    );
  }
}

/// Manages foreground-service background GPS streaming & tunnel offline buffering.
class LocationTrackingController extends StateNotifier<LocationTrackingState> {
  LocationTrackingController({
    required LiveLocationRepository repository,
    OfflineBreadcrumbQueue? queue,
  }) : _repo = repository,
       _queue =
           queue ??
           OfflineBreadcrumbQueue(
             storage: SharedPreferencesBreadcrumbStorage(),
           ),
       super(const LocationTrackingState());

  final LiveLocationRepository _repo;
  final OfflineBreadcrumbQueue _queue;

  StreamSubscription<Position>? _posSub;
  StreamSubscription<bool>? _connSub;

  String? _gameId;
  String? _roundId;
  String? _uid;
  bool _isHider = false;
  bool _isEndgame = false;
  LivePlayerLocation? _lastBreadcrumbSent;

  LocationSettings _buildLocationSettings() {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        activityType: ActivityType.otherNavigation,
        distanceFilter: 2,
        pauseLocationUpdatesAutomatically: false,
        allowBackgroundLocationUpdates: true,
        showBackgroundLocationIndicator: true,
      );
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 2,
        intervalDuration: const Duration(seconds: 1),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'Hide + Seek Live GPS',
          notificationText:
              'Streaming transit position & buffering tunnel breadcrumbs.',
          notificationChannelName: 'Hide + Seek Live GPS',
          enableWakeLock: true,
          setOngoing: true,
        ),
      );
    }
    return const LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 2,
    );
  }

  Future<void> refreshPermissionStatus() async {
    try {
      final p = await Geolocator.checkPermission();
      await _queue.ensureLoaded();
      state = state.copyWith(
        permission: p,
        pendingBufferedCount: _queue.pendingCount,
      );
    } catch (_) {
      // Ignore in headless tests.
    }
  }

  /// Ensures foreground (and if denied, requests) location permission,
  /// starts Geolocator stream + RTDB presence + auto-flush listener.
  Future<void> startTracking({
    required String gameId,
    required String roundId,
    required String uid,
    required bool isHider,
    required bool isEndgame,
  }) async {
    _gameId = gameId;
    _roundId = roundId;
    _uid = uid;
    _isHider = isHider;
    _isEndgame = isEndgame;

    if (state.isTracking && state.activeGameId == gameId) {
      return;
    }

    state = state.copyWith(
      isBusy: true,
      clearError: true,
      activeGameId: gameId,
    );

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        state = state.copyWith(
          isBusy: false,
          errorMessage: 'Turn on device Location Services (GPS).',
        );
        return;
      }

      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        state = state.copyWith(
          isBusy: false,
          permission: perm,
          errorMessage: perm == LocationPermission.deniedForever
              ? 'Location permanently denied — open App Settings to allow.'
              : 'Location permission denied.',
        );
        return;
      }

      await _queue.ensureLoaded();
      await _repo.ensureLiveMetaSynced(gameId);
      unawaited(_repo.setPresenceOnline(gameId: gameId, uid: uid));

      await _connSub?.cancel();
      _connSub = _repo.watchConnected().listen((connected) {
        state = state.copyWith(isOnline: connected);
        if (connected) {
          unawaited(flushPending());
        }
      });

      await _posSub?.cancel();
      _posSub = Geolocator.getPositionStream(
        locationSettings: _buildLocationSettings(),
      ).listen(
        (pos) => unawaited(_handlePosition(pos)),
        onError: (err) {
          state = state.copyWith(
            errorMessage: 'GPS stream issue: $err',
          );
        },
      );

      state = state.copyWith(
        isTracking: true,
        isBusy: false,
        permission: perm,
        pendingBufferedCount: _queue.pendingCount,
        clearError: true,
      );

      // Push an initial fix immediately if cached, or request a single quick fix.
      Position? initialPos;
      try {
        initialPos = await Geolocator.getLastKnownPosition();
        initialPos ??= await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 6),
          ),
        );
      } catch (_) {
        // Live stream above will deliver once GPS acquires lock.
      }
      if (initialPos != null) {
        await _handlePosition(initialPos, force: true);
      }
    } catch (e) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: 'Could not start GPS tracking: $e',
      );
    }
  }

  /// Auto-starts live GPS on round entry whenever location permission has
  /// already been granted (without interrupting with an unexpected modal).
  Future<bool> startTrackingIfPermitted({
    required String gameId,
    required String roundId,
    required String uid,
    required bool isHider,
    required bool isEndgame,
  }) async {
    if (state.isTracking && state.activeGameId == gameId) return true;
    try {
      final perm = await Geolocator.checkPermission();
      state = state.copyWith(permission: perm);
      if (perm == LocationPermission.whileInUse ||
          perm == LocationPermission.always) {
        await startTracking(
          gameId: gameId,
          roundId: roundId,
          uid: uid,
          isHider: isHider,
          isEndgame: isEndgame,
        );
        return true;
      }
    } catch (_) {
      // Ignore in headless tests without platform channels.
    }
    return false;
  }

  /// Requests background ("Allow all the time") permission upgrade when on
  /// `whileInUse`, avoiding `geolocator_android`'s `requestPermission()` quirk
  /// that returns `whileInUse` if `ACCESS_BACKGROUND_LOCATION` is already granted.
  Future<void> requestBackgroundUpgrade() async {
    try {
      final current = await Geolocator.checkPermission();
      state = state.copyWith(permission: current);
      if (current == LocationPermission.always) return;

      if (current == LocationPermission.whileInUse) {
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
          await Geolocator.openAppSettings();
          return;
        }
        await Geolocator.requestPermission();
        final verified = await Geolocator.checkPermission();
        state = state.copyWith(permission: verified);
        if (verified == LocationPermission.whileInUse) {
          await Geolocator.openAppSettings();
        }
        return;
      }

      if (current == LocationPermission.denied) {
        await Geolocator.requestPermission();
        final verified = await Geolocator.checkPermission();
        state = state.copyWith(permission: verified);
        if (verified == LocationPermission.whileInUse ||
            verified == LocationPermission.deniedForever) {
          await Geolocator.openAppSettings();
        }
        return;
      }

      if (current == LocationPermission.deniedForever) {
        await Geolocator.openAppSettings();
      }
    } catch (_) {
      await Geolocator.openAppSettings();
    }
  }

  /// Updates role / Endgame throttle rate cleanly if the round transitions.
  void updateSessionContext({
    required String gameId,
    required String roundId,
    required String uid,
    required bool isHider,
    required bool isEndgame,
  }) {
    final roleChanged = _isHider != isHider;
    _gameId = gameId;
    _roundId = roundId;
    _uid = uid;
    _isHider = isHider;
    _isEndgame = isEndgame;
    if (roleChanged && state.isTracking) {
      unawaited(_repo.ensureLiveMetaSynced(gameId));
    }
  }

  /// Publishes a synthetic GPS fix (used by Host Dev Tools for desk testing).
  /// Supply [targetUid] (e.g. `'dev_mock_seeker'`) to place a simulated
  /// teammate/opponent pin without clobbering the real device stream identity.
  Future<void> pushSimulatedFix({
    required String gameId,
    required String roundId,
    required String uid,
    String? targetUid,
    required bool isHider,
    required double lat,
    required double lng,
    double speedMps = 6.5,
    double heading = 90.0,
  }) async {
    final effectiveUid = targetUid ?? uid;
    if (targetUid == null) {
      _gameId = gameId;
      _roundId = roundId;
      _uid = uid;
      _isHider = isHider;
    }
    await _repo.ensureLiveMetaSynced(gameId);
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final crumb = LocationBreadcrumb(
      lat: lat,
      lng: lng,
      speedMps: speedMps,
      heading: heading,
      accuracyM: 8.0,
      timestampEpochMs: nowMs,
      role: isHider ? 'hider' : 'seeker',
    );
    await _publishOrBuffer(
      crumb,
      overrideGameId: gameId,
      overrideRoundId: roundId,
      overrideUid: effectiveUid,
      overrideIsHider: isHider,
    );
  }

  Future<void> _handlePosition(Position pos, {bool force = false}) async {
    final nowMs = pos.timestamp.millisecondsSinceEpoch > 0
        ? pos.timestamp.millisecondsSinceEpoch
        : DateTime.now().millisecondsSinceEpoch;

    if (!force &&
        !shouldPublishLocationPing(
          lastSent: state.lastPublished,
          lat: pos.latitude,
          lng: pos.longitude,
          nowEpochMs: nowMs,
          isEndgame: _isEndgame,
        )) {
      return;
    }

    final recordCrumb =
        force ||
        shouldRecordBreadcrumb(
          lastRecorded: _lastBreadcrumbSent,
          lat: pos.latitude,
          lng: pos.longitude,
          nowEpochMs: nowMs,
          isEndgame: _isEndgame,
        );

    final crumb = LocationBreadcrumb(
      lat: pos.latitude,
      lng: pos.longitude,
      speedMps: pos.speed.isFinite && pos.speed >= 0 ? pos.speed : 0.0,
      heading: pos.heading.isFinite && pos.heading >= 0 ? pos.heading : 0.0,
      accuracyM: pos.accuracy.isFinite ? pos.accuracy : 0.0,
      timestampEpochMs: nowMs,
      role: _isHider ? 'hider' : 'seeker',
    );
    await _publishOrBuffer(crumb, writeBreadcrumb: recordCrumb);
  }

  Future<void> _publishOrBuffer(
    LocationBreadcrumb crumb, {
    bool writeBreadcrumb = true,
    String? overrideGameId,
    String? overrideRoundId,
    String? overrideUid,
    bool? overrideIsHider,
  }) async {
    final gameId = overrideGameId ?? _gameId;
    final roundId = overrideRoundId ?? _roundId;
    final uid = overrideUid ?? _uid;
    final isHider = overrideIsHider ?? _isHider;
    if (gameId == null || roundId == null || uid == null) return;

    final liveLoc = LivePlayerLocation(
      uid: uid,
      lat: crumb.lat,
      lng: crumb.lng,
      speedMps: crumb.speedMps,
      heading: crumb.heading,
      accuracyM: crumb.accuracyM,
      updatedAtEpochMs: crumb.timestampEpochMs,
      role: crumb.role,
    );

    if (!state.isOnline) {
      final count = (writeBreadcrumb || _queue.pendingCount == 0)
          ? await _queue.enqueue(crumb)
          : _queue.pendingCount;
      state = state.copyWith(
        lastPublished: overrideUid == null ? liveLoc : state.lastPublished,
        pendingBufferedCount: count,
      );
      return;
    }

    try {
      await _repo.publishLiveLocation(
        gameId: gameId,
        roundId: roundId,
        uid: uid,
        isHider: isHider,
        breadcrumb: crumb,
        writeBreadcrumb: writeBreadcrumb,
      );
      if (writeBreadcrumb && overrideUid == null) {
        _lastBreadcrumbSent = liveLoc;
      }
      state = state.copyWith(
        lastPublished: overrideUid == null ? liveLoc : state.lastPublished,
        clearError: true,
      );
      if (_queue.pendingCount > 0) {
        unawaited(flushPending());
      }
    } catch (e) {
      final count = (writeBreadcrumb || _queue.pendingCount == 0)
          ? await _queue.enqueue(crumb)
          : _queue.pendingCount;
      final shortErr = e.toString().split('\n').first;
      state = state.copyWith(
        lastPublished: overrideUid == null ? liveLoc : state.lastPublished,
        pendingBufferedCount: count,
        errorMessage: 'RTDB sync paused ($shortErr)',
      );
    }
  }

  /// Flushes offline-buffered tunnel breadcrumbs in chronological order.
  Future<int> flushPending() async {
    final gameId = _gameId;
    final roundId = _roundId;
    final uid = _uid;
    if (gameId == null || roundId == null || uid == null) return 0;

    try {
      final flushed = await _queue.flush((batch) {
        return _repo.flushBreadcrumbs(
          gameId: gameId,
          roundId: roundId,
          uid: uid,
          isHider: _isHider,
          batch: batch,
        );
      });
      state = state.copyWith(pendingBufferedCount: _queue.pendingCount);
      return flushed;
    } catch (_) {
      state = state.copyWith(pendingBufferedCount: _queue.pendingCount);
      return 0;
    }
  }

  Future<void> stopTracking() async {
    await _posSub?.cancel();
    _posSub = null;
    await _connSub?.cancel();
    _connSub = null;
    _lastBreadcrumbSent = null;
    state = state.copyWith(isTracking: false, isBusy: false);
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _connSub?.cancel();
    super.dispose();
  }
}

final liveLocationRepositoryProvider = Provider<LiveLocationRepository>(
  (ref) => FirebaseLiveLocationRepository(),
);

final seekerLocationsProvider =
    StreamProvider.family<Map<String, LivePlayerLocation>, String>((
      ref,
      gameId,
    ) {
      return ref.watch(liveLocationRepositoryProvider).watchSeekerLocations(
        gameId,
      );
    });

typedef HiderLocationKey = ({String gameId, String hiderUid, bool canSeeHider});

/// Strictly returns `null` without subscribing when `!canSeeHider`.
final hiderPrivateLocationProvider =
    StreamProvider.family<LivePlayerLocation?, HiderLocationKey>((ref, key) {
      if (!key.canSeeHider) {
        return Stream<LivePlayerLocation?>.value(null);
      }
      return ref
          .watch(liveLocationRepositoryProvider)
          .watchHiderPrivateLocation(key.gameId, key.hiderUid);
    });

final locationTrackingControllerProvider =
    StateNotifierProvider<LocationTrackingController, LocationTrackingState>((
      ref,
    ) {
      return LocationTrackingController(
        repository: ref.watch(liveLocationRepositoryProvider),
      );
    });
