import 'package:flutter/material.dart';

/// Context-bound semantic colors shared by all RoomRadar views.
/// Never cache this palette across builds: the inherited theme can change.
class UiPalette {
  final ThemeData theme;
  const UiPalette._(this.theme);

  static UiPalette of(BuildContext context) => UiPalette._(Theme.of(context));
  ColorScheme get scheme => theme.colorScheme;
  bool get dark => theme.brightness == Brightness.dark;
  Color get primary => scheme.primary;
  Color get onPrimary => scheme.onPrimary;
  Color get secondary => scheme.tertiary;
  Color get background => theme.scaffoldBackgroundColor;
  Color get surface => scheme.surface;
  Color get text => scheme.onSurface;
  Color get muted => scheme.onSurfaceVariant;
  Color get outline => scheme.outlineVariant;
  Color get tint => scheme.primaryContainer;
  Color get gradientEnd =>
      Color.lerp(primary, dark ? Colors.white : Colors.black, 0.10)!;
  Color get selection => onPrimary.withValues(alpha: 0.15);
  Color get success => dark ? const Color(0xFF86EFAC) : const Color(0xFF15803D);
  Color get warning => dark ? const Color(0xFFFCD34D) : const Color(0xFF92400E);
  Color get error => scheme.error;
  Color get successTint => success.withValues(alpha: 0.14);
  Color get warningTint => warning.withValues(alpha: 0.14);
  Color get errorTint => error.withValues(alpha: 0.14);
}
