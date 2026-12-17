import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/auth_service.dart';

class AuthController extends GetxController {
  final AuthService service = AuthService();

  // Reactive loading state
  final isLoading = false.obs;

  // Obtain a fresh stream for each new AuthGate
  Stream<User?> get session => service.userChanges;

  // Access the existing Firebase session immediately
  User? get currentUser => service.auth.currentUser;

  bool get isLoggedIn => currentUser != null;

  // ==========================================
  // COMMON ERROR AND LOADING HANDLER
  // ==========================================

  Future<String?> execute(Future<void> Function() operation) async {
    if (isLoading.value) {
      return 'Another operation is in progress.';
    }

    final stopwatch = Stopwatch()..start();

    try {
      isLoading.value = true;

      await operation();

      return null;
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'email-already-in-use':
          return 'This email is already registered.';

        case 'invalid-email':
          return 'Please enter a valid email address.';

        case 'weak-password':
          return 'Please choose a stronger password.';

        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return 'Invalid email or password.';

        case 'user-disabled':
          return 'Your account has been disabled.';

        case 'network-request-failed':
          return 'Check your internet connection.';

        case 'too-many-requests':
          return 'Too many attempts. Try again later.';

        default:
          return e.message ?? 'Authentication failed.';
      }
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        return 'You do not have permission to perform this action.';
      }

      if (e.code == 'unavailable') {
        return 'Database unavailable. Please try again.';
      }

      return e.message ?? 'Database operation failed.';
    } on StateError catch (e) {
      return e.message.toString();
    } catch (_) {
      return 'Operation failed. Please try again.';
    } finally {
      isLoading.value = false;

      stopwatch.stop();

      print(
        '[PERFORMANCE] Authentication operation: '
        '${stopwatch.elapsedMilliseconds} ms',
      );
    }
  }

  // ==========================================
  // STUDENT REGISTRATION
  // ==========================================

  Future<String?> register(String name, String email, String password) {
    return execute(() async {
      await service.register(
        fullName: name,
        email: email,
        password: password,
        role: 'student',
      );
    });
  }

  // ==========================================
  // STUDENT LOGIN
  // ==========================================

  Future<String?> login(String email, String password) {
    return execute(() async {
      await service.login(
        email: email,
        password: password,
        expectedRole: 'student',
      );
    });
  }

  // ==========================================
  // FACULTY REGISTRATION
  // ==========================================

  Future<String?> registerFaculty(String name, String email, String password) {
    return execute(() async {
      await service.registerFaculty(
        fullName: name,
        email: email,
        password: password,
      );
    });
  }

  // ==========================================
  // FACULTY LOGIN
  // ==========================================

  Future<String?> loginFaculty(String email, String password) {
    return execute(() async {
      await service.loginFaculty(email: email, password: password);
    });
  }

  // ==========================================
  // ADMIN LOGIN
  // ==========================================

  Future<String?> loginAdmin(String email, String password) {
    return execute(() async {
      await service.loginAdmin(email: email, password: password);
    });
  }

  // ==========================================
  // FORGOT PASSWORD
  // ==========================================

  Future<String?> forgotPassword(String email) {
    return execute(() async {
      await service.resetPassword(email);
    });
  }

  // ==========================================
  // RESEND EMAIL VERIFICATION
  // ==========================================

  Future<String?> resendVerification() {
    return execute(() async {
      await service.resendVerification();
    });
  }

  // ==========================================
  // CHECK EMAIL VERIFICATION
  // ==========================================

  Future<String?> checkVerification() {
    return execute(() async {
      await service.checkVerification();
    });
  }

  // ==========================================
  // REFRESH USER PROFILE
  // ==========================================

  Future<String?> refreshProfile() {
    return execute(() async {
      await service.refreshProfile();
    });
  }

  // ==========================================
  // SECURE LOGOUT
  // ==========================================

  Future<String?> logout() {
    return execute(() async {
      await service.logout();
    });
  }
}
