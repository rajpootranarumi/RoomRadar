import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'firebase_options.dart';

import 'config/app_routes.dart';
import 'config/supabase_config.dart';

import 'services/startup_service.dart';

import 'controllers/appearance_controller.dart';
import 'ui/appearance_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final totalTimer = Stopwatch()..start();

  debugPrint('========== ROOMRADAR STARTUP ==========');

  // ==========================================
  // 1. INITIALIZE FIREBASE
  // ==========================================

  final firebaseTimer = Stopwatch()..start();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  firebaseTimer.stop();

  debugPrint(
    '[STARTUP] Firebase initialized in '
    '${firebaseTimer.elapsedMilliseconds} ms',
  );

  // ==========================================
  // 2. CONFIGURE FIRESTORE CACHE
  // ==========================================

  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS)) {
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: 50 * 1024 * 1024,
    );

    debugPrint('[STARTUP] Firestore offline cache enabled');
  } else {
    debugPrint('[STARTUP] Default Firestore cache enabled');
  }

  // ==========================================
  // 3. CONFIGURE SQLITE
  // ==========================================

  final sqliteTimer = Stopwatch()..start();

  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWeb;

    debugPrint('[STARTUP] SQLite Web configured');
  } else {
    debugPrint('[STARTUP] Native SQLite selected');
  }

  sqliteTimer.stop();

  debugPrint(
    '[PERFORMANCE] SQLite configuration: '
    '${sqliteTimer.elapsedMilliseconds} ms',
  );

  // ==========================================
  // 4. INITIALIZE SUPABASE
  // ==========================================

  final supabaseTimer = Stopwatch()..start();

  await Supabase.initialize(
    url: SupabaseConfig.url,

    publishableKey: SupabaseConfig.publishableKey,

    accessToken: () async {
      return await FirebaseAuth.instance.currentUser?.getIdToken();
    },
  );

  supabaseTimer.stop();

  debugPrint(
    '[STARTUP] Supabase initialized in '
    '${supabaseTimer.elapsedMilliseconds} ms',
  );

  // ==========================================
  // 5. INITIALIZE APPLICATION SERVICES
  // ==========================================

  StartupService.initialize();

  // ==========================================
  // 6. LOAD SAVED APPEARANCE
  // ==========================================

  final appearanceTimer = Stopwatch()..start();

  await AppearanceController.instance.initialize();

  appearanceTimer.stop();

  debugPrint(
    '[STARTUP] Appearance initialized in '
    '${appearanceTimer.elapsedMilliseconds} ms',
  );

  // ==========================================
  // 7. LAUNCH APPLICATION
  // ==========================================

  totalTimer.stop();

  debugPrint(
    '[PERFORMANCE] Total initialization time: '
    '${totalTimer.elapsedMilliseconds} ms',
  );

  debugPrint('========== ROOMRADAR READY ==========');

  runApp(const RoomRadarApp());
}

// ==========================================
// GLOBAL REACTIVE APPLICATION
// ==========================================

class RoomRadarApp extends StatelessWidget {
  const RoomRadarApp({super.key});

  @override
  Widget build(BuildContext context) {
    final appearance = AppearanceController.instance;

    return AnimatedBuilder(
      animation: appearance,

      builder: (context, child) {
        final preferences = appearance.preferences;

        return MaterialApp(
          title: 'RoomRadar Pro',

          debugShowCheckedModeBanner: false,

          // LIGHT THEME
          theme: AppearanceTheme.build(
            accent: preferences.accent,
            brightness: Brightness.light,
          ),

          // DARK THEME
          darkTheme: AppearanceTheme.build(
            accent: preferences.accent,
            brightness: Brightness.dark,
          ),

          // LIGHT, DARK OR SYSTEM DEFAULT
          themeMode: preferences.mode,

          // SMOOTH THEME TRANSITIONS
          themeAnimationDuration: const Duration(milliseconds: 250),

          themeAnimationCurve: Curves.easeInOut,

          // PRESERVE EXISTING APPLICATION ROUTES
          initialRoute: '/',

          routes: AppRoutes.routes,
        );
      },
    );
  }
}
