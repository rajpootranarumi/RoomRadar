import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../controllers/auth_controller.dart';

class StartupService {
  StartupService._();

  static bool _initialized = false;

  // ==========================================
  // INITIALIZE APPLICATION SERVICES
  // ==========================================

  static void initialize() {
    if (_initialized) {
      return;
    }

    final stopwatch = Stopwatch()..start();

    // Obtain existing Firebase service instances
    final auth = FirebaseAuth.instance;
    FirebaseFirestore.instance;

    debugPrint('[STARTUP] Firebase services ready');

    // Register AuthController only once
    if (!Get.isRegistered<AuthController>()) {
      Get.put(AuthController(), permanent: true);
    }

    final controller = Get.find<AuthController>();

    // Check whether a previous session is available
    final user = auth.currentUser;

    // Prefetch verified user's profile
    // without blocking application startup
    if (user != null && user.emailVerified) {
      unawaited(_preloadProfile(controller, user.uid));
    }

    _initialized = true;

    stopwatch.stop();

    debugPrint(
      '[PERFORMANCE] Startup services: '
      '${stopwatch.elapsedMilliseconds} ms',
    );
  }

  // ==========================================
  // BACKGROUND PROFILE PRELOADING
  // ==========================================

  static Future<void> _preloadProfile(
    AuthController controller,
    String uid,
  ) async {
    final stopwatch = Stopwatch()..start();

    try {
      await controller.service.getProfile(uid);

      debugPrint('[STARTUP] User profile preloaded');
    } catch (_) {
      // AuthGate will handle profile loading errors
      debugPrint('[STARTUP] Profile preload unavailable');
    } finally {
      stopwatch.stop();

      debugPrint(
        '[PERFORMANCE] Profile preload: '
        '${stopwatch.elapsedMilliseconds} ms',
      );
    }
  }
}
