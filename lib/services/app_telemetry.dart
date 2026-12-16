import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_performance/firebase_performance.dart';
import 'package:flutter/foundation.dart';

class AppTelemetry {
  static Future<void> initialize() async {
    try {
      await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(true);
      await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(true);
      await FirebasePerformance.instance.setPerformanceCollectionEnabled(true);
      FlutterError.onError = (details) {
        unawaited(FirebaseCrashlytics.instance.recordError(
          StateError('Flutter framework error'),
          details.stack ?? StackTrace.current,
          reason: 'flutter_framework_error',
          fatal: true,
        ));
        FlutterError.presentError(details);
      };
      PlatformDispatcher.instance.onError = (error, stack) {
        unawaited(FirebaseCrashlytics.instance.recordError(
          StateError('Uncaught asynchronous app error'),
          stack,
          reason: 'uncaught_async_error',
          fatal: true,
        ));
        return true;
      };
    } catch (error) {
      debugPrint(
          '[telemetry] Firebase monitoring unavailable: ${error.runtimeType}');
    }
  }
}
