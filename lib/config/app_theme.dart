import 'package:flutter/material.dart';

/// Compatibility entry point; the root MaterialApp owns the selected theme.
class AppTheme {
  AppTheme._();
  static ThemeData of(BuildContext context) => Theme.of(context);
}
