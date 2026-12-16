import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/round_state.dart';
import '../../../core/models/transit_data.dart';

/// Repository for round state transitions & Hider-private Hiding Zone streams.
abstract class RoundRepository {
  Stream<RoundState?> watchRound(String gameId, String roundId);

  Stream<HiderPrivateState?> watchHiderPrivate(String gameId, String roundId);

  Future<void> setStartStation({
    required String gameId,
    required TransitHub station,
  });

  Future<void> startHiding({
    required String gameId,
    int? devDurationSec,
  });

  Future<void> lockHidingZone({
    required String gameId,
    required TransitHub station,
    bool autoLocked = false,
  });

  Future<void> beginSeeking({
    required String gameId,
    TransitHub? fallbackStation,
  });

  Future<void> pauseRound({required String gameId});

  Future<void> resumeRound({required String gameId});

  Future<void> triggerEndgame({required String gameId});

  Future<void> markFound({required String gameId});

  Future<void> abandonGame({required String gameId});

  Future<void> devSetPhase({
    required String gameId,
    required RoundPhase targetPhase,
    int? devDurationSec,
  });

  Future<void> devSwapRole({
    required String gameId,
    required String targetUid,
  });

  Future<void> devExpireTimer({required String gameId});

  Future<void> devClearZone({required String gameId});

  Future<void> devResetRound({required String gameId});

  Future<void> devTestPush({required String gameId, int delaySec = 0});
}

/// Production implementation backed by Firestore + Firebase Cloud Functions v2.
class FirebaseRoundRepository implements RoundRepository {
  FirebaseRoundRepository({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  }) : _firestore = firestore,
       _functions = functions;

  final FirebaseFirestore? _firestore;
  final FirebaseFunctions? _functions;

  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;

  FirebaseFunctions get _fn =>
      _functions ?? FirebaseFunctions.instanceFor(region: 'us-central1');

  int? _lastCallableClockOffsetMs;

  int? get lastCallableClockOffsetMs => _lastCallableClockOffsetMs;

  Future<void> _callTransition(Map<String, dynamic> payload) async {
    final callable = _fn.httpsCallable('roundTransition');
    final result = await callable.call<Map<String, dynamic>>(payload);
    final serverNow = (result.data['serverNowEpochMs'] as num?)?.toInt();
    if (serverNow != null) {
      _lastCallableClockOffsetMs =
          serverNow - DateTime.now().millisecondsSinceEpoch;
    }
  }

  @override
  Stream<RoundState?> watchRound(String gameId, String roundId) {
    if (gameId.isEmpty || roundId.isEmpty) {
      return Stream<RoundState?>.value(null);
    }
    return _db
        .collection('games')
        .doc(gameId)
        .collection('rounds')
        .doc(roundId)
        .snapshots()
        .map((doc) {
          final data = doc.data();
          if (!doc.exists || data == null) return null;
          return RoundState.fromJson(doc.id, data);
        });
  }

  @override
  Stream<HiderPrivateState?> watchHiderPrivate(String gameId, String roundId) {
    if (gameId.isEmpty || roundId.isEmpty) {
      return Stream<HiderPrivateState?>.value(null);
    }
    return _db
        .collection('games')
        .doc(gameId)
        .collection('rounds')
        .doc(roundId)
        .collection('hiderPrivate')
        .doc('state')
        .snapshots()
        .map((doc) {
          final data = doc.data();
          if (!doc.exists || data == null) return null;
          return HiderPrivateState.fromJson(data);
        });
  }

  @override
  Future<void> setStartStation({
    required String gameId,
    required TransitHub station,
  }) {
    return _callTransition({
      'gameId': gameId,
      'action': 'set_start_station',
      'stationId': station.hubId,
      'stationName': station.name,
    });
  }

  @override
  Future<void> startHiding({required String gameId, int? devDurationSec}) {
    return _callTransition({
      'gameId': gameId,
      'action': 'start_hiding',
      'devDurationSec': ?devDurationSec,
    });
  }

  @override
  Future<void> lockHidingZone({
    required String gameId,
    required TransitHub station,
    bool autoLocked = false,
  }) {
    return _callTransition({
      'gameId': gameId,
      'action': 'lock_hiding_zone',
      'stationId': station.hubId,
      'stationName': station.name,
      'lat': station.lat,
      'lng': station.lng,
      'autoLocked': autoLocked,
    });
  }

  @override
  Future<void> beginSeeking({
    required String gameId,
    TransitHub? fallbackStation,
  }) {
    return _callTransition({
      'gameId': gameId,
      'action': 'begin_seeking',
      if (fallbackStation != null)
        'fallbackStation': {
          'stationId': fallbackStation.hubId,
          'stationName': fallbackStation.name,
          'lat': fallbackStation.lat,
          'lng': fallbackStation.lng,
        },
    });
  }

  @override
  Future<void> pauseRound({required String gameId}) {
    return _callTransition({
      'gameId': gameId,
      'action': 'pause_round',
    });
  }

  @override
  Future<void> resumeRound({required String gameId}) {
    return _callTransition({
      'gameId': gameId,
      'action': 'resume_round',
    });
  }

  @override
  Future<void> triggerEndgame({required String gameId}) {
    return _callTransition({
      'gameId': gameId,
      'action': 'trigger_endgame',
    });
  }

  @override
  Future<void> markFound({required String gameId}) {
    return _callTransition({
      'gameId': gameId,
      'action': 'mark_found',
    });
  }

  @override
  Future<void> abandonGame({required String gameId}) {
    return _callTransition({
      'gameId': gameId,
      'action': 'abandon_game',
    });
  }

  @override
  Future<void> devSetPhase({
    required String gameId,
    required RoundPhase targetPhase,
    int? devDurationSec,
  }) {
    return _callTransition({
      'gameId': gameId,
      'action': 'dev_set_phase',
      'targetPhase': targetPhase.wireValue,
      'devDurationSec': ?devDurationSec,
    });
  }

  @override
  Future<void> devSwapRole({
    required String gameId,
    required String targetUid,
  }) {
    return _callTransition({
      'gameId': gameId,
      'action': 'dev_swap_role',
      'targetUid': targetUid,
    });
  }

  @override
  Future<void> devExpireTimer({required String gameId}) {
    return _callTransition({
      'gameId': gameId,
      'action': 'dev_expire_timer',
    });
  }

  @override
  Future<void> devClearZone({required String gameId}) {
    return _callTransition({
      'gameId': gameId,
      'action': 'dev_clear_zone',
    });
  }

  @override
  Future<void> devResetRound({required String gameId}) {
    return _callTransition({
      'gameId': gameId,
      'action': 'dev_reset_round',
    });
  }

  @override
  Future<void> devTestPush({required String gameId, int delaySec = 0}) {
    return _callTransition({
      'gameId': gameId,
      'action': 'dev_test_push',
      'delaySec': delaySec,
    });
  }
}

final roundRepositoryProvider = Provider<RoundRepository>(
  (ref) => FirebaseRoundRepository(),
);

/// Server-to-device clock offset (ms) via Firebase RTDB `.info/serverTimeOffset`.
final serverClockOffsetProvider = StreamProvider<int>((ref) async* {
  yield 0;
  try {
    final stream = FirebaseDatabase.instance
        .ref('.info/serverTimeOffset')
        .onValue
        .map((event) => (event.snapshot.value as num?)?.toInt() ?? 0);
    await for (final offset in stream) {
      yield offset;
    }
  } catch (_) {
    yield 0;
  }
});

/// 500ms ticker for smooth zero-jitter tabular `HH:MM:SS` clocks.
final clockTickEpochMsProvider = StreamProvider<int>((ref) async* {
  yield DateTime.now().millisecondsSinceEpoch;
  await for (final _ in Stream<void>.periodic(
    const Duration(milliseconds: 500),
  )) {
    yield DateTime.now().millisecondsSinceEpoch;
  }
});

typedef RoundStreamKey = ({String gameId, String roundId});
typedef HiderPrivateKey = ({String gameId, String roundId, bool isHider});

final roundStateProvider = StreamProvider.family<RoundState?, RoundStreamKey>((
  ref,
  key,
) {
  return ref.watch(roundRepositoryProvider).watchRound(key.gameId, key.roundId);
});

/// Watches `hiderPrivate/state` ONLY when the signed-in user is the Hider.
final hiderPrivateStateProvider =
    StreamProvider.family<HiderPrivateState?, HiderPrivateKey>((ref, key) {
      if (!key.isHider) {
        return Stream<HiderPrivateState?>.value(null);
      }
      return ref
          .watch(roundRepositoryProvider)
          .watchHiderPrivate(key.gameId, key.roundId);
    });
