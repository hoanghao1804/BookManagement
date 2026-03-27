// Folder: lib/services
// File path: lib/services/category_repository.dart
// File name: category_repository.dart
// Class: CategoryRepository
// Label: S-CategoryRepo
// Mô tả: CRUD thể loại ở /categories.

import 'package:firebase_database/firebase_database.dart';
import '../models/category.dart';

class CategoryRepository {
  final _db = FirebaseDatabase.instance;

  Stream<List<Category>> watchCategories() {
    return _db.ref('categories').onValue.map((event) {
      final data = event.snapshot.value;
      if (data is! Map) return <Category>[];
      final out = <Category>[];
      data.forEach((k, v) {
        if (v is Map) out.add(Category.fromMap(k.toString(), v));
      });
      out.sort((a, b) => a.name.compareTo(b.name));
      return out;
    });
  }

  Future<void> add(String name) async {
    final ref = _db.ref('categories').push();
    await ref.set({'name': name.trim()});
  }

  Future<void> update(Category c) async {
    await _db.ref('categories').child(c.id).update({'name': c.name.trim()});
  }

  Future<void> remove(String id) async {
    await _db.ref('categories').child(id).remove();
  }
}
