import 'package:flutter/material.dart';

import '../../widgets/student_auth_form.dart';

class StudentSignupScreen extends StatelessWidget {
  const StudentSignupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const StudentAuthForm(isSignup: true);
  }
}
