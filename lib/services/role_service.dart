// lib/services/role_service.dart
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

class RoleService {
  final _db = FirebaseDatabase.instance;

  Future<bool> isAdmin() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return false;

    // nếu chưa có admins node => set user đầu tiên làm admin
    final adminsSnap = await _db.ref('admins').get();
    if (!adminsSnap.exists) {
      await _db.ref('admins/${u.uid}').set(true);
      return true;
    }

    final snap = await _db.ref('admins/${u.uid}').get();
    return snap.exists && (snap.value == true || snap.value == 1 || snap.value == "1");
  }

  Stream<Set<String>> watchAdmins() {
    return _db.ref('admins').onValue.map((e) {
      if (e.snapshot.value is! Map) return <String>{};
      final map = Map<dynamic, dynamic>.from(e.snapshot.value as Map);
      return map.entries
          .where((x) => x.value == true || x.value == 1 || x.value == "1")
          .map((x) => x.key.toString())
          .toSet();
    });
  }

  Future<void> setAdmin({required String uid, required bool value}) async {
    final ref = _db.ref('admins/$uid');
    if (value) {
      await ref.set(true);
    } else {
      await ref.remove();
    }
  }
}
