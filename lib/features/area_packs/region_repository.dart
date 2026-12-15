import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/region_data.dart';

const String kLowerMainlandRegionId = 'lower_mainland_bc';

/// Fetches seeded region polygons, landmasses, elevation grid, and default POIs.
abstract class RegionRepository {
  Future<RegionData?> loadRegion(String regionId);
}

class FirestoreRegionRepository implements RegionRepository {
  FirestoreRegionRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Future<RegionData?> loadRegion(String regionId) async {
    final snapshot = await _firestore.collection('regions').doc(regionId).get();
    final data = snapshot.data();
    if (!snapshot.exists || data == null) {
      return null;
    }
    return RegionData.fromJson(data);
  }
}

final regionRepositoryProvider = Provider<RegionRepository>((ref) {
  return FirestoreRegionRepository();
});

final lowerMainlandRegionProvider = FutureProvider<RegionData?>((ref) {
  return ref.watch(regionRepositoryProvider).loadRegion(kLowerMainlandRegionId);
});
