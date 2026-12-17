import 'package:flutter/material.dart';

import '../ui/ui_palette.dart';

import 'package:get/get.dart';

import '../controllers/auth_controller.dart';

class StudentAuthForm extends StatefulWidget {
  final bool isSignup;

  const StudentAuthForm({super.key, required this.isSignup});

  @override
  State<StudentAuthForm> createState() => _StudentAuthFormState();
}

class _StudentAuthFormState extends State<StudentAuthForm> {
  final controller = Get.find<AuthController>();

  final formKey = GlobalKey<FormState>();

  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final confirmPassword = TextEditingController();

  bool hidePassword = true;

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    confirmPassword.dispose();

    super.dispose();
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> submit() async {
    if (!formKey.currentState!.validate()) {
      return;
    }

    String? error;

    if (widget.isSignup) {
      error = await controller.register(name.text, email.text, password.text);
    } else {
      error = await controller.login(email.text, password.text);
    }

    if (!mounted) return;

    if (error != null) {
      showMessage(error);
    } else {
      Navigator.pushNamedAndRemoveUntil(context, '/', (route) => false);
    }
  }

  Future<void> resetPassword() async {
    if (!GetUtils.isEmail(email.text.trim())) {
      showMessage('Enter your valid email address.');
      return;
    }

    final error = await controller.forgotPassword(email.text);

    if (!mounted) return;

    showMessage(error ?? 'Check your email for a password reset link.');
  }

  Widget inputField({
    required TextEditingController textController,
    required String label,
    required IconData icon,
    required String? Function(String?) validator,
    bool secret = false,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          TextFormField(
            controller: textController,
            keyboardType: keyboardType,
            obscureText: secret && hidePassword,

            decoration: InputDecoration(
              hintText: label,
              prefixIcon: Icon(icon),

              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),

              suffixIcon: secret
                  ? IconButton(
                      icon: Icon(
                        hidePassword ? Icons.visibility_off : Icons.visibility,
                      ),
                      onPressed: () {
                        setState(() {
                          hidePassword = !hidePassword;
                        });
                      },
                    )
                  : null,
            ),

            validator: validator,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final signup = widget.isSignup;

    return Scaffold(
      appBar: AppBar(title: Text(signup ? 'Student Sign Up' : 'Student Login')),

      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),

          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),

            child: Card(
              color: UiPalette.of(context).surface,
              elevation: 3,

              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),

              child: Padding(
                padding: const EdgeInsets.all(28),

                child: Form(
                  key: formKey,

                  child: Column(
                    children: [
                      Icon(
                        Icons.school_rounded,
                        size: 75,
                        color: UiPalette.of(context).primary,
                      ),

                      const SizedBox(height: 18),

                      Text(
                        signup ? 'Create Account' : 'Welcome Back',

                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: UiPalette.of(context).primary,
                        ),
                      ),

                      const SizedBox(height: 10),

                      const Text(
                        'RoomRadar Pro | Student Portal',
                        textAlign: TextAlign.center,
                      ),

                      const SizedBox(height: 30),

                      if (signup)
                        inputField(
                          textController: name,
                          label: 'Full Name',
                          icon: Icons.person_outline,

                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Enter your name';
                            }
                            return null;
                          },
                        ),

                      inputField(
                        textController: email,
                        label: 'Email Address',
                        icon: Icons.email_outlined,
                        keyboardType: TextInputType.emailAddress,

                        validator: (value) {
                          if (!GetUtils.isEmail(value?.trim() ?? '')) {
                            return 'Enter a valid email';
                          }
                          return null;
                        },
                      ),

                      inputField(
                        textController: password,
                        label: 'Password',
                        icon: Icons.lock_outline,
                        secret: true,

                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Enter your password';
                          }

                          if (signup && value.length < 8) {
                            return 'Minimum 8 characters';
                          }

                          return null;
                        },
                      ),

                      if (signup)
                        inputField(
                          textController: confirmPassword,
                          label: 'Confirm Password',
                          icon: Icons.lock_outline,
                          secret: true,

                          validator: (value) {
                            if (value != password.text) {
                              return 'Passwords do not match';
                            }
                            return null;
                          },
                        ),

                      if (!signup)
                        Align(
                          alignment: Alignment.centerRight,

                          child: Obx(
                            () => TextButton(
                              onPressed: controller.isLoading.value
                                  ? null
                                  : resetPassword,

                              child: const Text('Forgot Password?'),
                            ),
                          ),
                        ),

                      const SizedBox(height: 15),

                      Obx(
                        () => ElevatedButton(
                          onPressed: controller.isLoading.value ? null : submit,

                          child: controller.isLoading.value
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(signup ? 'Create Account' : 'Login'),
                        ),
                      ),

                      const SizedBox(height: 16),

                      Obx(
                        () => TextButton(
                          onPressed: controller.isLoading.value
                              ? null
                              : () {
                                  if (signup) {
                                    Navigator.pushReplacementNamed(
                                      context,
                                      '/student-login',
                                    );
                                  } else {
                                    Navigator.pushNamed(
                                      context,
                                      '/student-signup',
                                    );
                                  }
                                },

                          child: Text(
                            signup
                                ? 'Already registered? Login'
                                : 'New student? Sign Up',
                          ),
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
