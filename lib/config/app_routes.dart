import 'package:flutter/material.dart';

import '../screens/auth/auth_gate.dart';
import '../screens/auth/student_login_screen.dart';
import '../screens/auth/student_signup_screen.dart';
import '../screens/auth/faculty_login_screen.dart';
import '../screens/auth/faculty_signup_screen.dart';
import '../screens/auth/admin_login_screen.dart';

class AppRoutes {
  static final routes = <String, WidgetBuilder>{
    '/': (context) => const AuthGate(),

    '/student-login': (context) => const StudentLoginScreen(),

    '/student-signup': (context) => const StudentSignupScreen(),

    '/faculty-login': (context) => const FacultyLoginScreen(),

    '/faculty-signup': (context) => const FacultySignupScreen(),

    '/admin-login': (context) => const AdminLoginScreen(),
  };
}
