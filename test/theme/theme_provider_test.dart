import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app_fidesoft/core/theme/theme_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ThemeProvider persistence', () {
    test('loadSavedTheme lee modo oscuro sin tocar claves de auth', () async {
      SharedPreferences.setMockInitialValues({
        ThemeProvider.prefsKey: 'dark',
        'access_token': 'must-not-be-read-by-theme',
        'saved_clave': 'must-not-be-touched',
      });

      final provider = ThemeProvider();
      await provider.loadSavedTheme();

      expect(provider.isDarkMode, isTrue);
      expect(provider.themeMode, ThemeMode.dark);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('access_token'), 'must-not-be-read-by-theme');
      expect(prefs.getString('saved_clave'), 'must-not-be-touched');
    });

    test('toggleTheme persiste en ui_theme_mode', () async {
      SharedPreferences.setMockInitialValues({});

      final provider = ThemeProvider();
      await provider.loadSavedTheme();
      expect(provider.isDarkMode, isFalse);

      await provider.toggleTheme(true);
      expect(provider.isDarkMode, isTrue);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(ThemeProvider.prefsKey), 'dark');
      expect(prefs.containsKey('access_token'), isFalse);
      expect(prefs.containsKey('saved_clave'), isFalse);
    });
  });
}
