// Folder: lib/models
// File path: lib/models/user_book.dart
// File name: user_book.dart
// Class: UserBook
// Label: M-UserBook
// Mô tả: Trạng thái + yêu thích của user cho từng book (/user_books/{uid}/{bookId}).

class UserBook {
  final String bookId;
  final String status; // planned | reading | done
  final bool favorite;
  final String updatedAt;

  const UserBook({
    required this.bookId,
    required this.status,
    required this.favorite,
    required this.updatedAt,
  });

  factory UserBook.fromMap(String bookId, Map<dynamic, dynamic> map) {
    return UserBook(
      bookId: bookId,
      status: (map['status'] ?? 'planned').toString(),
      favorite: map['favorite'] == true || map['favorite'] == 1 || map['favorite'] == "1",
      updatedAt: (map['updatedAt'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toMap() => {
        'status': status,
        'favorite': favorite,
        'updatedAt': updatedAt,
      };
}
