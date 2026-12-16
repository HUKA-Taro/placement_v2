import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';

class FirebaseUserService {
  static const _db = 'checker-status';
  static const _channel = MethodChannel('channeli/app_info');
  static bool _tokenRefreshListenerAttached = false;

  static Future<String?> ensureUid() async {
    try {
      final auth = FirebaseAuth.instance;
      final user = auth.currentUser ?? (await auth.signInAnonymously()).user;
      return user?.uid;
    } catch (_) { return null; }
  }

  static Future<void> registerInstallation() async {
    final uid = await ensureUid();
    if (uid == null) return;
    final firestore = FirebaseFirestore.instanceFor(app: Firebase.app(), databaseId: _db);
    if (!_tokenRefreshListenerAttached) {
      _tokenRefreshListenerAttached = true;
      FirebaseMessaging.instance.onTokenRefresh.listen((_) async {
        await _writeCurrentInstallation(uid, firestore);
      });
    }
    try {
      await _writeCurrentInstallation(uid, firestore);
    } catch (_) { /* Firestore rules/auth may not be deployed yet. */ }
  }

  static Future<void> _writeCurrentInstallation(
      String uid, FirebaseFirestore firestore) async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;
      final hash = await _channel.invokeMethod<String>('androidIdHash');
      if (hash == null || !RegExp(r'^[a-f0-9]{64}$').hasMatch(hash)) return;
      await firestore.collection('notification_installations').doc(uid).set({
        'fcm_token': token,
        'android_id_hash': hash,
        'updated_at': FieldValue.serverTimestamp(),
        'app_id': 'placementv2',
      }, SetOptions(merge: true));
    } catch (_) {
      // Installation registration is optional and must not block feed alerts.
    }
  }
}
