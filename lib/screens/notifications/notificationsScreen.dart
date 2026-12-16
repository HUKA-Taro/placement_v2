import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../../services/firebase_user_service.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, this.embedded = false});
  final bool embedded;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  static const _database = 'checker-status';
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final firestore = FirebaseFirestore.instanceFor(
          app: Firebase.app(), databaseId: _database);
      final cutoff = Timestamp.fromDate(
          DateTime.now().toUtc().subtract(const Duration(days: 7)));
      final broadcastRef = firestore
          .collection('notification_history')
          .doc('placementv2')
          .collection('items');
      final recent = await broadcastRef
          .where('created_at', isGreaterThanOrEqualTo: cutoff)
          .orderBy('created_at', descending: true)
          .limit(100)
          .get();
      final now = Timestamp.now();
      final pins = await broadcastRef
          .where('pinned', isEqualTo: true)
          .where('pin_expires_at', isGreaterThan: now)
          .orderBy('pin_expires_at')
          .limit(100)
          .get();
      final byId = <String, Map<String, dynamic>>{};
      for (final doc in [...recent.docs, ...pins.docs]) {
        byId[doc.id] = {'id': doc.id, ...doc.data(), 'private': false};
      }
      final uid = await FirebaseUserService.ensureUid();
      if (uid != null) {
        try {
          final own = firestore
              .collection('notification_targets')
              .doc(uid)
              .collection('items');
          final privateRecent = await own
              .where('created_at', isGreaterThanOrEqualTo: cutoff)
              .orderBy('created_at', descending: true)
              .limit(100)
              .get();
          for (final doc in privateRecent.docs) {
            byId['private:${doc.id}'] = {
              'id': doc.id,
              ...doc.data(),
              'private': true
            };
          }
          final privatePins = await own
              .where('pinned', isEqualTo: true)
              .where('pin_expires_at', isGreaterThan: now)
              .orderBy('pin_expires_at')
              .limit(100)
              .get();
          for (final doc in privatePins.docs) {
            byId['private:${doc.id}'] = {
              'id': doc.id,
              ...doc.data(),
              'private': true
            };
          }
        } catch (_) {
          // Broadcast history remains available if private rules are unavailable.
        }
      }
      final rows = byId.values.where((item) {
        final created = _date(item['created_at']);
        if (created == null) return false;
        final isActivePin = item['pinned'] == true &&
            (_date(item['pin_expires_at'])?.isAfter(now.toDate().toUtc()) ??
                false);
        final isWithinHistoryWindow = !created.isBefore(cutoff.toDate());
        if (!isWithinHistoryWindow && !isActivePin) return false;
        final expires = _date(item['history_expires_at']);
        return isActivePin ||
            expires == null ||
            expires.isAfter(now.toDate().toUtc());
      }).toList();
      rows.sort((a, b) {
        final ap = _isActivePin(a);
        final bp = _isActivePin(b);
        if (ap != bp) return ap ? -1 : 1;
        return (_date(b['created_at']) ?? DateTime(0))
            .compareTo(_date(a['created_at']) ?? DateTime(0));
      });
      if (mounted) setState(() => _items = rows.take(100).toList());
    } catch (_) {
      if (mounted)
        setState(() => _error = 'Notification history is unavailable.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  static DateTime? _date(dynamic value) => value is Timestamp
      ? value.toDate().toUtc()
      : value is DateTime
          ? value.toUtc()
          : null;

  bool _isActivePin(Map<String, dynamic> item) =>
      item['pinned'] == true &&
      (_date(item['pin_expires_at'])?.isAfter(DateTime.now().toUtc()) ?? false);

  @override
  Widget build(BuildContext context) {
    Widget content;
    if (_loading) {
      content = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      content = Center(child: Text(_error!));
    } else if (_items.isEmpty) {
      content = const Center(child: Text('No recent notifications'));
    } else {
      final pinned = _items.where(_isActivePin).toList();
      final broadcast = _items
          .where((item) => !_isActivePin(item) && item['private'] != true)
          .toList();
      final targeted = _items
          .where((item) => !_isActivePin(item) && item['private'] == true)
          .toList();
      content = RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.only(top: 8, bottom: 24),
          children: [
            if (pinned.isNotEmpty) ...[
              _sectionHeading(context, 'Pinned', pinned.length),
              for (final item in pinned) _historyCard(context, item),
            ],
            if (broadcast.isNotEmpty) ...[
              _sectionHeading(context, 'Broadcast', broadcast.length),
              for (final item in broadcast) _historyCard(context, item),
            ],
            if (targeted.isNotEmpty) ...[
              _sectionHeading(context, 'For you', targeted.length),
              for (final item in targeted) _historyCard(context, item),
            ],
          ],
        ),
      );
    }

    return Scaffold(
      appBar: widget.embedded
          ? null
          : AppBar(
              title: const Text('Notification history'),
              actions: [
                IconButton(
                  tooltip: 'Refresh notification history',
                  onPressed: _load,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
      body: content,
    );
  }

  Widget _sectionHeading(BuildContext context, String title, int count) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Row(
          children: [
            Text(title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    )),
            const SizedBox(width: 8),
            Text('$count',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    )),
          ],
        ),
      );

  Widget _historyCard(BuildContext context, Map<String, dynamic> item) {
    final colors = Theme.of(context).colorScheme;
    final created = _date(item['created_at']);
    final activePin = _isActivePin(item);
    final metadata = <String>[
      if (item['source'] != null) _sourceLabel(item['source'].toString()),
      if (created != null) _dateLabel(created),
    ];

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    (item['title'] ?? 'Notification').toString(),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                if (activePin) ...[
                  const SizedBox(width: 10),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'PINNED',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: colors.onPrimaryContainer,
                            fontWeight: FontWeight.w800,
                            letterSpacing: .3,
                          ),
                    ),
                  ),
                ],
              ],
            ),
            if ((item['body'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 7),
              Text((item['body'] ?? '').toString(),
                  style: Theme.of(context).textTheme.bodyMedium),
            ],
            const SizedBox(height: 9),
            Text(
              metadata.join('  |  '),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }

  String _sourceLabel(String source) => switch (source) {
        'checker' => 'Checker',
        'admin' => 'Admin',
        'demo' => 'Demo',
        'azure' => 'Backend status',
        _ => source,
      };

  String _dateLabel(DateTime date) {
    final ist = date.toUtc().add(const Duration(hours: 5, minutes: 30));
    final two = (int value) => value.toString().padLeft(2, '0');
    final hour = ist.hour % 12 == 0 ? 12 : ist.hour % 12;
    final meridiem = ist.hour < 12 ? 'AM' : 'PM';
    return '${two(ist.day)} ${_month(ist.month)} ${ist.year}, '
        '${two(hour)}:${two(ist.minute)} $meridiem IST';
  }

  String _month(int month) => const [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ][month - 1];
}
