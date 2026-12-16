import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/area_pack.dart';
import '../../core/models/card_pack.dart';
import '../../core/models/game_session.dart';
import '../../core/utils/geo_polygon_utils.dart';
import '../auth/auth_provider.dart';

/// Persistence & Cloud Function orchestration for live game lobbies.
abstract class GameRepository {
  Stream<List<GameSession>> watchActiveGamesForUser(String uid);

  Stream<GameSession?> watchGame(String gameId);

  Future<({String gameId, String roomCode})> createGame({
    required AreaPack areaPack,
    required CardPack cardPack,
    required GameScale scale,
    required String unitSystem,
    required AnsweringPolicy answeringPolicy,
    required bool etaDefaultEnabled,
    bool isDevMode = false,
    required String hostDisplayName,
    String? hostPhotoUrl,
  });

  Future<({String gameId, String roomCode, bool alreadyJoined})> joinGame({
    required String roomCode,
    required String displayName,
    String? photoUrl,
  });

  Future<void> updateLobby({
    required String gameId,
    required String action,
    String? targetUid,
    List<String>? rotationOrder,
  });

  Future<void> deleteGames(List<String> gameIds);

  Future<AreaPack?> loadAreaPackSnapshot(String storagePath);
}

/// Production implementation backed by Firestore + Cloud Functions v2 + Cloud Storage.
class FirebaseGameRepository implements GameRepository {
  FirebaseGameRepository({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
    FirebaseStorage? storage,
  }) : _firestore = firestore,
       _functions = functions,
       _storage = storage;

  final FirebaseFirestore? _firestore;
  final FirebaseFunctions? _functions;
  final FirebaseStorage? _storage;

  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;

  FirebaseFunctions get _fn =>
      _functions ?? FirebaseFunctions.instanceFor(region: 'us-central1');

  FirebaseStorage get _store => _storage ?? FirebaseStorage.instance;

  @override
  Stream<List<GameSession>> watchActiveGamesForUser(String uid) {
    if (uid.isEmpty) {
      return Stream<List<GameSession>>.value(const <GameSession>[]);
    }
    return _db
        .collection('games')
        .where('playerUids', arrayContains: uid)
        .snapshots()
        .map((snap) {
          final games = snap.docs
              .map((doc) => GameSession.fromJson(doc.id, doc.data()))
              .where((g) => g.isVisibleOnHome())
              .toList();
          games.sort(
            (a, b) => b.updatedAtEpochMs.compareTo(a.updatedAtEpochMs),
          );
          return games;
        });
  }

  @override
  Stream<GameSession?> watchGame(String gameId) {
    if (gameId.isEmpty) return Stream<GameSession?>.value(null);
    return _db.collection('games').doc(gameId).snapshots().map((doc) {
      final data = doc.data();
      if (!doc.exists || data == null) return null;
      return GameSession.fromJson(doc.id, data);
    });
  }

  @override
  Future<({String gameId, String roomCode})> createGame({
    required AreaPack areaPack,
    required CardPack cardPack,
    required GameScale scale,
    required String unitSystem,
    required AnsweringPolicy answeringPolicy,
    required bool etaDefaultEnabled,
    bool isDevMode = false,
    required String hostDisplayName,
    String? hostPhotoUrl,
  }) async {
    final callable = _fn.httpsCallable('createGame');
    final result = await callable.call<Map<String, dynamic>>({
      'areaPackSnapshot': areaPack.toJson(),
      'cardPackSnapshot': cardPack.toJson(),
      'scale': scale.wireValue,
      'unitSystem': unitSystem,
      'answeringPolicy': answeringPolicy.toJson(),
      'etaDefaultEnabled': etaDefaultEnabled,
      'isDevMode': isDevMode,
      'hostDisplayName': hostDisplayName,
      'hostPhotoUrl': ?hostPhotoUrl,
    });
    final data = Map<String, dynamic>.from(result.data);
    return (
      gameId: (data['gameId'] ?? '').toString(),
      roomCode: (data['roomCode'] ?? '').toString(),
    );
  }

  @override
  Future<({String gameId, String roomCode, bool alreadyJoined})> joinGame({
    required String roomCode,
    required String displayName,
    String? photoUrl,
  }) async {
    final callable = _fn.httpsCallable('joinGame');
    final result = await callable.call<Map<String, dynamic>>({
      'roomCode': roomCode,
      'displayName': displayName,
      'photoUrl': ?photoUrl,
    });
    final data = Map<String, dynamic>.from(result.data);
    return (
      gameId: (data['gameId'] ?? '').toString(),
      roomCode: (data['roomCode'] ?? '').toString(),
      alreadyJoined: data['alreadyJoined'] == true,
    );
  }

  @override
  Future<void> updateLobby({
    required String gameId,
    required String action,
    String? targetUid,
    List<String>? rotationOrder,
  }) async {
    final callable = _fn.httpsCallable('updateLobbyAndStart');
    await callable.call<Map<String, dynamic>>({
      'gameId': gameId,
      'action': action,
      'targetUid': ?targetUid,
      'rotationOrder': ?rotationOrder,
    });
  }

  @override
  Future<void> deleteGames(List<String> gameIds) async {
    if (gameIds.isEmpty) return;
    final callable = _fn.httpsCallable('deleteGame');
    await callable.call<Map<String, dynamic>>({'gameIds': gameIds});
  }

  @override
  Future<AreaPack?> loadAreaPackSnapshot(String storagePath) async {
    if (storagePath.isEmpty) return null;
    final bytes = await _store.ref(storagePath).getData(4 * 1024 * 1024);
    if (bytes == null) return null;
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map) return null;
    return AreaPack.fromJson(Map<String, dynamic>.from(decoded));
  }
}

final gameRepositoryProvider = Provider<GameRepository>(
  (ref) => FirebaseGameRepository(),
);

final activeUserGamesProvider = StreamProvider<List<GameSession>>((ref) {
  final uid = ref.watch(
    authControllerProvider.select((state) => state.profile?.uid ?? ''),
  );
  if (uid.isEmpty) {
    return Stream<List<GameSession>>.value(const <GameSession>[]);
  }
  return ref.watch(gameRepositoryProvider).watchActiveGamesForUser(uid);
});

final gameSessionProvider = StreamProvider.family<GameSession?, String>((
  ref,
  gameId,
) {
  return ref.watch(gameRepositoryProvider).watchGame(gameId);
});

final areaPackSnapshotProvider = FutureProvider.family<AreaPack?, String>((
  ref,
  storagePath,
) {
  return ref.watch(gameRepositoryProvider).loadAreaPackSnapshot(storagePath);
});
