import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/models/user_profile.dart';
import 'firebase_bootstrap.dart';

/// Authentication lifecycle state for routing and UI.
enum AuthStatus { loading, unauthenticated, authenticated }

/// Immutable state snapshot exposed by [AuthController].
class AuthState {
  const AuthState({
    required this.status,
    this.profile,
    this.isBusy = false,
    this.errorMessage,
    this.usingEmulator = useFirebaseEmulator,
  });

  const AuthState.loading({bool usingEmulator = useFirebaseEmulator})
    : this(status: AuthStatus.loading, usingEmulator: usingEmulator);

  const AuthState.unauthenticated({
    String? errorMessage,
    bool usingEmulator = useFirebaseEmulator,
  }) : this(
         status: AuthStatus.unauthenticated,
         errorMessage: errorMessage,
         usingEmulator: usingEmulator,
       );

  const AuthState.authenticated(
    UserProfile profile, {
    bool isBusy = false,
    String? errorMessage,
    bool usingEmulator = useFirebaseEmulator,
  }) : this(
         status: AuthStatus.authenticated,
         profile: profile,
         isBusy: isBusy,
         errorMessage: errorMessage,
         usingEmulator: usingEmulator,
       );

  final AuthStatus status;
  final UserProfile? profile;
  final bool isBusy;
  final String? errorMessage;
  final bool usingEmulator;

  bool get isAuthenticated =>
      status == AuthStatus.authenticated && profile != null;

  bool get isLoading => status == AuthStatus.loading;

  AuthState copyWith({
    AuthStatus? status,
    UserProfile? profile,
    bool clearProfile = false,
    bool? isBusy,
    String? errorMessage,
    bool clearError = false,
    bool? usingEmulator,
  }) {
    return AuthState(
      status: status ?? this.status,
      profile: clearProfile ? null : (profile ?? this.profile),
      isBusy: isBusy ?? this.isBusy,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      usingEmulator: usingEmulator ?? this.usingEmulator,
    );
  }
}

/// Exception surfaced when a user cancels an interactive sign-in flow.
class AuthCancelledException implements Exception {
  const AuthCancelledException();

  @override
  String toString() => 'Sign-in cancelled.';
}

/// Authentication & user-profile persistence contract.
abstract class AuthRepository {
  Stream<UserProfile?> watchSignedInUser();

  Future<UserProfile> signInWithGoogle();

  Future<UserProfile> signInWithApple();

  Future<void> signOut();
}

/// Production Firebase Auth + Firestore `users/{uid}` repository.
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    GoogleSignIn? googleSignIn,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _firestore = firestore ?? FirebaseFirestore.instance,
       _googleSignIn = googleSignIn;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final GoogleSignIn? _googleSignIn;

  GoogleSignIn get _resolvedGoogleSignIn =>
      _googleSignIn ?? GoogleSignIn(scopes: const <String>['email', 'profile']);

  @override
  Stream<UserProfile?> watchSignedInUser() {
    return _auth.authStateChanges().asyncMap((user) async {
      if (user == null) return null;
      return _loadOrCreateProfile(user);
    });
  }

  @override
  Future<UserProfile> signInWithGoogle() async {
    UserCredential credential;
    if (kIsWeb) {
      final provider = GoogleAuthProvider()..addScope('email');
      credential = await _auth.signInWithPopup(provider);
    } else {
      final account = await _resolvedGoogleSignIn.signIn();
      if (account == null) {
        throw const AuthCancelledException();
      }
      final googleAuth = await account.authentication;
      final oauthCredential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      credential = await _auth.signInWithCredential(oauthCredential);
    }

    final user = credential.user;
    if (user == null) {
      throw StateError('Google sign-in returned no Firebase user.');
    }
    return _upsertUserProfile(user);
  }

  @override
  Future<UserProfile> signInWithApple() async {
    final provider = AppleAuthProvider()
      ..addScope('email')
      ..addScope('name');

    final UserCredential credential = kIsWeb
        ? await _auth.signInWithPopup(provider)
        : await _auth.signInWithProvider(provider);

    final user = credential.user;
    if (user == null) {
      throw StateError('Apple sign-in returned no Firebase user.');
    }
    return _upsertUserProfile(user);
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    if (!kIsWeb) {
      try {
        await _resolvedGoogleSignIn.signOut();
      } catch (_) {
        // Ignore if user signed in via Apple rather than Google.
      }
    }
  }

  Future<UserProfile> _loadOrCreateProfile(User firebaseUser) async {
    try {
      final docRef = _firestore.collection('users').doc(firebaseUser.uid);
      final snapshot = await docRef.get();
      if (snapshot.exists && snapshot.data() != null) {
        return UserProfile.fromMap(firebaseUser.uid, snapshot.data()!);
      }
      return await _upsertUserProfile(firebaseUser);
    } catch (_) {
      // Offline or cold-cache fallback using FirebaseAuth claims.
      return _profileFromFirebaseUser(firebaseUser);
    }
  }

  Future<UserProfile> _upsertUserProfile(User firebaseUser) async {
    final docRef = _firestore.collection('users').doc(firebaseUser.uid);
    final baseProfile = _profileFromFirebaseUser(firebaseUser);
    try {
      final existing = await docRef.get();
      final existingData = existing.data();
      final payload = <String, dynamic>{
        'uid': firebaseUser.uid,
        'displayName': baseProfile.displayName,
        'email': baseProfile.email,
        'photoUrl': baseProfile.photoUrl,
        'providerIds': baseProfile.providerIds,
        'lastSignedInAt': FieldValue.serverTimestamp(),
        if (!existing.exists) 'createdAt': FieldValue.serverTimestamp(),
        if (existingData == null || existingData['careerStats'] == null)
          'careerStats': const CareerStats().toMap(),
      };
      await docRef.set(payload, SetOptions(merge: true));

      final updated = await docRef.get();
      if (updated.exists && updated.data() != null) {
        return UserProfile.fromMap(firebaseUser.uid, updated.data()!);
      }
      return baseProfile;
    } catch (_) {
      return baseProfile;
    }
  }

  UserProfile _profileFromFirebaseUser(User user) {
    final email = user.email?.trim();
    final rawName = user.displayName?.trim();
    final fallbackName = (email != null && email.isNotEmpty)
        ? email.split('@').first
        : 'Hide + Seek Player';

    return UserProfile(
      uid: user.uid,
      displayName: (rawName != null && rawName.isNotEmpty)
          ? rawName
          : fallbackName,
      email: (email != null && email.isNotEmpty) ? email : null,
      photoUrl: user.photoURL,
      providerIds: user.providerData
          .map((info) => info.providerId)
          .where((id) => id.isNotEmpty)
          .toList(),
      createdAt: user.metadata.creationTime,
      lastSignedInAt: user.metadata.lastSignInTime,
    );
  }
}

/// Manages authentication state transitions for UI and GoRouter redirects.
class AuthController extends StateNotifier<AuthState> {
  AuthController(
    this._repository, {
    bool usingEmulator = useFirebaseEmulator,
  }) : super(AuthState.loading(usingEmulator: usingEmulator)) {
    _subscription = _repository.watchSignedInUser().listen(
      (profile) {
        if (profile == null) {
          state = AuthState.unauthenticated(
            errorMessage: state.errorMessage,
            usingEmulator: state.usingEmulator,
          );
        } else {
          state = AuthState.authenticated(
            profile,
            usingEmulator: state.usingEmulator,
          );
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        state = AuthState.unauthenticated(
          errorMessage: _friendlyError(error),
          usingEmulator: state.usingEmulator,
        );
      },
    );
  }

  final AuthRepository _repository;
  StreamSubscription<UserProfile?>? _subscription;

  Future<void> signInWithGoogle() => _runSignIn(_repository.signInWithGoogle);

  Future<void> signInWithApple() => _runSignIn(_repository.signInWithApple);

  Future<void> signOut() async {
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      await _repository.signOut();
      state = AuthState.unauthenticated(usingEmulator: state.usingEmulator);
    } catch (error) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: _friendlyError(error),
      );
    }
  }

  void clearError() {
    if (state.errorMessage != null) {
      state = state.copyWith(clearError: true);
    }
  }

  Future<void> _runSignIn(Future<UserProfile> Function() action) async {
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      final profile = await action();
      state = AuthState.authenticated(
        profile,
        usingEmulator: state.usingEmulator,
      );
    } on AuthCancelledException {
      state = state.copyWith(isBusy: false);
    } catch (error) {
      state = AuthState.unauthenticated(
        errorMessage: _friendlyError(error),
        usingEmulator: state.usingEmulator,
      );
    }
  }

  String _friendlyError(Object error) {
    if (error is FirebaseAuthException) {
      return error.message ?? 'Authentication failed (${error.code}).';
    }
    return error.toString().replaceFirst('Exception: ', '');
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

/// Provides the active [AuthRepository] (overridable in widget/unit tests).
final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => FirebaseAuthRepository(),
);

/// Provides reactive [AuthState] for widgets and router redirects.
final authControllerProvider = StateNotifierProvider<AuthController, AuthState>(
  (ref) => AuthController(ref.watch(authRepositoryProvider)),
);

/// Bridges Riverpod [authControllerProvider] changes to GoRouter's
/// `refreshListenable`.
final authRefreshListenableProvider = Provider<ChangeNotifier>((ref) {
  final notifier = _AuthRouterNotifier();
  ref.listen<AuthState>(authControllerProvider, (prev, next) {
    if (prev?.status != next.status || prev?.profile?.uid != next.profile?.uid) {
      notifier.ping();
    }
  });
  ref.onDispose(notifier.dispose);
  return notifier;
});

class _AuthRouterNotifier extends ChangeNotifier {
  void ping() => notifyListeners();
}
