import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;

class CustomPushService {
  static const _notifications = MethodChannel('placement_v2/notifications');
  static final _statusClient = http.Client();
  static Timer? _backendTimer;
  static bool _checkingBackend = false;
  static const topics = {
    'placement_v2_alerts': 'Placement results',
    'placement_v2_internship_alerts': 'Internship results',
  };

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<Box<bool>> _box() => Hive.openBox<bool>('push_preferences');
  static Future<bool> enabled(String topic) async =>
      (await _box()).get(topic) ?? true;
  static Future<void> _save(String topic, bool value) async =>
      (await _box()).put(topic, value);

  static Future<void> setEnabled(String topic, bool value) async {
    await _save(topic, value);
    await _sync(topic, value);
  }

  static Future<void> _sync(String topic, bool value) async {
    if (!supported) return;
    final messaging = FirebaseMessaging.instance;
    if (!value) {
      await messaging.unsubscribeFromTopic(topic);
      return;
    }
    final permission = await messaging.requestPermission();
    if (permission.authorizationStatus == AuthorizationStatus.authorized ||
        permission.authorizationStatus == AuthorizationStatus.provisional) {
      await messaging.subscribeToTopic(topic);
    }
  }

  static Future<void> initialize() async {
    if (!supported) return;
    await Firebase.initializeApp();
    final preferences = await _box();
    if (!preferences.containsKey('placement_v2_internship_alerts') && preferences.containsKey('placement_v2_alerts')) {
      await preferences.put('placement_v2_internship_alerts', preferences.get('placement_v2_alerts') ?? true);
    }
    try { await FirebaseMessaging.instance.unsubscribeFromTopic('placement_v2_deadlines'); } catch (_) {}
    const notifications = MethodChannel('placement_v2/notifications');
    FirebaseMessaging.onMessage.listen((message) async {
      if (message.data['type'] == 'placement_deadline_change') return;
      final topic = message.data['feed'] == 'internship_company' ? 'placement_v2_internship_alerts' : 'placement_v2_alerts';
      try {
        final notification = message.notification;
        if (notification == null || !await enabled(topic)) return;
        await notifications.invokeMethod('show', {
          'title': notification.title,
          'body': notification.body,
        });
      } catch (error) {
        debugPrint('Unable to show Placement push: $error');
      }
    });
    for (final topic in topics.keys) {
      try {
        await _sync(topic, await enabled(topic));
      } catch (error) {
        debugPrint('Unable to sync notification preference for $topic: $error');
      }
    }
    _backendTimer?.cancel();
    unawaited(checkBackendAvailability());
    _backendTimer = Timer.periodic(const Duration(seconds: 30),
        (_) => unawaited(checkBackendAvailability()));
  }

  static Future<void> checkBackendAvailability() async {
    if (!supported || _checkingBackend) return;
    _checkingBackend = true;
    try {
      final url = Uri.https('firestore.googleapis.com',
          '/v1/projects/placement-apps/databases/checker-status/documents/checker_status/public');
      final response = await _statusClient.get(url).timeout(const Duration(seconds: 5));
      if (response.statusCode == 404) {
        await _handleBackendAvailability(true);
        return;
      }
      if (response.statusCode != 200) return;
      final fields = (jsonDecode(response.body) as Map)['fields'] as Map;
      final expiry = fields['expires_at']?['timestampValue'];
      if (expiry is! String) return;
      final offline = !DateTime.now().toUtc().isBefore(DateTime.parse(expiry).toUtc());
      await _handleBackendAvailability(offline);
    } catch (error) {
      debugPrint('Unable to check Checker availability: $error');
    } finally {
      _checkingBackend = false;
    }
  }

  static Future<void> _handleBackendAvailability(bool offline) async {
    final box = await Hive.openBox<dynamic>('backend_availability');
    final wasOffline = box.get('offline_seen') == true;
    final alreadyNotified = box.get('offline_notified') == true;
    final anyEnabled = await _hasEnabledFeed();
    final allowed = anyEnabled &&
        (await _notifications.invokeMethod<bool>('allowed') ?? false);
    if (offline) {
      await box.put('offline_seen', true);
      if (allowed && !alreadyNotified) {
        await _notifications.invokeMethod<void>('show', {
          'title': 'Placement backend is offline',
          'body': 'Notifications are paused while the backend is unavailable.',
        });
        await box.put('offline_notified', true);
      }
      return;
    }
    if (!wasOffline) return;
    if (!anyEnabled) {
      await box.put('offline_seen', false);
      await box.put('offline_notified', false);
      return;
    }
    if (alreadyNotified) {
      if (!allowed) return;
      await _notifications.invokeMethod<void>('show', {
        'title': 'Placement backend is back online',
        'body': 'Notification services will resume shortly.',
      });
    }
    await box.put('offline_seen', false);
    await box.put('offline_notified', false);
  }

  static Future<bool> _hasEnabledFeed() async {
    for (final topic in topics.keys) {
      if (await enabled(topic)) return true;
    }
    return false;
  }
}
