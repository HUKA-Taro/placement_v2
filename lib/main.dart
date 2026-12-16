import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'shared/app_version_gate.dart';
import 'package:flutter/material.dart';
import 'services/notifications/custom_push_service.dart';

import 'locator.dart';
import 'shared/app_theme.dart';
import 'services/routing/navigationService.dart';
import 'services/routing/placement_routes.dart';
import 'services/auth/auth_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await AppTheme.load();
  } catch (error) {
    debugPrint('Could not load appearance settings: $error');
  }
  runApp(ValueListenableBuilder<ThemeMode>(
    valueListenable: AppTheme.mode,
    builder: (_, mode, __) => AppVersionGate(
      prepareSession: _prepareSessionBeforeGate,
      start: _initializeApp,
      themeMode: mode,
      app: () => MyApp(themeMode: mode),
    ),
  ));
}

Future<void> _prepareSessionBeforeGate() async {
  final auth = AuthService();
  try {
    await auth.initState().timeout(const Duration(seconds: 2));
    if (!await auth.hasStoredSession()) return;
  } catch (error) {
    debugPrint('[startup] session restore unavailable (${error.runtimeType})');
    return;
  }

  try {
    final authenticated = await auth.refreshToken().timeout(
      const Duration(seconds: 12),
    );
    if (!authenticated) {
      if (await auth.hasStoredSession()) {
        throw const _SessionAuthenticationUnavailable();
      }
      return;
    }
  } on _SessionAuthenticationUnavailable {
    rethrow;
  } catch (error) {
    debugPrint('[startup] session validation unavailable (${error.runtimeType})');
    throw const _SessionAuthenticationUnavailable();
  }

  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;

  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp().timeout(const Duration(seconds: 3));
    }
    await auth
        .reportDeviceActivityOpened()
        .timeout(const Duration(seconds: 3));
  } catch (error) {
    debugPrint('[startup] activity report skipped (${error.runtimeType})');
  }
}

class _SessionAuthenticationUnavailable implements Exception {
  const _SessionAuthenticationUnavailable();
}

Future<void> _initializeApp() async {
  if (!locator.isRegistered<NavigationService>()) setupLocator();
  // The wrapper needs the local session box to distinguish signed-in users
  // from signed-out users. Let a storage failure reach AppVersionGate's Retry
  // screen instead of silently presenting an empty sign-in session.
  await AuthService().initState();

  // Push setup can involve remote services. It must not hold the first screen open.
  unawaited(_initializePush());
}

Future<bool> _refreshAuthToken() async {
  try {
    return await AuthService().refreshToken();
  } catch (error) {
    debugPrint('[auth] startup token refresh failed (${error.runtimeType})');
    return false;
  }
}

Future<void> _refreshAndReportActivity() async {
  if (!await _refreshAuthToken()) return;
  try {
    await AuthService().reportDeviceActivityOpened();
  } catch (error) {
    debugPrint('[startup] activity report skipped (${error.runtimeType})');
  }
}

Future<void> _initializePush() async {
  try {
    await CustomPushService.initialize();
  } catch (error) {
    debugPrint('[push] setup unavailable (${error.runtimeType})');
  }
}

class MyApp extends StatefulWidget {
  const MyApp({super.key, required this.themeMode});

  final ThemeMode themeMode;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(AuthService().reportDeviceActivityOpened());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshAndReportActivity());
    }
  }

  @override
  void didChangePlatformBrightness() {
    if (AppTheme.mode.value == ThemeMode.system) {
      AppTheme.syncSystemBars();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      themeAnimationDuration: const Duration(milliseconds: 350),
      themeAnimationCurve: Curves.easeInOut,
      navigatorKey: locator<NavigationService>().navigatorKey,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: widget.themeMode,
      title: 'Placement V2',
      initialRoute: '/',
      onGenerateRoute: RouteGeneratorPlacement.getRoutes,
      debugShowCheckedModeBanner: false,
    );
  }
}
