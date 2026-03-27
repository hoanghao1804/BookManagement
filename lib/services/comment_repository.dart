import 'package:firebase_database/firebase_database.dart';
import '../models/book_comment.dart';

class CommentRepository {
  DatabaseReference _r(String path) => FirebaseDatabase.instance.ref(path);

  Stream<List<BookComment>> watchByBook(String bookId) {
    return _r('comments/$bookId').onValue.map((e) {
      final v = e.snapshot.value;
      if (v is! Map) return <BookComment>[];

      final items = v.entries.map((en) {
        final id = en.key.toString();
        final map = Map<dynamic, dynamic>.from(en.value as Map);
        return BookComment.fromMap(id, bookId, map);
      }).toList();

      items.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      return items;
    }).asBroadcastStream();
  }

  Future<void> add({
    required String bookId,
    required String uid,
    required String name,
    required String body,
    String? parentId,
  }) async {
    final text = body.trim();
    if (text.isEmpty) return;

    final ref = _r('comments/$bookId').push();
    await ref.set({
      'uid': uid,
      'name': name.trim().isEmpty ? 'Ẩn danh' : name.trim(),
      'body': text,
      'parentId': parentId,
      'createdAt': DateTime.now().millisecondsSinceEpoch,
      'deleted': false,
    });
  }

  /// Soft delete để vẫn giữ cây replies (đỡ vỡ luồng)
  Future<void> softDelete({
    required String bookId,
    required String commentId,
  }) async {
    await _r('comments/$bookId/$commentId').update({
      'deleted': true,
      'body': 'Bình luận đã bị xoá.',
    });
  }
}
