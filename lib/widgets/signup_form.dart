import 'package:flutter/material.dart';

import '../ui/ui_palette.dart';

import 'auth_layout.dart';

class SignupForm extends StatefulWidget {
  final String title;
  final IconData icon;
  final List<String> fields;

  const SignupForm({
    super.key,
    required this.title,
    required this.icon,
    required this.fields,
  });

  @override
  State<SignupForm> createState() => _SignupFormState();
}

class _SignupFormState extends State<SignupForm> {
  final _formKey = GlobalKey<FormState>();

  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  bool hidePassword = true;

  void signup() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Form validated. Firebase registration is not connected yet.',
        ),
      ),
    );
  }

  Widget inputField(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),

      child: TextFormField(
        keyboardType: label == 'University Email'
            ? TextInputType.emailAddress
            : TextInputType.text,

        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(
            label == 'University Email'
                ? Icons.email_outlined
                : Icons.edit_outlined,
          ),
          border: const OutlineInputBorder(),
        ),

        validator: (value) {
          if (value == null || value.trim().isEmpty) {
            return 'Enter $label';
          }

          if (label == 'University Email' &&
              !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value.trim())) {
            return 'Enter a valid email';
          }

          return null;
        },
      ),
    );
  }

  @override
  void dispose() {
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),

      body: AuthLayout(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 450),
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  Icon(
                    widget.icon,
                    size: 75,
                    color: UiPalette.of(context).primary,
                  ),

                  const SizedBox(height: 15),

                  Text(
                    'Create Account',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: UiPalette.of(context).text,
                    ),
                  ),

                  const SizedBox(height: 8),

                  const Text('Register your RoomRadar account'),

                  const SizedBox(height: 30),

                  ...widget.fields.map((field) => inputField(field)),

                  TextFormField(
                    controller: passwordController,
                    obscureText: hidePassword,

                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      border: const OutlineInputBorder(),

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

                  const SizedBox(height: 16),

                  TextFormField(
                    controller: confirmPasswordController,
                    obscureText: hidePassword,

                    decoration: const InputDecoration(
                      labelText: 'Confirm Password',
                      prefixIcon: Icon(Icons.lock_outline),
                      border: OutlineInputBorder(),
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

                  const SizedBox(height: 25),

                  ElevatedButton(
                    onPressed: signup,
                    child: const Text('Sign Up'),
                  ),

                  TextButton(
                    onPressed: () {
                      Navigator.pop(context);
                    },
                    child: const Text('Already have an account? Login'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
