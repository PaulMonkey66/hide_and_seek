import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Top-level background FCM isolate handler registered in `main()`.
///
/// Android displays the notification payload automatically via the high-importance
/// `hide_and_seek_alerts` notification channel configured in `MainActivity.kt`.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // No-op: high-priority notification payload wakes lock screen via channel.
}

/// Standardized foreground or opened-app push alert payload.
class IncomingPushAlert {
  const IncomingPushAlert({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    this.gameId,
    this.roundId,
    this.questionId,
    required this.receivedAtEpochMs,
  });

  final String id;
  final String type;
  final String title;
  final String body;
  final String? gameId;
  final String? roundId;
  final String? questionId;
  final int receivedAtEpochMs;

  bool get isEndgame => type == 'endgame';

  factory IncomingPushAlert.fromRemoteMessage(RemoteMessage message) {
    final data = message.data;
    final title =
        message.notification?.title ??
        data['title']?.toString() ??
        'Hide + Seek Alert';
    final body =
        message.notification?.body ?? data['body']?.toString() ?? '';
    final gameIdRaw = data['gameId']?.toString().trim();
    final roundIdRaw = data['roundId']?.toString().trim();
    final questionIdRaw = data['questionId']?.toString().trim();
    return IncomingPushAlert(
      id: message.messageId ?? '${DateTime.now().millisecondsSinceEpoch}',
      type: (data['type'] ?? 'phase').toString(),
      title: title,
      body: body,
      gameId: (gameIdRaw != null && gameIdRaw.isNotEmpty) ? gameIdRaw : null,
      roundId: (roundIdRaw != null && roundIdRaw.isNotEmpty)
          ? roundIdRaw
          : null,
      questionId: (questionIdRaw != null && questionIdRaw.isNotEmpty)
          ? questionIdRaw
          : null,
      receivedAtEpochMs: DateTime.now().millisecondsSinceEpoch,
    );
  }
}

/// UI-facing FCM push permission, registration & foreground banner state.
class PushNotificationState {
  const PushNotificationState({
    this.permissionAuthorized = false,
    this.permissionDenied = false,
    this.tokenRegistered = false,
    this.activeAlert,
    this.pendingOpenGameId,
    this.pendingOpenAlertType,
    this.pendingOpenQuestionId,
    this.errorMessage,
  });

  final bool permissionAuthorized;
  final bool permissionDenied;
  final bool tokenRegistered;
  final IncomingPushAlert? activeAlert;
  final String? pendingOpenGameId;
  final String? pendingOpenAlertType;
  final String? pendingOpenQuestionId;
  final String? errorMessage;

  PushNotificationState copyWith({
    bool? permissionAuthorized,
    bool? permissionDenied,
    bool? tokenRegistered,
    IncomingPushAlert? activeAlert,
    bool clearActiveAlert = false,
    String? pendingOpenGameId,
    bool clearPendingOpenGameId = false,
    String? pendingOpenAlertType,
    String? pendingOpenQuestionId,
    bool clearPendingOpenAction = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PushNotificationState(
      permissionAuthorized: permissionAuthorized ?? this.permissionAuthorized,
      permissionDenied: permissionDenied ?? this.permissionDenied,
      tokenRegistered: tokenRegistered ?? this.tokenRegistered,
      activeAlert: clearActiveAlert ? null : (activeAlert ?? this.activeAlert),
      pendingOpenGameId:
          (clearPendingOpenGameId || clearPendingOpenAction)
              ? null
              : (pendingOpenGameId ?? this.pendingOpenGameId),
      pendingOpenAlertType:
          (clearPendingOpenGameId || clearPendingOpenAction)
              ? null
              : (pendingOpenAlertType ?? this.pendingOpenAlertType),
      pendingOpenQuestionId:
          (clearPendingOpenGameId || clearPendingOpenAction)
              ? null
              : (pendingOpenQuestionId ?? this.pendingOpenQuestionId),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Abstract gateway isolating `FirebaseMessaging` + Firestore token persistence.
abstract class PushMessagingGateway {
  Future<AuthorizationStatus> requestPermission();

  Future<String?> getToken();

  Stream<String> onTokenRefresh();

  Stream<IncomingPushAlert> onForegroundMessage();

  Future<IncomingPushAlert?> getInitialOpenedAlert();

  Stream<IncomingPushAlert> onMessageOpenedApp();

  Future<void> saveTokenForUser({required String uid, required String token});

  Future<void> displayForegroundHeadsUp(IncomingPushAlert alert);

  Future<void> clearNativeAlerts();
}

/// Production FCM + Firestore `users/{uid}/private/pushTokens` gateway.
class FirebasePushMessagingGateway implements PushMessagingGateway {
  FirebasePushMessagingGateway({
    FirebaseMessaging? messaging,
    FirebaseFirestore? firestore,
  }) : _messaging = messaging,
       _firestore = firestore;

  final FirebaseMessaging? _messaging;
  final FirebaseFirestore? _firestore;

  static const MethodChannel _alertsChannel = MethodChannel(
    'com.paulmonkey.hideandseek/alerts',
  );

  FirebaseMessaging get _fcm => _messaging ?? FirebaseMessaging.instance;
  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;

  @override
  Future<AuthorizationStatus> requestPermission() async {
    final settings = await _fcm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );
    return settings.authorizationStatus;
  }

  @override
  Future<String?> getToken() => _fcm.getToken();

  @override
  Stream<String> onTokenRefresh() => _fcm.onTokenRefresh;

  @override
  Stream<IncomingPushAlert> onForegroundMessage() =>
      FirebaseMessaging.onMessage.map(IncomingPushAlert.fromRemoteMessage);

  @override
  Future<IncomingPushAlert?> getInitialOpenedAlert() async {
    final msg = await _fcm.getInitialMessage();
    if (msg == null) return null;
    return IncomingPushAlert.fromRemoteMessage(msg);
  }

  @override
  Stream<IncomingPushAlert> onMessageOpenedApp() =>
      FirebaseMessaging.onMessageOpenedApp.map(
        IncomingPushAlert.fromRemoteMessage,
      );

  @override
  Future<void> saveTokenForUser({
    required String uid,
    required String token,
  }) async {
    final cleanToken = token.trim();
    if (uid.trim().isEmpty || cleanToken.isEmpty) return;
    final platform = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
        ? 'ios'
        : 'android';
    await _db
        .collection('users')
        .doc(uid)
        .collection('private')
        .doc('pushTokens')
        .set({
          'tokens': FieldValue.arrayUnion([cleanToken]),
          'platform': platform,
          'updatedAtEpochMs': DateTime.now().millisecondsSinceEpoch,
        }, SetOptions(merge: true));
  }

  @override
  Future<void> displayForegroundHeadsUp(IncomingPushAlert alert) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _alertsChannel.invokeMethod<bool>('showForegroundAlert', {
        'title': alert.title,
        'body': alert.body,
        'isEndgame': alert.isEndgame,
      });
    } catch (_) {
      // Ignore in headless tests without Android platform channel.
    }
  }

  @override
  Future<void> clearNativeAlerts() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _alertsChannel.invokeMethod<bool>('clearAlerts');
    } catch (_) {
      // Ignore in headless tests without Android platform channel.
    }
  }
}

/// Coordinates runtime notification permissions, token sync & foreground alerts.
class PushNotificationController extends StateNotifier<PushNotificationState> {
  PushNotificationController({
    required PushMessagingGateway gateway,
    bool isWebOverride = kIsWeb,
    this.infoAutoDismissDuration = const Duration(seconds: 4),
  }) : _gateway = gateway,
       _isWeb = isWebOverride,
       super(const PushNotificationState());

  final PushMessagingGateway _gateway;
  final bool _isWeb;
  final Duration infoAutoDismissDuration;

  String? _initializedUid;
  StreamSubscription<String>? _tokenSub;
  StreamSubscription<IncomingPushAlert>? _fgSub;
  StreamSubscription<IncomingPushAlert>? _openSub;
  Timer? _autoDismissTimer;

  bool _isGrantedStatus(AuthorizationStatus status) =>
      status == AuthorizationStatus.authorized ||
      status == AuthorizationStatus.provisional;

  /// Requests permission (mobile only), registers FCM token, and attaches listeners.
  Future<void> initializeForUser(String uid) async {
    if (_isWeb || uid.trim().isEmpty) return;
    if (_initializedUid == uid) return;
    _initializedUid = uid;

    await _attachListeners(uid);
    await _requestAndSync(uid);

    try {
      final initial = await _gateway.getInitialOpenedAlert();
      if (initial?.gameId != null) {
        state = state.copyWith(
          pendingOpenGameId: initial!.gameId,
          pendingOpenAlertType: initial.type,
          pendingOpenQuestionId: initial.questionId,
        );
      }
    } catch (_) {
      // Ignore in headless environments.
    }
  }

  /// User-initiated retry if notifications were initially denied.
  Future<void> requestPermissionAndSync(String uid) async {
    if (_isWeb || uid.trim().isEmpty) return;
    await _attachListeners(uid);
    await _requestAndSync(uid);
  }

  Future<void> _attachListeners(String uid) async {
    try {
      await _tokenSub?.cancel();
      _tokenSub = _gateway.onTokenRefresh().listen((token) {
        unawaited(_persistToken(uid, token));
      }, onError: (_) {});

      await _fgSub?.cancel();
      _fgSub = _gateway.onForegroundMessage().listen((alert) {
        if (alert.isEndgame) {
          unawaited(HapticFeedback.heavyImpact());
        } else {
          unawaited(HapticFeedback.mediumImpact());
        }
        unawaited(_gateway.displayForegroundHeadsUp(alert));
        _autoDismissTimer?.cancel();
        state = state.copyWith(activeAlert: alert);
        if (alert.type == 'phase' ||
            alert.type == 'test' ||
            alert.type == 'question_answered') {
          _autoDismissTimer = Timer(infoAutoDismissDuration, () {
            if (!mounted) return;
            if (state.activeAlert?.id == alert.id) {
              state = state.copyWith(clearActiveAlert: true);
            }
          });
        }
      }, onError: (_) {});

      await _openSub?.cancel();
      _openSub = _gateway.onMessageOpenedApp().listen((alert) {
        if (alert.gameId != null) {
          state = state.copyWith(
            pendingOpenGameId: alert.gameId,
            pendingOpenAlertType: alert.type,
            pendingOpenQuestionId: alert.questionId,
          );
        }
      }, onError: (_) {});
    } catch (_) {
      // Ignore in headless widget tests without initialized Firebase.
    }
  }

  Future<void> _requestAndSync(String uid) async {
    try {
      final authStatus = await _gateway.requestPermission();
      final granted = _isGrantedStatus(authStatus);
      state = state.copyWith(
        permissionAuthorized: granted,
        permissionDenied: authStatus == AuthorizationStatus.denied,
        clearError: true,
      );
      if (!granted) return;

      final token = await _gateway.getToken();
      if (token != null && token.trim().isNotEmpty) {
        await _persistToken(uid, token);
      }
    } catch (e) {
      state = state.copyWith(
        errorMessage: 'Push setup skipped ($e)',
      );
    }
  }

  Future<void> _persistToken(String uid, String token) async {
    try {
      await _gateway.saveTokenForUser(uid: uid, token: token);
      state = state.copyWith(tokenRegistered: true, clearError: true);
    } catch (e) {
      state = state.copyWith(errorMessage: 'Could not save push token: $e');
    }
  }

  void dismissActiveAlert() {
    _autoDismissTimer?.cancel();
    state = state.copyWith(clearActiveAlert: true);
  }

  /// Dismisses any lingering in-app banner & OS notifications for an ended game.
  Future<void> clearAlertsForGame(String gameId) async {
    _autoDismissTimer?.cancel();
    final activeGameId = state.activeAlert?.gameId;
    if (state.activeAlert != null &&
        (activeGameId == null || activeGameId == gameId)) {
      state = state.copyWith(clearActiveAlert: true);
    }
    await _gateway.clearNativeAlerts();
  }

  void consumePendingOpenGameId() {
    state = state.copyWith(clearPendingOpenGameId: true);
  }

  void consumePendingOpenAction() {
    state = state.copyWith(clearPendingOpenAction: true);
  }

  @override
  void dispose() {
    _autoDismissTimer?.cancel();
    _tokenSub?.cancel();
    _fgSub?.cancel();
    _openSub?.cancel();
    super.dispose();
  }
}

final pushMessagingGatewayProvider = Provider<PushMessagingGateway>(
  (ref) => FirebasePushMessagingGateway(),
);

final pushNotificationControllerProvider =
    StateNotifierProvider<PushNotificationController, PushNotificationState>(
      (ref) => PushNotificationController(
        gateway: ref.watch(pushMessagingGatewayProvider),
      ),
    );
