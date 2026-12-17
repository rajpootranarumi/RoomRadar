import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ==========================================
// AVAILABLE ACCENT COLORS
// ==========================================

enum RoomRadarAccent {
  purple,
  blue,
  emerald,
  rose,
  teal,
  midnight;

  String get label {
    switch (this) {
      case RoomRadarAccent.purple:
        return 'Royal Purple';
      case RoomRadarAccent.blue:
        return 'Ocean Blue';
      case RoomRadarAccent.emerald:
        return 'Emerald';
      case RoomRadarAccent.rose:
        return 'Rose';
      case RoomRadarAccent.teal:
        return 'Teal';
      case RoomRadarAccent.midnight:
        return 'Midnight';
    }
  }

  Color get color {
    switch (this) {
      case RoomRadarAccent.purple:
        return const Color(0xFF8B5CF6);
      case RoomRadarAccent.blue:
        return const Color(0xFF2563EB);
      case RoomRadarAccent.emerald:
        return const Color(0xFF059669);
      case RoomRadarAccent.rose:
        return const Color(0xFFE11D48);
      case RoomRadarAccent.teal:
        return const Color(0xFF0D9488);
      case RoomRadarAccent.midnight:
        return const Color(0xFF6366F1);
    }
  }
}

// ==========================================
// APPEARANCE PREFERENCES MODEL
// ==========================================

class AppearancePreferences {
  final ThemeMode mode;
  final RoomRadarAccent accent;
  final bool sidebarCollapsed;

  const AppearancePreferences({
    this.mode = ThemeMode.light,
    this.accent = RoomRadarAccent.purple,
    this.sidebarCollapsed = false,
  });

  AppearancePreferences copyWith({
    ThemeMode? mode,
    RoomRadarAccent? accent,
    bool? sidebarCollapsed,
  }) {
    return AppearancePreferences(
      mode: mode ?? this.mode,
      accent: accent ?? this.accent,
      sidebarCollapsed: sidebarCollapsed ?? this.sidebarCollapsed,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'mode': mode.name,
      'accent': accent.name,
      'sidebarCollapsed': sidebarCollapsed,
    };
  }

  factory AppearancePreferences.fromMap(Map<String, dynamic> data) {
    return AppearancePreferences(
      mode: ThemeMode.values.firstWhere(
        (value) => value.name == data['mode'],
        orElse: () => ThemeMode.light,
      ),

      accent: RoomRadarAccent.values.firstWhere(
        (value) => value.name == data['accent'],
        orElse: () => RoomRadarAccent.purple,
      ),

      sidebarCollapsed: data['sidebarCollapsed'] == true,
    );
  }
}

// ==========================================
// GLOBAL APPEARANCE CONTROLLER
// ==========================================

class AppearanceController extends ChangeNotifier {
  AppearanceController._();

  static final instance = AppearanceController._();

  static const storageKey = 'roomradar_appearance_v1';

  final SharedPreferencesAsync storage = SharedPreferencesAsync();

  AppearancePreferences _preferences = const AppearancePreferences();

  AppearancePreferences get preferences => _preferences;

  Future<void>? _initialization;

  bool ready = false;
  bool saving = false;

  String? error;

  // ==========================================
  // LOAD SAVED PREFERENCES
  // ==========================================

  Future<void> initialize() {
    return _initialization ??= loadPreferences();
  }

  Future<void> loadPreferences() async {
    try {
      final saved = await storage.getString(storageKey);

      if (saved != null) {
        final data = jsonDecode(saved);

        if (data is Map<String, dynamic>) {
          _preferences = AppearancePreferences.fromMap(data);
        }
      }
    } catch (_) {
      error = 'Unable to load saved appearance settings.';
    } finally {
      ready = true;
      notifyListeners();
    }
  }

  // ==========================================
  // SAVE UPDATED PREFERENCES
  // ==========================================

  Future<void> update(AppearancePreferences value) async {
    await initialize();

    if (saving) return;

    final previous = _preferences;

    saving = true;
    error = null;

    // Apply the appearance immediately.

    _preferences = value;

    notifyListeners();

    try {
      await storage.setString(storageKey, jsonEncode(value.toMap()));
    } catch (_) {
      // Restore previous preferences on failure.

      _preferences = previous;

      error = 'Unable to save appearance settings. Try again.';
    } finally {
      saving = false;
      notifyListeners();
    }
  }

  // ==========================================
  // CHANGE LIGHT / DARK / SYSTEM MODE
  // ==========================================

  Future<void> setMode(ThemeMode mode) {
    return update(_preferences.copyWith(mode: mode));
  }

  // ==========================================
  // CHANGE ACCENT COLOR
  // ==========================================

  Future<void> setAccent(RoomRadarAccent accent) {
    return update(_preferences.copyWith(accent: accent));
  }

  // ==========================================
  // COLLAPSE / EXPAND SIDEBAR
  // ==========================================

  Future<void> toggleSidebar() {
    return update(
      _preferences.copyWith(sidebarCollapsed: !_preferences.sidebarCollapsed),
    );
  }

  // ==========================================
  // QUICK LIGHT / DARK TOGGLE
  // ==========================================

  Future<void> toggleDarkMode(Brightness currentBrightness) {
    return setMode(
      currentBrightness == Brightness.dark ? ThemeMode.light : ThemeMode.dark,
    );
  }

  // ==========================================
  // RESET DEFAULT APPEARANCE
  // ==========================================

  Future<void> reset() {
    return update(const AppearancePreferences());
  }
}
