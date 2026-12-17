import 'package:flutter/material.dart';

import '../../ui/ui_palette.dart';

import 'package:get/get.dart';

import '../../controllers/auth_controller.dart';

class VerifyEmailScreen extends StatelessWidget {
  const VerifyEmailScreen({super.key});

  Future<void> runAction(
    BuildContext context,
    Future<String?> Function() action,
    String successMessage,
  ) async {
    final error = await action();

    if (!context.mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(error ?? successMessage)));
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<AuthController>();

    return Scaffold(
      appBar: AppBar(title: const Text('Email Verification')),

      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),

          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 450),

            child: Column(
              children: [
                Icon(
                  Icons.mark_email_unread_outlined,
                  size: 90,
                  color: UiPalette.of(context).primary,
                ),

                const SizedBox(height: 25),

                const Text(
                  'Verify Your Email',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 15),

                Text(controller.service.auth.currentUser?.email ?? ''),

                const SizedBox(height: 20),

                const Text(
                  'Open the verification link in your '
                  'email inbox, then return here.',
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 30),

                Obx(
                  () => ElevatedButton(
                    onPressed: controller.isLoading.value
                        ? null
                        : () => runAction(
                            context,
                            controller.checkVerification,
                            'Email verified successfully.',
                          ),

                    child: const Text('I Have Verified My Email'),
                  ),
                ),

                const SizedBox(height: 15),

                Obx(
                  () => TextButton(
                    onPressed: controller.isLoading.value
                        ? null
                        : () => runAction(
                            context,
                            controller.resendVerification,
                            'Verification email sent.',
                          ),

                    child: const Text('Resend Verification Email'),
                  ),
                ),

                Obx(
                  () => TextButton(
                    onPressed: controller.isLoading.value
                        ? null
                        : () => runAction(
                            context,
                            controller.logout,
                            'Logged out.',
                          ),

                    child: const Text('Logout'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
