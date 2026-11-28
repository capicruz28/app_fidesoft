// lib/core/theme/theme_provider.dart
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Gestiona el modo claro/oscuro y persiste la preferencia del usuario.
///
/// Usa la clave [prefsKey] en SharedPreferences. No toca claves de
/// credenciales, tokens ni sesión.
class ThemeProvider extends ChangeNotifier {
  /// Clave exclusiva de preferencia visual (no mezclar con auth).
  static const String prefsKey = 'ui_theme_mode';

  ThemeMode _themeMode = ThemeMode.light;
  bool _loaded = false;

  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;
  bool get isLoaded => _loaded;

  /// Carga la preferencia guardada. Llamar una vez al arranque.
  Future<void> loadSavedTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(prefsKey);
      if (stored == 'dark') {
        _themeMode = ThemeMode.dark;
      } else if (stored == 'light') {
        _themeMode = ThemeMode.light;
      } else {
        _themeMode = ThemeMode.light;
      }
    } catch (_) {
      _themeMode = ThemeMode.light;
    } finally {
      _loaded = true;
      notifyListeners();
    }
  }

  Future<void> toggleTheme(bool isOn) async {
    await setThemeMode(isOn ? ThemeMode.dark : ThemeMode.light);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        prefsKey,
        mode == ThemeMode.dark ? 'dark' : 'light',
      );
    } catch (_) {
      // Preferencia visual no crítica: no interrumpir UI.
    }
  }
}
