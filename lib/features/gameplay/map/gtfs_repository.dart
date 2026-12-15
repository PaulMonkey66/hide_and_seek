import 'dart:convert';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/transit_data.dart';

const String kLowerMainlandGtfsStoragePath =
    'regions/lower_mainland_bc/gtfs_normalized.json';

/// Loads normalized regional GTFS static datasets (`gtfs_normalized.json`).
abstract class GtfsRepository {
  Future<GtfsDataset> loadLowerMainland();
}

/// Reads `regions/lower_mainland_bc/gtfs_normalized.json` from Firebase Storage.
class FirebaseStorageGtfsRepository implements GtfsRepository {
  FirebaseStorageGtfsRepository({FirebaseStorage? storage})
    : _storage = storage ?? FirebaseStorage.instance;

  final FirebaseStorage _storage;

  @override
  Future<GtfsDataset> loadLowerMainland() async {
    final bytes = await _storage
        .ref(kLowerMainlandGtfsStoragePath)
        .getData(15 * 1024 * 1024);
    if (bytes == null || bytes.isEmpty) {
      throw StateError(
        'Empty response reading $kLowerMainlandGtfsStoragePath from Storage.',
      );
    }
    final decoded = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    return GtfsDataset.fromJson(decoded);
  }
}

final gtfsRepositoryProvider = Provider<GtfsRepository>((ref) {
  return FirebaseStorageGtfsRepository();
});

final lowerMainlandGtfsProvider = FutureProvider<GtfsDataset>((ref) {
  return ref.watch(gtfsRepositoryProvider).loadLowerMainland();
});
