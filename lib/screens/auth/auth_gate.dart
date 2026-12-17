import 'package:flutter/material.dart';

import '../../ui/ui_palette.dart';

import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../controllers/auth_controller.dart';

import '../../models/user_model.dart';

import '../../screens/student/student_dashboard.dart';
import '../../screens/faculty/faculty_dashboard.dart';
import '../../screens/faculty/faculty_pending_screen.dart';
import '../../screens/admin/admin_dashboard.dart';

import '../../views/academic/academic_home_shell.dart';

import 'welcome_screen.dart';
import 'verify_email_screen.dart';

// ==========================================
// MAIN AUTHENTICATION GATE
// ==========================================

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AuthController>();

    return StreamBuilder<User?>(
      stream: controller.session,

      builder: (context, snapshot) {
        // ==================================
        // AUTHENTICATION ERROR
        // ==================================

        if (snapshot.hasError) {
          return const AuthStatusScreen(
            title: 'Authentication Error',
            message: 'Unable to verify your login session.',
            icon: Icons.error_outline,
          );
        }

        // ==================================
        // LOADING AUTHENTICATION SESSION
        // ==================================

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final user = snapshot.data;

        // ==================================
        // USER NOT LOGGED IN
        // ==================================

        if (user == null) {
          return const WelcomeScreen();
        }

        // ==================================
        // EMAIL NOT VERIFIED
        // ==================================

        if (!user.emailVerified) {
          return const VerifyEmailScreen();
        }

        // ==================================
        // LOAD AUTHENTICATED USER ROLE
        // ==================================

        return UserProfileGate(key: ValueKey(user.uid), uid: user.uid);
      },
    );
  }
}

// ==========================================
// REAL-TIME USER PROFILE GATE
// ==========================================

class UserProfileGate extends StatefulWidget {
  final String uid;

  const UserProfileGate({super.key, required this.uid});

  @override
  State<UserProfileGate> createState() => _UserProfileGateState();
}

class _UserProfileGateState extends State<UserProfileGate> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> profileStream;

  @override
  void initState() {
    super.initState();

    profileStream = FirebaseFirestore.instance
        .collection('users')
        .doc(widget.uid)
        .snapshots(includeMetadataChanges: true);
  }

  // ==========================================
  // ROLE-BASED PORTAL ROUTING
  // ==========================================

  Widget openPortal(UserModel profile) {
    switch (profile.role) {
      // ======================================
      // STUDENT PORTAL
      // ======================================

      case 'student':
        return AcademicHomeShell(
          key: ValueKey('${profile.uid}_student'),

          uid: profile.uid,

          role: 'student',

          dashboard: StudentDashboard(user: profile),
        );

      // ======================================
      // FACULTY APPROVAL PENDING
      // ======================================

      case 'faculty_pending':
        return const FacultyPendingScreen();

      // ======================================
      // APPROVED FACULTY PORTAL
      // ======================================

      case 'faculty':
        return AcademicHomeShell(
          key: ValueKey('${profile.uid}_faculty'),

          uid: profile.uid,

          role: 'faculty',

          dashboard: const FacultyDashboard(),
        );

      // ======================================
      // ADMINISTRATOR PORTAL
      // ======================================

      case 'admin':
        return AcademicHomeShell(
          key: ValueKey('${profile.uid}_admin'),

          uid: profile.uid,

          role: 'admin',

          dashboard: const AdminDashboard(),
        );

      // ======================================
      // INVALID OR UNAUTHORIZED ROLE
      // ======================================

      default:
        return const AuthStatusScreen(
          title: 'Access Denied',

          message:
              'Your account does not have a valid '
              'RoomRadar portal role. Contact the '
              'administrator.',

          icon: Icons.lock_outline,
        );
    }
  }

  // ==========================================
  // BUILD PROFILE GATE
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: profileStream,

      builder: (context, snapshot) {
        // ==================================
        // PROFILE ERROR
        // ==================================

        if (snapshot.hasError) {
          return const AuthStatusScreen(
            title: 'Profile Error',

            message:
                'Unable to load your account profile. '
                'Check your internet connection '
                'and try again.',

            icon: Icons.error_outline,
          );
        }

        // ==================================
        // LOADING PROFILE
        // ==================================

        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,

                children: [
                  CircularProgressIndicator(),

                  SizedBox(height: 16),

                  Text('Loading your account...'),
                ],
              ),
            ),
          );
        }

        final document = snapshot.data!;

        // ==================================
        // VERIFY CURRENT USER
        // ==================================

        if (FirebaseAuth.instance.currentUser?.uid != widget.uid) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        // ==================================
        // REQUIRE SERVER-CONFIRMED ROLE
        // ==================================

        if (document.metadata.isFromCache ||
            document.metadata.hasPendingWrites) {
          return const AuthStatusScreen(
            title: 'Verifying Account',

            message:
                'Waiting for the server to confirm '
                'your account permissions. Make sure '
                'you are connected to the internet.',

            icon: Icons.cloud_sync_outlined,
          );
        }

        // ==================================
        // PROFILE DOES NOT EXIST
        // ==================================

        if (!document.exists || document.data() == null) {
          return const AuthStatusScreen(
            title: 'Profile Not Found',

            message:
                'Your authentication account exists, '
                'but your RoomRadar profile is missing. '
                'Please contact the administrator.',

            icon: Icons.person_off_outlined,
          );
        }

        final data = document.data()!;

        // ==================================
        // VALIDATE PROFILE DATA
        // ==================================

        if (data['fullName'] is! String ||
            data['email'] is! String ||
            data['role'] is! String) {
          return const AuthStatusScreen(
            title: 'Invalid Profile',

            message:
                'Your account profile contains '
                'invalid information.',

            icon: Icons.warning_amber_rounded,
          );
        }

        final profile = UserModel(
          uid: widget.uid,

          fullName: data['fullName'] as String,

          email: data['email'] as String,

          role: data['role'] as String,
        );

        return openPortal(profile);
      },
    );
  }
}

// ==========================================
// AUTHENTICATION STATUS / ERROR SCREEN
// ==========================================

class AuthStatusScreen extends StatelessWidget {
  final String title;
  final String message;
  final IconData icon;

  const AuthStatusScreen({
    super.key,
    required this.title,
    required this.message,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AuthController>();

    return Scaffold(
      backgroundColor: UiPalette.of(context).background,

      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),

            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 450),

              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(28),

                  child: Column(
                    mainAxisSize: MainAxisSize.min,

                    children: [
                      Icon(
                        icon,
                        size: 65,
                        color: UiPalette.of(context).primary,
                      ),

                      const SizedBox(height: 22),

                      Text(
                        title,

                        textAlign: TextAlign.center,

                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 14),

                      Text(
                        message,

                        textAlign: TextAlign.center,

                        style: TextStyle(
                          color: UiPalette.of(context).muted,
                          height: 1.5,
                        ),
                      ),

                      const SizedBox(height: 24),

                      Obx(
                        () => FilledButton.icon(
                          onPressed: controller.isLoading.value
                              ? null
                              : () async {
                                  try {
                                    final error = await controller.logout();

                                    if (error != null && context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                            SnackBar(content: Text(error)),
                                          );
                                    }
                                  } catch (_) {
                                    if (!context.mounted) {
                                      return;
                                    }

                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Unable to log out.'),
                                      ),
                                    );
                                  }
                                },

                          icon: const Icon(Icons.logout),

                          label: const Text('Logout'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
