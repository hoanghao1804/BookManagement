// lib/screens/notifications_screen.dart
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/app_notification.dart';
import '../services/notification_repository.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) {
      return const Scaffold(
        body: Center(child: Text("Chưa đăng nhập.")),
      );
    }

    final repo = NotificationRepository();

    Future<void> pushTest() async {
      await repo.push(
        uid: u.uid,
        title: "Thông báo",
        body: "Chào bạn. Chúc bạn có trải nghiệm tốt với e-book!",
        type: "system",
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Đã tạo 1 thông báo.")),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text("Thông báo"),
        actions: [
          IconButton(
            tooltip: "Tạo test",
            onPressed: pushTest,
            icon: const Icon(Icons.add_alert_outlined),
          ),
          IconButton(
            tooltip: "Đọc hết",
            onPressed: () => repo.markAllRead(u.uid),
            icon: const Icon(Icons.done_all),
          ),
        ],
      ),
      body: StreamBuilder<List<AppNotification>>(
        stream: repo.watchByUser(u.uid),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  "Không đọc được thông báo.\nLỗi: ${snap.error}\n\n"
                  "Thường là do Rules RTDB chặn quyền read.",
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final items = snap.data ?? const <AppNotification>[];
          if (items.isEmpty) {
            return const Center(
              child: Text("Chưa có thông báo."),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final n = items[i];

              return Card(
                child: ListTile(
                  leading: Icon(
                    n.read ? Icons.notifications_none : Icons.notifications_active,
                  ),
                  title: Text(
                    n.title,
                    style: TextStyle(
                      fontWeight: n.read ? FontWeight.w700 : FontWeight.w900,
                    ),
                  ),
                  subtitle: Text(n.body),
                  trailing: n.read ? null : const Icon(Icons.circle, size: 10),
                  onTap: () async {
                    if (!n.read) {
                      await repo.markRead(uid: u.uid, notiId: n.id);
                    }
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
