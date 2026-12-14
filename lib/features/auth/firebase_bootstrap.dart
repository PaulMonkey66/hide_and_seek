import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';

/// Enables local Firebase Emulator Suite wiring when built with
/// `--dart-define=USE_FIREBASE_EMULATOR=true`.
const bool useFirebaseEmulator = bool.fromEnvironment('USE_FIREBASE_EMULATOR');

/// Host used for Firebase Emulators (`10.0.2.2` automatically maps to the host
/// machine when running on an Android emulator unless overridden).
const String firebaseEmulatorHost = String.fromEnvironment(
  'FIREBASE_EMULATOR_HOST',
  defaultValue: 'localhost',
);

/// Initializes Firebase Core and optionally wires Auth, Firestore, RTDB, and
/// Storage to the local Firebase Emulator Suite.
Future<void> initializeFirebaseServices() async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  if (!useFirebaseEmulator) return;

  final host =
      (!kIsWeb &&
          defaultTargetPlatform == TargetPlatform.android &&
          firebaseEmulatorHost == 'localhost')
      ? '10.0.2.2'
      : firebaseEmulatorHost;

  await FirebaseAuth.instance.useAuthEmulator(host, 9099);
  FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
  FirebaseDatabase.instance.useDatabaseEmulator(host, 9000);
  await FirebaseStorage.instance.useStorageEmulator(host, 9199);
}
