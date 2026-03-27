// lib/models/app_notification.dart

class AppNotification {
  final String id;
  final String title;
  final String body;
  final String type; // order/promo/system
  final String? refId;
  final bool read;
  final String createdAt; // ISO string

  AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.read,
    required this.createdAt,
    this.refId,
  });

  factory AppNotification.fromMap(String id, Map<dynamic, dynamic> m) {
    return AppNotification(
      id: id,
      title: (m['title'] ?? '').toString(),
      body: (m['body'] ?? '').toString(),
      type: (m['type'] ?? 'system').toString(),
      refId: m['refId']?.toString(),
      read: (m['read'] ?? false) == true,
      createdAt: (m['createdAt'] ?? '').toString(),
    );
  }
}
