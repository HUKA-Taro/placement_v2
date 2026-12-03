import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppTheme {
  static const _key = 'appearance_theme';
  static final _preferences = SharedPreferencesAsync();
  static final mode = ValueNotifier(ThemeMode.system);

  static Future<void> load() async {
    final stored = await _preferences.getString(_key);
    mode.value = switch (stored) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    await _syncLaunchTheme();
  }

  static Future<void> save(ThemeMode selection) async {
    await _preferences.setString(_key, selection.name);
    mode.value = selection;
    await _syncLaunchTheme();
  }

  static Future<void> _syncLaunchTheme() async {
    try {
      await const MethodChannel('channeli/app_info').invokeMethod<void>('setLaunchTheme', {'mode': mode.value.name});
    } catch (_) {
      // Theme selection remains usable on platforms without the Android channel.
    }
  }

  static final light = _theme(Brightness.light);
  static final dark = _theme(Brightness.dark);

  static ThemeData _theme(Brightness brightness) {

    final isDark = brightness == Brightness.dark;
    final brand = isDark ? const Color(0xFF9DBBFF) : const Color(0xFF73A1FD);
    final bar = isDark ? const Color(0xFF315FAD) : brand;
    final colors = ColorScheme.fromSeed(
      seedColor: const Color(0xFF73A1FD),
      brightness: brightness,
    ).copyWith(primary: brand, surface: isDark ? const Color(0xFF121318) : Colors.white);
    return ThemeData(
      primaryColor: colors.primary,
      appBarTheme: AppBarTheme(
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: SystemUiOverlayStyle(statusBarColor: bar, statusBarIconBrightness: Brightness.light, statusBarBrightness: Brightness.dark),
        backgroundColor: bar,
        foregroundColor: Colors.white,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: bar,
        foregroundColor: Colors.white,
      ),
      colorScheme: colors,
      scaffoldBackgroundColor: colors.surface,
      visualDensity: VisualDensity.adaptivePlatformDensity,
    );
  }
}
