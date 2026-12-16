import 'dart:async';
import 'dart:convert';
import '../device_registry.dart';

import 'package:http/http.dart' as http;
import 'package:hive_flutter/hive_flutter.dart';

import '../../locator.dart';
import '../../resources/endpoints.dart';
import '../../resources/strings.dart';
import '../../shared/GlobalCache.dart';
import '../../shared/debugLog.dart';

class AuthService {
  // FetchService _fetchService;
  static final AuthService _auth = AuthService._internal();

  factory AuthService() => _auth;

  AuthService._internal();

  Future<void> initState() => _ensureAuthBox();

  Box<dynamic>? _box;
  Future<void>? _boxOpening;
  bool _hiveInitialized = false;
  int _sessionGeneration = 0;

  Future<void> _ensureAuthBox() {
    if (_box?.isOpen == true) return Future<void>.value();
    final opening = _boxOpening;
    if (opening != null) return opening;

    late final Future<void> attempt;
    attempt = _openEncryptedBox().whenComplete(() {
      if (identical(_boxOpening, attempt)) _boxOpening = null;
    });
    _boxOpening = attempt;
    return attempt;
  }

  Future<int> signInWithEmailPassword(Map<String, String> data) async {
    var jsonData;
    try {
      // Invalidate refresh requests belonging to a previous account.
      _sessionGeneration++;
      await _ensureAuthBox();
      var res = await http
          .post(Uri.parse(EndPoints.HOST + EndPoints.LOGIN), body: data)
          .timeout(const Duration(seconds: 15));
      debugLog("Login request returned status ${res.statusCode}");
      if (res.statusCode == 200) {
        jsonData = json.decode(res.body);
        await _encrypt(jsonData["access"], jsonData["refresh"]);
        return 0;
      }
      return -2;
    } catch (e) {
      debugLog(e.toString());
      return -1;
    }
  }

  Future<bool>? _refreshInFlight;

  // Concurrent callers (app-resume listener, parallel 401 retries) must share
  // one refresh attempt instead of racing separate requests on the same token.
  Future<bool> refreshToken() {
    return _refreshInFlight ??= _doRefreshToken().whenComplete(() {
      _refreshInFlight = null;
    });
  }

  Future<bool> _doRefreshToken() async {
    try {
      await _ensureAuthBox();
      final refresh = _box?.get('refresh');
      if (refresh is! String || refresh.isEmpty) return false;
      final generation = _sessionGeneration;

      var _res = await http.post(
        Uri.parse(EndPoints.HOST + EndPoints.REFRESH),
        body: {'refresh': refresh},
      ).timeout(const Duration(seconds: 10));
      if (_res.statusCode == 200) {
        final responseData = json.decode(_res.body);
        if (generation != _sessionGeneration || _box?.get('refresh') != refresh) {
          return false;
        }
        await _box?.put('access', responseData['access']);
        if (responseData['refresh'] is String &&
            (responseData['refresh'] as String).isNotEmpty) {
          await _box?.put('refresh', responseData['refresh']);
        }
        return true;
      }
      // Only an explicit 401/403 means the refresh token itself is dead
      // (expired/blacklisted). Other non-200s (5xx, 429, ...) are server-side
      // trouble, not proof the session is invalid, so don't wipe it for those.
      if ((_res.statusCode == 401 || _res.statusCode == 403) &&
          generation == _sessionGeneration &&
          _box?.get('refresh') == refresh) {
        await logOut();
      }
      return false;
    } catch (e) {
      // Network/parse failure: the refresh token may still be valid, so don't
      // wipe the session over a transient error.
      debugLog('Token refresh unavailable (${e.runtimeType})');
      return false;
    }
  }

  bool authStateListener() {
    final box = _box;
    if (box == null || !box.isOpen) return false;
    final access = box.get('access', defaultValue: '');
    return access is String && access.isNotEmpty;
  }

  Future<bool> hasStoredSession() async {
    await _ensureAuthBox();
    final access = _box?.get('access');
    final refresh = _box?.get('refresh');
    return (access is String && access.isNotEmpty) ||
        (refresh is String && refresh.isNotEmpty);
  }

  Future<String?> getAccessToken() async {
    await _ensureAuthBox();
    final access = _box?.get('access');
    return access is String && access.isNotEmpty ? access : null;
  }

  Future<DeviceRegistryIdentity?> loadDeviceRegistryIdentity() async {
    final box = _box;
    if (box == null || !box.isOpen) return null;
    final enrollmentNumber = box.get('registryEnrollmentNumber');
    if (enrollmentNumber is! String ||
        !RegExp(r'^\d{8}$').hasMatch(enrollmentNumber.trim())) {
      return null;
    }
    var name = box.get('registryName');
    if (name is! String || name.trim().isEmpty) {
      name = await _fetchRegistryName();
    }
    if (name is! String || name.trim().isEmpty) return null;
    return DeviceRegistryIdentity(
      name: name.trim(),
      enrollmentNumber: enrollmentNumber.trim(),
    );
  }

  Future<String?> _fetchRegistryName() async {
    final box = _box;
    if (box == null || !box.isOpen) return null;
    final access = box.get('access');
    if (access is! String || access.isEmpty) return null;
    try {
      final response = await http.get(
        Uri.parse(EndPoints.HOST + EndPoints.CANDIDATE),
        headers: {'Authorization': 'Bearer $access'},
      ).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return null;
      final data = json.decode(response.body);
      if (data is! Map<String, dynamic>) return null;
      final student = data['student'];
      if (student is! Map<String, dynamic>) return null;
      final person = student['person'];
      if (person is! Map<String, dynamic>) return null;
      final name = person['fullName'];
      if (name is! String || name.trim().isEmpty) return null;
      final normalized = name.trim();
      await box.put('registryName', normalized);
      return normalized;
    } catch (_) {
      return null;
    }
  }

  Future<void> recordDeviceSignIn(String enrollmentNumber) async {
    try {
      await _ensureAuthBox();
      final box = _box;
      if (box == null || !box.isOpen) return;
      final enrollment = enrollmentNumber.trim();
      if (!RegExp(r'^\d{8}$').hasMatch(enrollment)) return;
      await box.put('registryEnrollmentNumber', enrollment);
      await box.delete('registryName');
      final identity = await loadDeviceRegistryIdentity();
      if (identity != null) {
        await DeviceRegistry.instance.signedIn(identity);
      }
    } catch (_) {
      // Device activity reporting must not affect the sign-in flow.
    }
  }

  Future<void> reportDeviceActivityOpened() async {
    try {
      if (!await hasStoredSession()) return;
      final identity = await loadDeviceRegistryIdentity();
      await DeviceRegistry.instance
          .opened(identity)
          .timeout(const Duration(seconds: 3));
    } catch (_) {
      // Device activity reporting must not affect app startup or navigation.
    }
  }

  Future<bool> logOut() async {
    // Cancel any refresh response already in flight before clearing credentials.
    _sessionGeneration++;
    await _ensureAuthBox();
    DeviceRegistry.instance.endSession();
    locator<GlobalCache>().clear();
    final box = _box;
    if (box == null || !box.isOpen) return true;
    await box.delete('access');
    await box.delete('refresh');
    await box.delete('registryName');
    await box.delete('registryEnrollmentNumber');
    return true;
  }

  Future<void> _encrypt(String access, String refresh) async {
    await _ensureAuthBox();
    final box = _box;
    if (box == null || !box.isOpen) {
      throw StateError('Authentication storage is unavailable');
    }
    await box.put('access', access);
    await box.put('refresh', refresh);
  }

  Future<Map<String, String>> fetchHeaderProvider(String endpoint) async {
    await _ensureAuthBox();
    final access = _box?.get('access', defaultValue: '');
    return {'Authorization': 'Bearer ${access is String ? access : ''}'};
  }

  Future<void> _openEncryptedBox() async {
    debugLog("initialising box");
    if (!_hiveInitialized) {
      await Hive.initFlutter();
      _hiveInitialized = true;
    }
    _box = Hive.isBoxOpen(Strings.AUTH_BOX)
        ? Hive.box<dynamic>(Strings.AUTH_BOX)
        : await Hive.openBox<dynamic>(Strings.AUTH_BOX);
  }
}
