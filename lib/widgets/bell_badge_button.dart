// lib/widgets/bell_badge_button.dart
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../screens/notifications_screen.dart';
import '../services/notification_repository.dart';

class BellBadgeButton extends StatelessWidget {
  const BellBadgeButton({super.key});

  @override
  Widget build(BuildContext context) {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) {
      return IconButton(
        tooltip: "Thông báo",
        onPressed: () {},
        icon: const Icon(Icons.notifications_none),
      );
    }

    final repo = NotificationRepository();

    return StreamBuilder<int>(
      stream: repo.watchUnreadCount(u.uid),
      builder: (context, snap) {
        final count = snap.data ?? 0;

        return IconButton(
          tooltip: "Thông báo",
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
            );
          },
          icon: Stack(
            clipBehavior: Clip.none,
            children: [
              const Icon(Icons.notifications_none),
              if (count > 0)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.redAccent,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Text(
                      count > 99 ? "99+" : "$count",
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
