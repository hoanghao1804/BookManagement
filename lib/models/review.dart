class Review {
  final String id;
  final String bookId;
  final String uid;
  final String name;
  final int stars;
  final String comment;
  final String createdAt;

  const Review({
    required this.id,
    required this.bookId,
    required this.uid,
    required this.name,
    required this.stars,
    required this.comment,
    required this.createdAt,
  });

  factory Review.fromMap(String id, String bookId, Map<dynamic, dynamic> map) {
    return Review(
      id: id,
      bookId: bookId,
      uid: (map['uid'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      stars: int.tryParse((map['stars'] ?? 0).toString()) ?? 0,
      comment: (map['comment'] ?? '').toString(),
      createdAt: (map['createdAt'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toMap() => {
        'uid': uid,
        'name': name,
        'stars': stars,
        'comment': comment,
        'createdAt': createdAt,
      };
}
