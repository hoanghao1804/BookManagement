class BookComment {
  final String id;
  final String bookId;
  final String uid;
  final String name;
  final String body;
  final String? parentId; // null = root
  final int createdAt; // millisSinceEpoch
  final bool deleted;

  const BookComment({
    required this.id,
    required this.bookId,
    required this.uid,
    required this.name,
    required this.body,
    required this.parentId,
    required this.createdAt,
    required this.deleted,
  });

  factory BookComment.fromMap(String id, String bookId, Map<dynamic, dynamic> m) {
    return BookComment(
      id: id,
      bookId: bookId,
      uid: (m['uid'] ?? '').toString(),
      name: (m['name'] ?? 'Ẩn danh').toString(),
      body: (m['body'] ?? '').toString(),
      parentId: m['parentId'] == null ? null : m['parentId'].toString(),
      createdAt: _asInt(m['createdAt']) ?? 0,
      deleted: (m['deleted'] == true),
    );
  }

  Map<String, dynamic> toMap() => {
        'uid': uid,
        'name': name,
        'body': body,
        'parentId': parentId,
        'createdAt': createdAt,
        'deleted': deleted,
      };

  static int? _asInt(dynamic v) {
    if (v is int) return v;
    if (v is double) return v.toInt();
    return int.tryParse(v.toString());
  }
}
