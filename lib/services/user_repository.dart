import 'package:firebase_database/firebase_database.dart';
import '../models/app_user.dart';

class UserRepository {
  final _db = FirebaseDatabase.instance;

  Stream<List<AppUser>> watchUsers() {
    return _db.ref('users').onValue.map((event) {
      final v = event.snapshot.value;
      if (v == null || v is! Map) return <AppUser>[];

      final map = Map<dynamic, dynamic>.from(v);
      return map.entries.map((e) {
        final uid = e.key.toString();
        final data = Map<dynamic, dynamic>.from(e.value as Map);
        return AppUser.fromMap(uid, data);
      }).toList();
    });
  }

  Stream<AppUser?> watchUser(String uid) {
    return _db.ref('users/$uid').onValue.map((event) {
      final v = event.snapshot.value;
      if (v == null || v is! Map) return null;
      return AppUser.fromMap(uid, Map<dynamic, dynamic>.from(v));
    });
  }

  Future<void> upsert(AppUser user) async {
    await _db.ref('users/${user.uid}').set(user.toMap());
  }

  Future<void> deleteUser(String uid) async {
    await _db.ref('users/$uid').remove();
    await _db.ref('admins/$uid').remove();
  }

    Future<void> upsertUser({
    required String uid,
    required String email,
    required String displayName,
    String? photoUrl,
  }) async {
    // cố giữ createdAt nếu user đã tồn tại
    String createdAt = DateTime.now().toIso8601String();

    final snap = await _db.ref('users/$uid').get();
    final v = snap.value;
    if (v is Map && v['createdAt'] != null) {
      createdAt = v['createdAt'].toString();
    }

    final user = AppUser(
      uid: uid,
      email: email,
      displayName: displayName,
      createdAt: createdAt,
      avatarUrl: photoUrl,
    );

    await upsert(user);
  }

  // ✅ NEW: cho Admin Dashboard
  Future<int> countUsers() async {
    final snap = await _db.ref('users').get();
    final v = snap.value;
    if (v is Map) return Map<dynamic, dynamic>.from(v).length;
    return 0;
  }
}
