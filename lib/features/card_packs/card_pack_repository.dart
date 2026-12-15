import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/card_pack.dart';
import '../auth/auth_provider.dart';

/// Persistence contract for customizable Hider Deck packs.
abstract class CardPackRepository {
  Stream<List<CardPack>> watchUserPacks(String ownerUid);

  Future<CardPack> savePack(CardPack pack);

  Future<CardPack> duplicatePack(CardPack source, {required String ownerUid});

  Future<void> deletePack(String packId);
}

/// Cloud Firestore-backed repository storing packs under `cardPacks/{packId}`.
class FirestoreCardPackRepository implements CardPackRepository {
  FirestoreCardPackRepository({FirebaseFirestore? firestore})
    : _firestore = firestore;

  final FirebaseFirestore? _firestore;

  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _db.collection('cardPacks');

  @override
  Stream<List<CardPack>> watchUserPacks(String ownerUid) {
    if (ownerUid.isEmpty) {
      return Stream<List<CardPack>>.value(const <CardPack>[]);
    }
    return _collection
        .where('ownerUid', isEqualTo: ownerUid)
        .snapshots()
        .map((snapshot) {
          final packs = snapshot.docs
              .map((doc) => CardPack.fromJson(doc.id, doc.data()))
              .toList();
          packs.sort((a, b) {
            final aTime = a.updatedAt ?? a.createdAt ?? DateTime(1970);
            final bTime = b.updatedAt ?? b.createdAt ?? DateTime(1970);
            return bTime.compareTo(aTime);
          });
          return packs;
        });
  }

  @override
  Future<CardPack> savePack(CardPack pack) async {
    final now = DateTime.now().toUtc();
    final docRef = pack.id.isEmpty ? _collection.doc() : _collection.doc(pack.id);
    final persisted = pack.copyWith(
      id: docRef.id,
      createdAt: pack.createdAt ?? now,
      updatedAt: now,
    );
    await docRef.set(persisted.toJson(), SetOptions(merge: true));
    return persisted;
  }

  @override
  Future<CardPack> duplicatePack(CardPack source, {required String ownerUid}) {
    final now = DateTime.now().toUtc();
    final copyName = source.name.endsWith('(Copy)')
        ? source.name
        : '${source.name} (Copy)';
    final copy = source.copyWith(
      id: '',
      ownerUid: ownerUid,
      sharedWithUids: const <String>[],
      name: copyName,
      createdAt: now,
      updatedAt: now,
    );
    return savePack(copy);
  }

  @override
  Future<void> deletePack(String packId) async {
    if (packId.isEmpty) return;
    await _collection.doc(packId).delete();
  }
}

/// Overridable repository provider (overridden in unit/widget tests).
final cardPackRepositoryProvider = Provider<CardPackRepository>(
  (ref) => FirestoreCardPackRepository(),
);

/// Live stream of the currently signed-in player's saved Card Packs.
final userCardPacksProvider = StreamProvider<List<CardPack>>((ref) {
  final uid = ref.watch(
    authControllerProvider.select((state) => state.profile?.uid ?? ''),
  );
  if (uid.isEmpty) {
    return Stream<List<CardPack>>.value(const <CardPack>[]);
  }
  return ref.watch(cardPackRepositoryProvider).watchUserPacks(uid);
});
