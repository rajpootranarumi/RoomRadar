import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  final SupabaseClient client = Supabase.instance.client;

  Future<void> testAuthenticatedConnection() async {
    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        debugPrint('Please sign in first.');
        return;
      }

      // Refresh Firebase authentication token
      final tokenResult = await user.getIdTokenResult(true);

      final role = tokenResult.claims?['role'];

      debugPrint('Firebase authenticated: true');
      debugPrint('Email verified: ${user.emailVerified}');
      debugPrint('Database role: $role');

      if (role != 'authenticated') {
        debugPrint('Custom authentication claim missing');
        return;
      }

      if (!user.emailVerified) {
        debugPrint('Please verify your email first.');
        return;
      }

      final stopwatch = Stopwatch()..start();

      // Retrieve the authenticated student's record
      final response = await client
          .from('auth_test')
          .select()
          .eq('firebase_uid', user.uid)
          .single();

      stopwatch.stop();

      debugPrint('==============================');
      debugPrint('SECURE CONNECTION SUCCESS');
      debugPrint('Firebase + Supabase Connected');

      debugPrint('Message: ${response['message']}');

      debugPrint(
        'Response time: '
        '${stopwatch.elapsedMilliseconds} ms',
      );

      debugPrint('==============================');
    } catch (e) {
      debugPrint('Secure connection failed: $e');
    }
  }
}
