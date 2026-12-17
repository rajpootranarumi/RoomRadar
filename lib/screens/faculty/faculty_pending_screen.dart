import 'package:flutter/material.dart';

import '../../ui/appearance_theme.dart';
import '../../ui/ui_palette.dart';

import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../controllers/auth_controller.dart';

class FacultyPendingScreen extends StatelessWidget {
  const FacultyPendingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AuthController>();

    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      backgroundColor: UiPalette.of(context).background,

      appBar: AppBar(
        automaticallyImplyLeading: false,

        backgroundColor: UiPalette.of(context).primary,

        foregroundColor: UiPalette.of(context).onPrimary,

        title: const Text('RoomRadar Pro'),
      ),

      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),

            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 550),

              child: Container(
                width: double.infinity,

                padding: const EdgeInsets.all(28),

                decoration: AppearanceTheme.panel(context),

                child: Column(
                  mainAxisSize: MainAxisSize.min,

                  children: [
                    // ==========================
                    // APPROVAL STATUS ICON
                    // ==========================

                    Container(
                      width: 105,

                      height: 105,

                      decoration: BoxDecoration(
                        color: UiPalette.of(context).warning
                            .withValues(alpha: 0.10),

                        shape: BoxShape.circle,
                      ),

                      child: Icon(
                        Icons.hourglass_top_rounded,

                        size: 52,

                        color: UiPalette.of(context).warning,
                      ),
                    ),

                    const SizedBox(height: 24),

                    // ==========================
                    // MAIN HEADING
                    // ==========================
                    Text(
                      'Approval Pending',

                      textAlign: TextAlign.center,

                      style: TextStyle(
                        fontSize: 27,

                        fontWeight: FontWeight.bold,

                        color: UiPalette.of(context).text,
                      ),
                    ),

                    const SizedBox(height: 12),

                    Text(
                      'Your faculty account has been '
                      'registered successfully.',

                      textAlign: TextAlign.center,

                      style: TextStyle(
                        fontSize: 15,

                        color: UiPalette.of(context).muted,

                        height: 1.5,
                      ),
                    ),

                    const SizedBox(height: 22),

                    // ==========================
                    // ACCOUNT EMAIL
                    // ==========================
                    Container(
                      width: double.infinity,

                      padding: const EdgeInsets.all(15),

                      decoration: BoxDecoration(
                        color: UiPalette.of(context).background,

                        borderRadius: BorderRadius.circular(12),
                      ),

                      child: Row(
                        children: [
                          Icon(
                            Icons.email_outlined,

                            color: UiPalette.of(context).primary,
                          ),

                          const SizedBox(width: 12),

                          Expanded(
                            child: Text(
                              user?.email ?? 'Faculty account',

                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // ==========================
                    // ACCOUNT APPROVAL STEPS
                    // ==========================
                    const _ApprovalStep(
                      title: 'Account Registration',

                      subtitle: 'Faculty account created successfully',

                      completed: true,
                    ),

                    const _ApprovalStep(
                      title: 'Email Verification',

                      subtitle: 'Your email address is verified',

                      completed: true,
                    ),

                    const _ApprovalStep(
                      title: 'Administrator Approval',

                      subtitle: 'Waiting for administrator review',

                      completed: false,
                    ),

                    const SizedBox(height: 22),

                    // ==========================
                    // REAL-TIME APPROVAL MESSAGE
                    // ==========================
                    Container(
                      padding: const EdgeInsets.all(15),

                      decoration: BoxDecoration(
                        color: UiPalette.of(context).tint,

                        borderRadius: BorderRadius.circular(12),
                      ),

                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,

                        children: [
                          Icon(
                            Icons.info_outline,

                            color: UiPalette.of(context).primary,
                          ),

                          SizedBox(width: 12),

                          Expanded(
                            child: Text(
                              'Once the administrator approves '
                              'your account, the Faculty Portal '
                              'will open automatically while '
                              'you are connected to the internet.',

                              style: TextStyle(
                                height: 1.5,

                                color: UiPalette.of(context).primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 25),

                    // ==========================
                    // LOGOUT BUTTON
                    // ==========================
                    SizedBox(
                      width: double.infinity,

                      child: Obx(
                        () => OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: UiPalette.of(context).error,

                            padding: const EdgeInsets.all(15),
                          ),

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

                          icon: controller.isLoading.value
                              ? const SizedBox(
                                  width: 18,

                                  height: 18,

                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.logout),

                          label: Text(
                            controller.isLoading.value
                                ? 'Logging out...'
                                : 'Logout',
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 18),

                    Text(
                      'RoomRadar Pro\n'
                      'Intelligent Campus Space Finder',

                      textAlign: TextAlign.center,

                      style: TextStyle(
                        fontSize: 12,

                        color: UiPalette.of(context).muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ==========================================
// REUSABLE APPROVAL STEP WIDGET
// ==========================================

class _ApprovalStep extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool completed;

  const _ApprovalStep({
    required this.title,
    required this.subtitle,
    required this.completed,
  });

  @override
  Widget build(BuildContext context) {
    final color = completed
        ? UiPalette.of(context).success
        : UiPalette.of(context).warning;

    return Padding(
      padding: const EdgeInsets.only(bottom: 15),

      child: Row(
        children: [
          CircleAvatar(
            radius: 21,

            backgroundColor: color.withValues(alpha: 0.10),

            child: Icon(
              completed ? Icons.check_circle_outline : Icons.hourglass_top,

              color: color,
            ),
          ),

          const SizedBox(width: 13),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  title,

                  style: const TextStyle(
                    fontWeight: FontWeight.w600,

                    fontSize: 15,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  subtitle,

                  style: TextStyle(
                    fontSize: 12,

                    color: UiPalette.of(context).muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
