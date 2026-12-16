
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsService {
  static const String _foldersKey = 'music_scan_folders';
  static const String _themeModeKey = 'app_theme_mode';
  static const String _themePaletteKey = 'app_theme_palette';

  static const String defaultFolder = '/music/';

  // Уведомления об изменении папок.
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  // Отдельные уведомления об изменении оформления.
  static final ValueNotifier<int> themeRevision =
      ValueNotifier<int>(0);

static const String defaultPalette = 'purple';

static const Map<String, Color> palettes = {
  'purple': Color(0xFF673AB7),
  'blue': Color(0xFF1976D2),
  'green': Color(0xFF388E3C),
  'red': Color(0xFFD32F2F),
  'orange': Color(0xFFEF6C00),
  'teal': Color(0xFF00897B),
  'pink': Color(0xFFE91E63),
  'indigo': Color(0xFF3F51B5),
  'cyan': Color(0xFF00ACC1),
  'amber': Color(0xFFFFA000),
};

  static SharedPreferences? _prefs;

  static Future<SharedPreferences> _getPrefs() async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  // ---------------- ПАПКИ ----------------

  static Future<List<String>> getFolders() async {
    final prefs = await _getPrefs();
    final saved = prefs.getStringList(_foldersKey);

    if (saved == null || saved.isEmpty) {
      return <String>[defaultFolder];
    }

    return saved;
  }

  static Future<void> setFolders(List<String> folders) async {
    final prefs = await _getPrefs();

    await prefs.setStringList(_foldersKey, folders);

    revision.value++;
  }

  static Future<void> resetToDefault() async {
    final prefs = await _getPrefs();

    await prefs.remove(_foldersKey);

    revision.value++;
  }

  // ---------------- ТЕМА ----------------

  static Future<ThemeMode> getThemeMode() async {
    final prefs = await _getPrefs();

    final value = prefs.getString(_themeModeKey);

    switch (value) {
      case 'light':
        return ThemeMode.light;

      case 'dark':
        return ThemeMode.dark;

      default:
        return ThemeMode.system;
    }
  }

  static Future<void> setThemeMode(ThemeMode mode) async {
    final prefs = await _getPrefs();

    String value;

    switch (mode) {
      case ThemeMode.light:
        value = 'light';
        break;

      case ThemeMode.dark:
        value = 'dark';
        break;

      case ThemeMode.system:
        value = 'system';
        break;
    }

    await prefs.setString(_themeModeKey, value);

    themeRevision.value++;
  }

// ---------------- ЦВЕТОВЫЕ ПАЛИТРЫ ----------------



static Future<String> getThemePalette() async {
  final prefs = await _getPrefs();
  final saved = prefs.getString(_themePaletteKey);

  if (saved == null || !palettes.containsKey(saved)) {
    return defaultPalette;
  }

  return saved;
}

static Future<void> setThemePalette(String palette) async {
  if (!palettes.containsKey(palette)) return;

  final prefs = await _getPrefs();

  await prefs.setString(_themePaletteKey, palette);

  themeRevision.value++;
}

static Future<Color> getThemeColor() async {
  final palette = await getThemePalette();

  return palettes[palette] ?? palettes[defaultPalette]!;
}

  // Сброс только оформления.
  static Future<void> resetAppearance() async {
    final prefs = await _getPrefs();

    await prefs.remove(_themeModeKey);
    await prefs.remove(_themePaletteKey);

    themeRevision.value++;
  }
}
