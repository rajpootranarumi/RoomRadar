import 'package:flutter/material.dart';

import '../ui/ui_palette.dart';

/// Compatibility entry point for the context-bound semantic palette.
class AppColors {
  AppColors._();
  static UiPalette of(BuildContext context) => UiPalette.of(context);
}
