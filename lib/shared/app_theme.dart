import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppTheme {
  static const _key = 'appearance_theme';
  static const _brandBlue = Color(0xFF5288DA);
  static const _darkAccent = Color(0xFF8AB4F8);
  static const _darkSurface = Color(0xFF121821);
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
    syncSystemBars();
    try {
      await const MethodChannel('channeli/app_info')
          .invokeMethod<void>('setLaunchTheme', {'mode': mode.value.name});
    } catch (_) {
      // Theme selection remains usable on platforms without the Android channel.
    }
  }

  static bool _isDarkMode() {
    final platformBrightness =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
    return switch (mode.value) {
      ThemeMode.dark => true,
      ThemeMode.light => false,
      ThemeMode.system => platformBrightness == Brightness.dark,
    };
  }

  static void syncSystemBars() {
    final isDark = _isDarkMode();
    final statusBarSurface = isDark ? _darkSurface : _brandBlue;
    final systemSurface = isDark ? _darkSurface : Colors.white;
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarColor: statusBarSurface,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: systemSurface,
      systemNavigationBarIconBrightness:
          isDark ? Brightness.light : Brightness.dark,
      systemNavigationBarDividerColor: systemSurface,
      systemNavigationBarContrastEnforced: false,
    ));
  }

  static final light = _theme(Brightness.light);
  static final dark = _theme(Brightness.dark);

  static ThemeData _theme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final primary = isDark ? _darkAccent : _brandBlue;
    final onPrimary = isDark ? const Color(0xFF142033) : Colors.white;
    final surface = isDark ? _darkSurface : Colors.white;
    final cardSurface = isDark ? const Color(0xFF1C2633) : Colors.white;
    final appBarSurface = isDark ? _darkSurface : _brandBlue;
    final appBarForeground = isDark ? _darkAccent : Colors.white;

    final colors = ColorScheme.fromSeed(
      seedColor: _brandBlue,
      brightness: brightness,
    ).copyWith(
      primary: primary,
      onPrimary: onPrimary,
      secondary: primary,
      onSecondary: onPrimary,
      surface: surface,
      onSurface: isDark ? const Color(0xFFE9EDF5) : const Color(0xFF444444),
      outline: isDark ? const Color(0xFF455164) : const Color(0xFFC4C4C4),
    );

    return ThemeData(
      colorScheme: colors,
      primaryColor: primary,
      scaffoldBackgroundColor: surface,
      dividerColor: isDark ? const Color(0xFF303A49) : const Color(0xFFC4C4C4),
      cardTheme: CardThemeData(
        color: cardSurface,
        elevation: isDark ? 1 : 2,
        margin: const EdgeInsets.all(8),
      ),
      appBarTheme: AppBarTheme(
        surfaceTintColor: Colors.transparent,
        backgroundColor: appBarSurface,
        foregroundColor: appBarForeground,
        iconTheme: IconThemeData(color: appBarForeground),
        titleTextStyle: TextStyle(
          color: appBarForeground,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: appBarSurface,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
          systemNavigationBarColor: surface,
          systemNavigationBarIconBrightness:
              isDark ? Brightness.light : Brightness.dark,
          systemNavigationBarDividerColor: surface,
          systemNavigationBarContrastEnforced: false,
        ),
        elevation: 0,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: cardSurface,
        selectedItemColor: primary,
        unselectedItemColor: colors.onSurfaceVariant,
        selectedLabelStyle: const TextStyle(fontSize: 12),
        unselectedLabelStyle: const TextStyle(fontSize: 12),
        type: BottomNavigationBarType.fixed,
        elevation: 8,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: onPrimary,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: primary),
      ),
      visualDensity: VisualDensity.adaptivePlatformDensity,
    );
  }
}
