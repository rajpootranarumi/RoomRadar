import 'package:flutter/material.dart';

import '../../ui/ui_palette.dart';

import 'package:get/get.dart';

import '../../controllers/auth_controller.dart';

class FacultySignupScreen extends StatefulWidget {
  const FacultySignupScreen({super.key});

  @override
  State<FacultySignupScreen> createState() => _FacultySignupScreenState();
}

class _FacultySignupScreenState extends State<FacultySignupScreen> {
  final authController = Get.find<AuthController>();

  final formKey = GlobalKey<FormState>();

  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  bool hidePassword = true;
  bool hideConfirmPassword = true;

  Color get primaryColor => UiPalette.of(context).primary;

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();

    super.dispose();
  }

  // Faculty registration
  Future<void> registerFaculty() async {
    if (!formKey.currentState!.validate()) {
      return;
    }

    final error = await authController.registerFaculty(
      nameController.text.trim(),
      emailController.text.trim(),
      passwordController.text,
    );

    if (!mounted) return;

    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error, style: const TextStyle(color: Colors.white)),
          backgroundColor: const Color(0xFFB91C1C),
        ),
      );

      return;
    }

    // Navigate to authentication gate
    Navigator.pushNamedAndRemoveUntil(context, '/', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: UiPalette.of(context).background,

      appBar: AppBar(
        title: const Text('Faculty Registration'),
        backgroundColor: primaryColor,
        foregroundColor: UiPalette.of(context).onPrimary,
      ),

      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),

            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 450),

              child: Card(
                color: UiPalette.of(context).surface,
                elevation: 3,

                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),

                child: Padding(
                  padding: const EdgeInsets.all(26),

                  child: Form(
                    key: formKey,

                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,

                      children: [
                        // Faculty icon
                        Icon(
                          Icons.school_rounded,
                          size: 70,
                          color: primaryColor,
                        ),

                        const SizedBox(height: 20),

                        Text(
                          'Create Faculty Account',
                          textAlign: TextAlign.center,

                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            color: primaryColor,
                          ),
                        ),

                        const SizedBox(height: 10),

                        Text(
                          'Join RoomRadar to manage your '
                          'academic schedules and makeup lectures.',

                          textAlign: TextAlign.center,

                          style: TextStyle(
                            color: UiPalette.of(context).muted,
                            height: 1.5,
                          ),
                        ),

                        const SizedBox(height: 28),

                        // Full name
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Full Name',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: nameController,

                          textCapitalization: TextCapitalization.words,

                          decoration: InputDecoration(
                            hintText: 'Full Name',

                            prefixIcon: const Icon(Icons.person_outline),

                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),

                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Enter your full name';
                            }

                            if (value.trim().length > 100) {
                              return 'Name is too long';
                            }

                            return null;
                          },
                        ),

                        const SizedBox(height: 18),

                        // Faculty email
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Faculty Email',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: emailController,

                          keyboardType: TextInputType.emailAddress,

                          decoration: InputDecoration(
                            hintText: 'Faculty Email',

                            prefixIcon: const Icon(Icons.email_outlined),

                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),

                          validator: (value) {
                            if (value == null ||
                                !GetUtils.isEmail(value.trim())) {
                              return 'Enter a valid email';
                            }

                            return null;
                          },
                        ),

                        const SizedBox(height: 18),

                        // Password
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Password',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: passwordController,

                          obscureText: hidePassword,

                          decoration: InputDecoration(
                            hintText: 'Password',

                            prefixIcon: const Icon(Icons.lock_outline),

                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),

                            suffixIcon: IconButton(
                              icon: Icon(
                                hidePassword
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                              ),

                              onPressed: () {
                                setState(() {
                                  hidePassword = !hidePassword;
                                });
                              },
                            ),
                          ),

                          validator: (value) {
                            if (value == null || value.length < 8) {
                              return 'Use at least 8 characters';
                            }

                            return null;
                          },
                        ),

                        const SizedBox(height: 18),

                        // Confirm password
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Confirm Password',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: confirmPasswordController,

                          obscureText: hideConfirmPassword,

                          decoration: InputDecoration(
                            hintText: 'Confirm Password',

                            prefixIcon: const Icon(Icons.lock_outline),

                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),

                            suffixIcon: IconButton(
                              icon: Icon(
                                hideConfirmPassword
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                              ),

                              onPressed: () {
                                setState(() {
                                  hideConfirmPassword = !hideConfirmPassword;
                                });
                              },
                            ),
                          ),

                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Confirm your password';
                            }

                            if (value != passwordController.text) {
                              return 'Passwords do not match';
                            }

                            return null;
                          },
                        ),

                        const SizedBox(height: 24),

                        // Approval notice
                        Container(
                          padding: const EdgeInsets.all(15),

                          decoration: BoxDecoration(
                            color: UiPalette.of(context).warningTint,

                            borderRadius: BorderRadius.circular(12),
                          ),

                          child: Row(
                            children: [
                              Icon(
                                Icons.info_outline,
                                color: UiPalette.of(context).warning,
                              ),

                              SizedBox(width: 12),

                              Expanded(
                                child: Text(
                                  'Your account requires email '
                                  'verification and administrator '
                                  'approval before accessing '
                                  'faculty services.',
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 25),

                        // Register button
                        Obx(
                          () => SizedBox(
                            height: 52,

                            child: ElevatedButton(
                              onPressed: authController.isLoading.value
                                  ? null
                                  : registerFaculty,

                              style: ElevatedButton.styleFrom(
                                backgroundColor: primaryColor,
                                foregroundColor: UiPalette.of(context)
                                    .onPrimary,

                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),

                              child: authController.isLoading.value
                                  ? SizedBox(
                                      height: 23,
                                      width: 23,

                                      child: CircularProgressIndicator(
                                        color: UiPalette.of(context).onPrimary,
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Text(
                                      'Create Faculty Account',

                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 15),

                        // Return to login
                        TextButton(
                          onPressed: () {
                            Navigator.pop(context);
                          },

                          child: const Text('Already have an account? Sign In'),
                        ),
                      ],
                    ),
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
