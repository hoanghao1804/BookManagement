// Folder: lib/models
// File path: lib/models/book.dart
// File name: book.dart

class Book {
  final String id;
  final String categoryId;
  final String title;
  final String author;
  final String publisher; // NEW
  final String description;
  final String imageUrl;
  final String pdfUrl;

  final bool isPaid;
  final int price; // VND

  final String createdAt;
  final String updatedAt;

  const Book({
    required this.id,
    required this.categoryId,
    required this.title,
    required this.author,
    required this.publisher,
    required this.description,
    required this.imageUrl,
    required this.pdfUrl,
    required this.isPaid,
    required this.price,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Book.fromMap(String id, Map<dynamic, dynamic> map) {
    return Book(
      id: id,
      categoryId: (map['categoryId'] ?? '').toString(),
      title: (map['title'] ?? '').toString(),
      author: (map['author'] ?? '').toString(),
      publisher: (map['publisher'] ?? '').toString(),
      description: (map['description'] ?? '').toString(),
      imageUrl: (map['imageUrl'] ?? '').toString(),
      pdfUrl: (map['pdfUrl'] ?? '').toString(),
      isPaid: map['isPaid'] == true || map['isPaid'] == 1 || map['isPaid'] == "1",
      price: int.tryParse((map['price'] ?? 0).toString()) ?? 0,
      createdAt: (map['createdAt'] ?? '').toString(),
      updatedAt: (map['updatedAt'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toMap() => {
        'categoryId': categoryId,
        'title': title,
        'author': author,
        'publisher': publisher,
        'description': description,
        'imageUrl': imageUrl,
        'pdfUrl': pdfUrl,
        'isPaid': isPaid,
        'price': price,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };
  
}
