import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_model.dart';
import '../repositories/user_repository.dart';

import 'notification_service.dart';

class AuthService {
  final FirebaseAuth auth = FirebaseAuth.instance;

  final FirebaseFirestore db = FirebaseFirestore.instance;

  final UserRepository userRepository = UserRepository();

  Stream<User?> get userChanges => auth.userChanges();

  // ==========================================
  // STUDENT AND FACULTY REGISTRATION
  // ==========================================

  Future<void> register({
    required String fullName,
    required String email,
    required String password,
    String role = 'student',
  }) async {
    if (role != 'student' && role != 'faculty_pending') {
      throw StateError('Invalid registration role.');
    }

    if (fullName.trim().isEmpty || fullName.trim().length > 100) {
      throw StateError('Enter a valid full name.');
    }

    userRepository.clearCache();

    final credential = await auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final user = credential.user!;

    try {
      await user.updateDisplayName(fullName.trim());

      final profile = UserModel(
        uid: user.uid,

        fullName: fullName.trim(),

        email: user.email!,

        role: role,
      );

      await db.collection('users').doc(user.uid).set(profile.toMap());

      await user.sendEmailVerification();
    } catch (_) {
      await logout();

      rethrow;
    }
  }

  // ==========================================
  // GET USER PROFILE
  // ==========================================

  Future<UserModel> getProfile(String uid) {
    return userRepository.getProfile(uid);
  }

  // ==========================================
  // ROLE-BASED LOGIN
  // ==========================================

  Future<void> login({
    required String email,
    required String password,
    String expectedRole = 'student',
  }) async {
    if (!['student', 'faculty', 'admin'].contains(expectedRole)) {
      throw StateError('Invalid login portal.');
    }

    userRepository.clearCache();

    final credential = await auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    try {
      final profile = await getProfile(credential.user!.uid);

      if (expectedRole == 'faculty') {
        if (profile.role != 'faculty' && profile.role != 'faculty_pending') {
          throw StateError('This account is not a faculty account.');
        }
      } else {
        if (profile.role != expectedRole) {
          throw StateError('Please use the correct login portal.');
        }
      }
    } catch (_) {
      await logout();

      rethrow;
    }
  }

  // ==========================================
  // FACULTY REGISTRATION
  // ==========================================

  Future<void> registerFaculty({
    required String fullName,
    required String email,
    required String password,
  }) async {
    await register(
      fullName: fullName,
      email: email,
      password: password,
      role: 'faculty_pending',
    );
  }

  // ==========================================
  // FACULTY LOGIN
  // ==========================================

  Future<void> loginFaculty({
    required String email,
    required String password,
  }) async {
    await login(email: email, password: password, expectedRole: 'faculty');
  }

  // ==========================================
  // ADMIN LOGIN
  // ==========================================

  Future<void> loginAdmin({
    required String email,
    required String password,
  }) async {
    await login(email: email, password: password, expectedRole: 'admin');
  }

  // ==========================================
  // PASSWORD RESET
  // ==========================================

  Future<void> resetPassword(String email) async {
    await auth.sendPasswordResetEmail(email: email.trim());
  }

  // ==========================================
  // EMAIL VERIFICATION
  // ==========================================

  Future<void> resendVerification() async {
    final user = auth.currentUser;

    if (user == null) {
      throw StateError('Please login first.');
    }

    await user.sendEmailVerification();
  }

  Future<void> checkVerification() async {
    await auth.currentUser?.reload();

    final user = auth.currentUser;

    if (user == null || !user.emailVerified) {
      throw StateError('Your email is not verified yet.');
    }

    await user.getIdToken(true);
  }

  // ==========================================
  // REFRESH USER PROFILE
  // ==========================================

  Future<UserModel> refreshProfile() async {
    final user = auth.currentUser;

    if (user == null) {
      throw StateError('Please login first.');
    }

    userRepository.clearCache();

    return await getProfile(user.uid);
  }

  // ==========================================
  // SECURE LOGOUT WITH FCM CLEANUP
  // ==========================================

  Future<void> logout() async {
    try {
      // Remove notification registration
      await NotificationService().unregister();
    } catch (_) {
      // Notification errors must not block logout
    }

    // Clear RAM cache
    userRepository.clearCache();

    // Terminate Firebase session
    await auth.signOut();
  }
}
