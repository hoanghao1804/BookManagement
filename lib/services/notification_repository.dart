import 'package:firebase_database/firebase_database.dart';
import '../models/app_notification.dart';

class NotificationRepository {
  DatabaseReference _r(String path) => FirebaseDatabase.instance.ref(path);

  Stream<List<AppNotification>> watchByUser(String uid) {
    return _r('notifications/$uid').onValue.map((e) {
      final v = e.snapshot.value;
      if (v is! Map) return <AppNotification>[];

      final items = v.entries.map((en) {
        final id = en.key.toString();
        final map = Map<dynamic, dynamic>.from(en.value as Map);
        return AppNotification.fromMap(id, map);
      }).toList();

      items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return items;
    }).asBroadcastStream();
  }

  Stream<int> watchUnreadCount(String uid) {
    final q = _r('notifications/$uid').orderByChild('read').equalTo(false);
    return q.onValue.map((e) {
      final v = e.snapshot.value;
      if (v is! Map) return 0;
      return v.length;
    }).asBroadcastStream();
  }

  Future<void> push({
    required String uid,
    required String title,
    required String body,
    required String type,
    String? refId,
  }) async {
    final now = DateTime.now().toIso8601String();
    final ref = _r('notifications/$uid').push();
    await ref.set({
      'title': title,
      'body': body,
      'type': type,
      'refId': refId,
      'read': false,
      'createdAt': now,
    });
  }

  Future<void> markRead({required String uid, required String notiId}) async {
    await _r('notifications/$uid/$notiId').update({'read': true});
  }

  Future<void> markAllRead(String uid) async {
    final snap = await _r('notifications/$uid').get();
    final v = snap.value;
    if (v is! Map) return;

    final updates = <String, dynamic>{};
    for (final en in v.entries) {
      final id = en.key.toString();
      updates['notifications/$uid/$id/read'] = true;
    }
    await FirebaseDatabase.instance.ref().update(updates);
  }

  // =========================
  // ✅ NEW: gửi thông báo cho toàn bộ user
  // =========================

  Future<List<String>> _getAllUserUids() async {
    // App của em thường lưu user ở 'users'. Nếu project em khác path, đổi ở đây.
    final candidates = ['users', 'app_users', 'profiles'];

    for (final path in candidates) {
      final snap = await _r(path).get();
      final v = snap.value;
      if (v is Map) {
        return v.keys.map((k) => k.toString()).where((x) => x.isNotEmpty).toList();
      }
    }
    return <String>[];
  }

  Future<void> pushToAllUsers({
    required String title,
    required String body,
    required String type,
    String? refId,
  }) async {
    final uids = await _getAllUserUids();
    if (uids.isEmpty) return;

    // Loop gửi từng user (đủ ổn cho đồ án, số user ít)
    for (final uid in uids) {
      await push(uid: uid, title: title, body: body, type: type, refId: refId);
    }
  }
}
