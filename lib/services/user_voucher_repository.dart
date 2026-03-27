import 'package:firebase_database/firebase_database.dart';

class UserVoucherRepository {
  DatabaseReference _r(String path) => FirebaseDatabase.instance.ref(path);

  Stream<Set<String>> watchSavedCodes(String uid) {
    return _r('user_saved_vouchers/$uid').onValue.map((e) {
      final v = e.snapshot.value;
      if (v is! Map) return <String>{};
      return v.keys.map((k) => k.toString().toUpperCase()).toSet();
    }).asBroadcastStream();
  }

  Future<void> save({required String uid, required String code}) async {
    final c = code.trim().toUpperCase();
    if (c.isEmpty) return;
    await _r('user_saved_vouchers/$uid/$c').set({
      'savedAt': DateTime.now().toIso8601String(),
    });
  }

  Future<void> unsave({required String uid, required String code}) async {
    final c = code.trim().toUpperCase();
    if (c.isEmpty) return;
    await _r('user_saved_vouchers/$uid/$c').remove();
  }
}
