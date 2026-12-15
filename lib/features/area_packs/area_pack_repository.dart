import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/area_pack.dart';
import '../auth/auth_provider.dart';

/// Persistence contract for user-curated Area Packs.
abstract class AreaPackRepository {
  Stream<List<AreaPack>> watchUserPacks(String ownerUid);
  Future<AreaPack> savePack(AreaPack pack);
  Future<AreaPack> duplicatePack(AreaPack source, {required String ownerUid});
  Future<void> deletePack(String packId);
}

class FirestoreAreaPackRepository implements AreaPackRepository {
  FirestoreAreaPackRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection('areaPacks');

  @override
  Stream<List<AreaPack>> watchUserPacks(String ownerUid) {
    return _collection
        .where('ownerUid', isEqualTo: ownerUid)
        .snapshots()
        .map((snap) {
          final packs = snap.docs
              .map((doc) => AreaPack.fromJson(doc.data(), docId: doc.id))
              .toList();
          packs.sort(
            (a, b) => (b.updatedAt ?? DateTime(1970)).compareTo(
              a.updatedAt ?? DateTime(1970),
            ),
          );
          return packs;
        });
  }

  @override
  Future<AreaPack> savePack(AreaPack pack) async {
    final docId = pack.id.trim().isEmpty ? _collection.doc().id : pack.id;
    final saved = pack.copyWith(id: docId, updatedAt: DateTime.now().toUtc());
    await _collection.doc(docId).set(saved.toJson());
    return saved;
  }

  @override
  Future<AreaPack> duplicatePack(AreaPack source, {required String ownerUid}) {
    final docId = _collection.doc().id;
    final copy = source.copyWith(
      id: docId,
      ownerUid: ownerUid,
      name: '${source.name} (Copy)',
      sharedWithUids: const <String>[],
      usageCount: 0,
      updatedAt: DateTime.now().toUtc(),
    );
    return savePack(copy);
  }

  @override
  Future<void> deletePack(String packId) async {
    await _collection.doc(packId).delete();
  }
}

final areaPackRepositoryProvider = Provider<AreaPackRepository>((ref) {
  return FirestoreAreaPackRepository();
});

final userAreaPacksProvider = StreamProvider<List<AreaPack>>((ref) {
  final auth = ref.watch(authControllerProvider);
  final uid = auth.profile?.uid;
  if (uid == null) {
    return Stream<List<AreaPack>>.value(const <AreaPack>[]);
  }
  return ref.watch(areaPackRepositoryProvider).watchUserPacks(uid);
});
