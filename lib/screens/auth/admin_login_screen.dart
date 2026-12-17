import 'package:flutter/material.dart';

import '../../widgets/login_form.dart';

class AdminLoginScreen extends StatelessWidget {
  const AdminLoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const LoginForm(
      title: 'Admin Login',
      icon: Icons.admin_panel_settings_rounded,
      role: 'admin',
    );
  }
}
