import 'package:flutter/material.dart';
import '../screens/notifications/notificationsScreen.dart';

class NotificationHistoryAction extends StatelessWidget {
  const NotificationHistoryAction({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Notification history',
        icon: const Icon(Icons.notifications_outlined),
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => const NotificationsScreen(),
        )),
      );
}
