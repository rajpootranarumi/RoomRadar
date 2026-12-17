/// Legacy layout constants retained for existing widgets.
/// Colors are provided by AppearanceTheme and UiPalette.
class RoomRadarDesign {
  RoomRadarDesign._();

  // ==========================================
  // SPACING SYSTEM
  // ==========================================

  static const double spaceXS = 4;

  static const double spaceSM = 8;

  static const double spaceMD = 16;

  static const double spaceLG = 24;

  static const double spaceXL = 32;

  // ==========================================
  // CORNER RADIUS
  // ==========================================

  static const double radiusSM = 8;

  static const double radiusMD = 12;

  static const double radiusLG = 16;

  static const double radiusXL = 24;

  // ==========================================
  // RESPONSIVE BREAKPOINTS
  // ==========================================

  static const double desktopBreakpoint = 1024;

  static const double compactBreakpoint = 420;

  static const double sidebarWidth = 248;

  static const double maxContentWidth = 1400;

  static bool isDesktop(double width) {
    return width >= desktopBreakpoint;
  }

  static bool isCompact(double width) {
    return width < compactBreakpoint;
  }

  static double pagePadding(double width) {
    return isDesktop(width) ? spaceLG : spaceMD;
  }
}
