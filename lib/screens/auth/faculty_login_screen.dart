import 'package:flutter/material.dart';

import '../../widgets/login_form.dart';

class FacultyLoginScreen extends StatelessWidget {
  const FacultyLoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const LoginForm(
      title: 'Faculty Login',

      icon: Icons.badge_rounded,

      signupRoute: '/faculty-signup',

      role: 'faculty',
    );
  }
}
