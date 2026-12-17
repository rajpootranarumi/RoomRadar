import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/auth_controller.dart';
import '../controllers/appearance_controller.dart';

import '../ui/appearance_theme.dart';

import '../screens/auth/auth_gate.dart';

class LoginForm extends StatefulWidget {
  final String title;
  final IconData icon;
  final String? signupRoute;
  final String role;

  const LoginForm({
    super.key,
    required this.title,
    required this.icon,
    this.signupRoute,
    this.role = 'student',
  });

  @override
  State<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<LoginForm> {
  final _formKey = GlobalKey<FormState>();

  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  final authController = Get.find<AuthController>();

  final appearance = AppearanceController.instance;

  bool hidePassword = true;
  bool isLoading = false;

  // ==========================================
  // PORTAL NAME
  // ==========================================

  String get portalName {
    switch (widget.role) {
      case 'faculty':
        return 'Faculty Portal';

      case 'admin':
        return 'Administrator Portal';

      default:
        return 'Student Portal';
    }
  }

  // ==========================================
  // EMAIL VALIDATION
  // ==========================================

  String? validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter your email address';
    }

    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value.trim())) {
      return 'Enter a valid email address';
    }

    return null;
  }

  // ==========================================
  // ROLE-BASED FIREBASE LOGIN
  // ==========================================

  Future<void> login() async {
    if (isLoading) return;

    if (_formKey.currentState?.validate() != true) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      isLoading = true;
    });

    final email = emailController.text.trim();
    final password = passwordController.text;

    String? error;

    try {
      switch (widget.role) {
        case 'student':
          error = await authController.login(email, password);
          break;

        case 'faculty':
          error = await authController.loginFaculty(email, password);
          break;

        case 'admin':
          error = await authController.loginAdmin(email, password);
          break;

        default:
          error = 'Invalid login portal.';
      }
    } catch (_) {
      error = 'Login failed. Please try again.';
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }

    if (!mounted) return;

    if (error != null) {
      showMessage(error, isError: true);
      return;
    }

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/'),
        builder: (_) => const AuthGate(),
      ),
      (route) => false,
    );
  }

  // ==========================================
  // FORGOT PASSWORD
  // ==========================================

  Future<void> forgotPassword() async {
    if (isLoading) return;

    final email = emailController.text.trim();

    final validationError = validateEmail(email);

    if (validationError != null) {
      showMessage(validationError, isError: true);
      return;
    }

    setState(() {
      isLoading = true;
    });

    String? error;

    try {
      error = await authController.forgotPassword(email);
    } catch (_) {
      error = 'Unable to send password reset instructions.';
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }

    if (!mounted) return;

    if (error != null) {
      showMessage(error, isError: true);
      return;
    }

    showMessage(
      'If an account exists for this email, '
      'password reset instructions will be sent.',
    );
  }

  // ==========================================
  // MESSAGE HANDLER
  // ==========================================

  void showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: isError
            ? const Color(0xFFB91C1C)
            : const Color(0xFF15803D),

        content: Text(message, style: const TextStyle(color: Colors.white)),

        behavior: SnackBarBehavior.floating,

        duration: const Duration(seconds: 4),
      ),
    );
  }

  // ==========================================
  // LABEL OUTSIDE INPUT FIELD
  // ==========================================

  Widget fieldLabel(BuildContext context, String label) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 9),

      child: Align(
        alignment: Alignment.centerLeft,

        child: Text(
          label,

          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurface,

            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  // ==========================================
  // THEME-AWARE INPUT DECORATION
  // ==========================================

  InputDecoration inputDecoration(
    BuildContext context, {
    required String hint,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    final scheme = Theme.of(context).colorScheme;

    return InputDecoration(
      hintText: hint,

      // No floating labels.
      floatingLabelBehavior: FloatingLabelBehavior.never,

      filled: true,

      fillColor: scheme.surfaceContainerLowest,

      prefixIcon: Icon(icon, color: scheme.onSurfaceVariant),

      suffixIcon: suffixIcon,

      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),

      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),

      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),

        borderSide: BorderSide(color: scheme.outlineVariant),
      ),

      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),

        borderSide: BorderSide(color: scheme.primary, width: 1.7),
      ),

      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),

        borderSide: BorderSide(color: scheme.error),
      ),

      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),

        borderSide: BorderSide(color: scheme.error, width: 1.7),
      ),
    );
  }

  // ==========================================
  // LIGHT / DARK SWITCH
  // ==========================================

  Widget themeToggle(BuildContext context) {
    final theme = Theme.of(context);

    final dark = theme.brightness == Brightness.dark;

    return IconButton(
      tooltip: dark ? 'Switch to light mode' : 'Switch to dark mode',

      onPressed: appearance.saving
          ? null
          : () => appearance.toggleDarkMode(theme.brightness),

      icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
    );
  }

  // ==========================================
  // LOGIN CARD
  // ==========================================

  Widget loginCard(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(26),

      decoration: AppearanceTheme.panel(context),

      child: AutofillGroup(
        child: Form(
          key: _formKey,

          child: Column(
            mainAxisSize: MainAxisSize.min,

            crossAxisAlignment: CrossAxisAlignment.stretch,

            children: [
              // PORTAL ICON

              Center(
                child: Container(
                  width: 88,
                  height: 88,

                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,

                    borderRadius: BorderRadius.circular(24),
                  ),

                  child: Icon(
                    widget.icon,

                    size: 48,

                    color: scheme.onPrimaryContainer,
                  ),
                ),
              ),

              const SizedBox(height: 24),

              Text(
                'Welcome Back',

                textAlign: TextAlign.center,

                style: theme.textTheme.headlineMedium,
              ),

              const SizedBox(height: 8),

              Text(
                'RoomRadar Pro | $portalName',

                textAlign: TextAlign.center,

                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),

              const SizedBox(height: 30),

              // ==================================
              // EMAIL FIELD
              // ==================================
              fieldLabel(context, 'Email Address'),

              TextFormField(
                controller: emailController,

                enabled: !isLoading,

                keyboardType: TextInputType.emailAddress,

                textInputAction: TextInputAction.next,

                autocorrect: false,

                autofillHints: const [AutofillHints.email],

                style: theme.textTheme.bodyLarge,

                decoration: inputDecoration(
                  context,

                  hint: 'Enter your email address',

                  icon: Icons.email_outlined,
                ),

                validator: validateEmail,
              ),

              const SizedBox(height: 20),

              // ==================================
              // PASSWORD FIELD
              // ==================================
              fieldLabel(context, 'Password'),

              TextFormField(
                controller: passwordController,

                enabled: !isLoading,

                obscureText: hidePassword,

                autocorrect: false,

                enableSuggestions: false,

                textInputAction: TextInputAction.done,

                autofillHints: const [AutofillHints.password],

                style: theme.textTheme.bodyLarge,

                decoration: inputDecoration(
                  context,

                  hint: 'Enter your password',

                  icon: Icons.lock_outline,

                  suffixIcon: IconButton(
                    tooltip: hidePassword ? 'Show password' : 'Hide password',

                    onPressed: () {
                      setState(() {
                        hidePassword = !hidePassword;
                      });
                    },

                    icon: Icon(
                      hidePassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                  ),
                ),

                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Enter your password';
                  }

                  return null;
                },

                onFieldSubmitted: (_) => login(),
              ),

              // ==================================
              // FORGOT PASSWORD
              // ==================================
              Align(
                alignment: Alignment.centerRight,

                child: TextButton(
                  onPressed: isLoading ? null : forgotPassword,

                  child: const Text('Forgot Password?'),
                ),
              ),

              const SizedBox(height: 14),

              // ==================================
              // FULL-WIDTH LOGIN BUTTON
              // ==================================
              SizedBox(
                width: double.infinity,
                height: 52,

                child: FilledButton(
                  onPressed: isLoading ? null : login,

                  child: isLoading
                      ? SizedBox(
                          width: 22,
                          height: 22,

                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,

                            color: scheme.primary,
                          ),
                        )
                      : const Text('Sign In'),
                ),
              ),

              // ==================================
              // SIGNUP
              // ==================================
              if (widget.signupRoute != null) ...[
                const SizedBox(height: 18),

                const Divider(),

                const SizedBox(height: 10),

                TextButton(
                  onPressed: isLoading
                      ? null
                      : () {
                          Navigator.pushNamed(context, widget.signupRoute!);
                        },

                  child: const Text(
                    "Don't have an account? Sign Up",
                    textAlign: TextAlign.center,
                  ),
                ),
              ],

              const SizedBox(height: 15),

              Text(
                'RoomRadar Pro • Secure Authentication',

                textAlign: TextAlign.center,

                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // COMPLETE RESPONSIVE LOGIN SCREEN
  // ==========================================

  Widget buildLogin(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,

      appBar: AppBar(
        title: Text(widget.title),

        actions: [themeToggle(context), const SizedBox(width: 12)],
      ),

      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),

            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),

              child: loginCard(context),
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // DISPOSE
  // ==========================================

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();

    super.dispose();
  }

  // ==========================================
  // REACTIVE APPEARANCE
  // ==========================================

  @override
  Widget build(BuildContext context) => buildLogin(context);
}
