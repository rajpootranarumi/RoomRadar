import 'package:flutter/material.dart';

import '../../widgets/login_form.dart';

class StudentLoginScreen extends StatelessWidget {
  const StudentLoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const LoginForm(
      title: 'Student Login',
      icon: Icons.school_rounded,
      signupRoute: '/student-signup',
      role: 'student',
    );
  }
}
