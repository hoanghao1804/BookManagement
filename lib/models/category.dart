// Folder: lib/models
// File path: lib/models/category.dart
// File name: category.dart
// Class: Category
// Label: M-Category
// Mô tả: Thể loại sách (Admin quản lý).

class Category {
  final String id;
  final String name;

  const Category({required this.id, required this.name});

  factory Category.fromMap(String id, Map<dynamic, dynamic> map) {
    return Category(id: id, name: (map['name'] ?? '').toString());
  }

  Map<String, dynamic> toMap() => {'name': name};
}
