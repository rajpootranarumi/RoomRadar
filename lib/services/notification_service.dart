import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

class NotificationService {
  // ==========================================
  // SINGLETON SERVICE
  // ==========================================

  static final NotificationService _instance = NotificationService._internal();

  factory NotificationService() => _instance;

  NotificationService._internal();

  static const vapidKey = String.fromEnvironment('FCM_VAPID_KEY');

  final FirebaseMessaging messaging = FirebaseMessaging.instance;

  final FirebaseFirestore db = FirebaseFirestore.instance;

  String? currentUid;
  String? currentToken;

  int generation = 0;

  StreamSubscription<String>? refreshSubscription;

  Future<void>? registrationRequest;

  Future<void> _operationQueue = Future<void>.value();

  // ==========================================
  // SUPPORTED PLATFORMS
  // ==========================================

  bool get supported =>
      kIsWeb || defaultTargetPlatform == TargetPlatform.android;

  bool get isRegistered => currentToken != null;

  Stream<RemoteMessage> get foregroundMessages => FirebaseMessaging.onMessage;

  // ==========================================
  // VERIFY CURRENT SESSION
  // ==========================================

  bool isCurrentSession(String uid, int sessionGeneration) {
    return currentUid == uid &&
        generation == sessionGeneration &&
        FirebaseAuth.instance.currentUser?.uid == uid;
  }

  bool permissionGranted(AuthorizationStatus status) {
    return status == AuthorizationStatus.authorized ||
        status == AuthorizationStatus.provisional;
  }

  // ==========================================
  // SERIALIZE TOKEN OPERATIONS
  // ==========================================

  Future<void> _serialize(Future<void> Function() operation) {
    final task = _operationQueue.then((_) => operation());

    _operationQueue = task.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {},
    );

    return task;
  }

  // ==========================================
  // PREPARE CAMPUS USER NOTIFICATIONS
  // ==========================================

  void prepare(String uid) {
    if (!supported) return;

    if (FirebaseAuth.instance.currentUser?.uid != uid) {
      return;
    }

    if (currentUid == uid) return;

    // Clean up a previous account if necessary.

    if (currentUid != null) {
      unawaited(unregister());
    }

    currentUid = uid;

    currentToken = null;

    registrationRequest = null;

    generation++;

    final sessionGeneration = generation;

    unawaited(refreshSubscription?.cancel() ?? Future<void>.value());

    // Automatically handle refreshed FCM tokens.

    refreshSubscription = messaging.onTokenRefresh.listen(
      (token) async {
        if (!isCurrentSession(uid, sessionGeneration)) {
          return;
        }

        try {
          await register(uid, sessionGeneration);
        } catch (e) {
          debugPrint('[FCM] Token refresh failed: ${e.runtimeType}');
        }
      },

      onError: (Object error) {
        debugPrint('[FCM] Listener error: ${error.runtimeType}');
      },
    );

    // Restore previously granted permissions
    // without blocking the login process.

    unawaited(restoreRegistration(uid, sessionGeneration));
  }

  // ==========================================
  // RESTORE EXISTING PERMISSIONS
  // ==========================================

  Future<void> restoreRegistration(String uid, int sessionGeneration) async {
    try {
      if (!isCurrentSession(uid, sessionGeneration)) {
        return;
      }

      final settings = await messaging.getNotificationSettings();

      if (permissionGranted(settings.authorizationStatus) &&
          isCurrentSession(uid, sessionGeneration)) {
        await register(uid, sessionGeneration);
      }
    } catch (e) {
      debugPrint(
        '[FCM] Automatic registration unavailable: '
        '${e.runtimeType}',
      );
    }
  }

  // ==========================================
  // ENABLE NOTIFICATIONS
  // ==========================================

  Future<String?> enable() async {
    if (!supported) {
      return 'Use Android or a supported web browser.';
    }

    final uid = currentUid;

    final sessionGeneration = generation;

    if (uid == null || !isCurrentSession(uid, sessionGeneration)) {
      return 'Login as a verified campus user first.';
    }

    if (kIsWeb && vapidKey.isEmpty) {
      return 'Missing web FCM VAPID key.';
    }

    try {
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (!isCurrentSession(uid, sessionGeneration)) {
        return 'Your login session has changed.';
      }

      if (!permissionGranted(settings.authorizationStatus)) {
        return 'Notification permission was denied. '
            'Check your browser or device settings.';
      }

      await register(uid, sessionGeneration);

      if (!isCurrentSession(uid, sessionGeneration)) {
        return 'Your login session has changed.';
      }

      if (currentToken == null) {
        return 'Device registration was unsuccessful.';
      }

      return null;
    } catch (e) {
      debugPrint('[FCM] Enable failed: ${e.runtimeType}');

      return 'Unable to enable notifications. '
          'Check your connection and FCM configuration.';
    }
  }

  // ==========================================
  // PREVENT DUPLICATE REGISTRATION
  // ==========================================

  Future<void> register(String uid, int sessionGeneration) {
    if (!isCurrentSession(uid, sessionGeneration)) {
      return Future<void>.value();
    }

    if (registrationRequest != null) {
      return registrationRequest!;
    }

    late final Future<void> request;

    request = _serialize(() => fetchAndStoreToken(uid, sessionGeneration))
        .whenComplete(() {
          if (identical(registrationRequest, request)) {
            registrationRequest = null;
          }
        });

    registrationRequest = request;

    return request;
  }

  // ==========================================
  // RETRIEVE DEVICE TOKEN
  // ==========================================

  Future<void> fetchAndStoreToken(String uid, int sessionGeneration) async {
    if (!isCurrentSession(uid, sessionGeneration)) {
      return;
    }

    if (kIsWeb && vapidKey.isEmpty) {
      throw StateError('Missing FCM_VAPID_KEY.');
    }

    final token = await messaging.getToken(vapidKey: kIsWeb ? vapidKey : null);

    if (!isCurrentSession(uid, sessionGeneration)) {
      return;
    }

    if (token == null || token.isEmpty) {
      throw StateError('FCM token unavailable.');
    }

    await storeToken(uid, token, sessionGeneration);
  }

  // ==========================================
  // FIRESTORE DEVICE REFERENCE
  // ==========================================

  DocumentReference<Map<String, dynamic>> deviceReference(
    String uid,
    String token,
  ) {
    return db.collection('users').doc(uid).collection('devices').doc(token);
  }

  // ==========================================
  // STORE TOKEN IN FIRESTORE
  // ==========================================

  Future<void> storeToken(
    String uid,
    String token,
    int sessionGeneration,
  ) async {
    if (!isCurrentSession(uid, sessionGeneration)) {
      return;
    }

    if (currentToken == token) return;

    final previousToken = currentToken;

    await deviceReference(
      uid,
      token,
    ).set({'token': token, 'updatedAt': FieldValue.serverTimestamp()});

    // Avoid leaving a token registered after
    // the active login session has changed.

    if (!isCurrentSession(uid, sessionGeneration)) {
      if (FirebaseAuth.instance.currentUser?.uid == uid) {
        try {
          await deviceReference(uid, token).delete();
        } catch (_) {}
      }

      return;
    }

    currentToken = token;

    // Remove the previous token when it changes.

    if (previousToken != null && previousToken != token) {
      try {
        await deviceReference(uid, previousToken).delete();
      } catch (e) {
        debugPrint('[FCM] Previous token cleanup failed.');
      }
    }

    debugPrint('[FCM] Campus user device registered successfully.');
  }

  // ==========================================
  // LOGOUT CLEANUP
  // ==========================================

  Future<void> unregister() async {
    final uid = currentUid;

    final token = currentToken;

    generation++;

    currentUid = null;

    currentToken = null;

    registrationRequest = null;

    final subscription = refreshSubscription;

    refreshSubscription = null;

    final cancellation = subscription?.cancel() ?? Future<void>.value();

    final cleanup = _serialize(() async {
      try {
        await cancellation;
      } catch (_) {}

      if (uid == null) return;

      // Remove the user's registered device while
      // Firebase Authentication is still active.

      if (token != null && FirebaseAuth.instance.currentUser?.uid == uid) {
        try {
          await deviceReference(uid, token).delete();
        } catch (e) {
          debugPrint('[FCM] Device document cleanup failed.');
        }
      }

      // Invalidate the device's existing FCM token.

      if (supported) {
        try {
          await messaging.deleteToken();
        } catch (e) {
          debugPrint('[FCM] Device token cleanup failed.');
        }
      }
    });

    try {
      await cleanup.timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint('[FCM] Logout cleanup incomplete.');
    }
  }
}
