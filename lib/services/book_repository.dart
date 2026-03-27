// Folder: lib/services
// File: book_repository.dart
// Mô tả: RTDB repository (books, categories, user_books, carts, orders, purchases, reviews).
//
// Lưu ý: App bạn dùng Realtime Database (FirebaseDatabase), KHÔNG phải Firestore.

import 'package:firebase_database/firebase_database.dart';
import 'package:uuid/uuid.dart';

import '../models/book.dart';
import '../models/cart_item.dart';
import '../models/category.dart';
import '../models/order.dart';
import '../models/review.dart';
import '../models/user_book.dart';

class BookRepository {
  final FirebaseDatabase _db = FirebaseDatabase.instance;
  final _uuid = const Uuid();

  DatabaseReference _r(String path) => _db.ref(path);

  // =========================
  // Categories
  // =========================
  Stream<List<Category>> watchCategories() {
    return _r('categories').onValue.map((e) {
      final v = e.snapshot.value;
      if (v is! Map) return <Category>[];
      return v.entries.map((en) {
        final id = en.key.toString();
        final map = Map<dynamic, dynamic>.from(en.value as Map);
        return Category.fromMap(id, map);
      }).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }).asBroadcastStream();
  }

  Future<void> upsertCategory(Category c) async {
    await _r('categories/${c.id}').set(c.toMap());
  }

  Future<void> deleteCategory(String id) async {
    await _r('categories/$id').remove();
  }

  // =========================
  // Books (public)
  // =========================
  Stream<List<Book>> watchBooks() {
    return _r('books_public').onValue.map((e) {
      final v = e.snapshot.value;
      if (v is! Map) return <Book>[];
      return v.entries.map((en) {
        final id = en.key.toString();
        final map = Map<dynamic, dynamic>.from(en.value as Map);
        return Book.fromMap(id, map);
      }).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }).asBroadcastStream();
  }

  // Alias (nếu screen bạn lỡ gọi watchBooksPublic)
  Stream<List<Book>> watchBooksPublic() => watchBooks();

  Future<void> upsertBook(Book b) async {
    await _r('books_public/${b.id}').set(b.toMap());
  }

  // Backwards-compatible aliases used by screens
  Future<void> addBook(Book b) async => upsertBook(b);
  Future<void> updateBook(Book b) async => upsertBook(b);

  Future<void> deleteBook(String id) async {
    await _r('books_public/$id').remove();
  }

  Future<List<Book>> getBooksOnceByIds(Iterable<String> ids) async {
    final snap = await _r('books_public').get();
    if (!snap.exists) return <Book>[];
    final v = snap.value;
    if (v is! Map) return <Book>[];
    final map = Map<dynamic, dynamic>.from(v);
    final out = <Book>[];
    for (final id in ids) {
      if (map.containsKey(id)) {
        final m = Map<dynamic, dynamic>.from(map[id] as Map);
        out.add(Book.fromMap(id.toString(), m));
      }
    }
    return out;
  }

  // =========================
  // User Books (status + favorite)
  // =========================
  Stream<Map<String, UserBook>> watchUserBooks(String uid) {
    return _r('user_books/$uid').onValue.map((e) {
      final v = e.snapshot.value;
      if (v is! Map) return <String, UserBook>{};
      final out = <String, UserBook>{};
      for (final en in v.entries) {
        final bookId = en.key.toString();
        final map = Map<dynamic, dynamic>.from(en.value as Map);
        out[bookId] = UserBook.fromMap(bookId, map);
      }
      return out;
    }).asBroadcastStream();
  }

  // Alias (nếu screen bạn đang dùng Map raw)
  Stream<Map<String, dynamic>> watchUserBooksMap(String uid) {
    return _r('user_books/$uid').onValue.map((e) {
      final v = e.snapshot.value;
      if (v is! Map) return <String, dynamic>{};
      return Map<String, dynamic>.fromEntries(
        v.entries.map((en) => MapEntry(en.key.toString(), en.value)),
      );
    }).asBroadcastStream();
  }

  Future<void> setStatus({
    required String uid,
    required String bookId,
    required String status,
  }) async {
    final now = DateTime.now().toIso8601String();
    await _r('user_books/$uid/$bookId').update({
      'status': status,
      'updatedAt': now,
    });
  }

  Future<void> toggleFavorite({
    required String uid,
    required String bookId,
  }) async {
    final ref = _r('user_books/$uid/$bookId');
    final snap = await ref.get();
    final v = snap.value;
    bool cur = false;
    if (v is Map) {
      cur = (v['favorite'] == true) || (v['favorite'] == 1) || (v['favorite'] == "1");
    }
    final now = DateTime.now().toIso8601String();
    await ref.update({
      'favorite': !cur,
      'updatedAt': now,
    });
  }

  // =========================
  // Cart
  // =========================
  Stream<Map<String, CartItem>> watchCart(String uid) {
    return _r('carts/$uid').onValue.map((e) {
      final v = e.snapshot.value;
      if (v is! Map) return <String, CartItem>{};
      final out = <String, CartItem>{};
      for (final en in v.entries) {
        final id = en.key.toString(); // bookId
        final map = Map<dynamic, dynamic>.from(en.value as Map);
        out[id] = CartItem.fromMap(id, map);
      }
      return out;
    }).asBroadcastStream();
  }

  Future<List<CartItem>> getCartOnce(String uid) async {
    final snap = await _r('carts/$uid').get();
    if (!snap.exists) return <CartItem>[];
    final v = snap.value;
    if (v is! Map) return <CartItem>[];
    return v.entries.map((en) {
      final id = en.key.toString();
      final map = Map<dynamic, dynamic>.from(en.value as Map);
      return CartItem.fromMap(id, map);
    }).toList();
  }

  // hỗ trợ cả bookId và book (cho khỏi gạch đỏ)
    Future<void> addToCart({
      required String uid,
      String? bookId,
      Book? book,
      int qty = 1,
    }) async {
      final id = bookId ?? book?.id;
      if (id == null || id.isEmpty) return;

      final now = DateTime.now().toIso8601String();
      final ref = _r('carts/$uid/$id');

      // ✅ Sách mất phí: mua 1 lần, không cộng số lượng
      if (book?.isPaid == true) {
        await ref.set({
          'qty': 1,
          'addedAt': now,
        });
        return;
      }

      // Free (hoặc không truyền book): vẫn cho cộng qty như cũ
      final snap = await ref.get();
      int currentQty = 0;
      if (snap.value is Map) {
        final map = Map<dynamic, dynamic>.from(snap.value as Map);
        currentQty = int.tryParse((map['qty'] ?? 0).toString()) ?? 0;
      }

      await ref.set({
        'qty': currentQty + qty,
        'addedAt': now,
      });
   }


  Future<void> removeCartItem({required String uid, required String bookId}) async {
    await _r('carts/$uid/$bookId').remove();
  }

  Future<void> updateCartQty({required String uid, required String bookId, required int qty}) async {
    final ref = _r('carts/$uid/$bookId');
    if (qty <= 0) {
      await ref.remove();
    } else {
      await ref.update({'qty': qty});
    }
  }

  Future<void> clearCart(String uid) async {
    await _r('carts/$uid').remove();
  }

  // =========================
  // Purchases
  // =========================
  Stream<Set<String>> watchPurchases(String uid) {
    return _r('purchases/$uid').onValue.map((e) {
      final v = e.snapshot.value;
      if (v is! Map) return <String>{};
      return v.keys.map((k) => k.toString()).toSet();
    }).asBroadcastStream();
  }

  // hỗ trợ cả bookId lẫn bookIds
  Future<void> grantPurchase({
    required String uid,
    String? bookId,
    Iterable<String>? bookIds,
  }) async {
    final ids = <String>{};
    if (bookId != null && bookId.isNotEmpty) ids.add(bookId);
    if (bookIds != null) ids.addAll(bookIds.where((x) => x.trim().isNotEmpty));
    if (ids.isEmpty) return;

    final now = DateTime.now().toIso8601String();
    final updates = <String, dynamic>{};
    for (final id in ids) {
      updates[id] = {'purchasedAt': now};
    }
    await _r('purchases/$uid').update(updates);
  }

  // =========================
  // Orders
  // =========================
  Stream<List<Order>> watchOrdersAll() {
    return _r('orders').onValue.map((e) {
      final v = e.snapshot.value;
      if (v is! Map) return <Order>[];
      return v.entries.map((en) {
        final id = en.key.toString();
        final map = Map<dynamic, dynamic>.from(en.value as Map);
        return Order.fromMap(id, map);
      }).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }).asBroadcastStream();
  }

  Stream<List<Order>> watchOrdersByUser(String uid) {
    return watchOrdersAll()
        .map((all) => all.where((o) => o.userId == uid).toList())
        .asBroadcastStream();
  }

  Future<void> createOrder(Order order) async {
    final id = order.id.isEmpty ? _uuid.v4() : order.id;
    await _r('orders/$id').set(order.toMap());
  }

  Future<void> updateOrderStatus({required String orderId, required String status}) async {
    await _r('orders/$orderId').update({'status': status});
  }

  Future<void> deleteOrder(String orderId) async {
    await _r('orders/$orderId').remove();
  }

  // =========================
  // Reviews
  // =========================
  Stream<List<Review>> watchReviews(String bookId) {
    return _r('reviews/$bookId').onValue.map((e) {
      final v = e.snapshot.value;
      if (v is! Map) return <Review>[];
      return v.entries.map((en) {
        final id = en.key.toString();
        final map = Map<dynamic, dynamic>.from(en.value as Map);
        return Review.fromMap(id, bookId, map);
      }).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }).asBroadcastStream();
  }

  Future<void> addReview({
    required String bookId,
    required String uid,
    required String name,
    required int stars,
    required String comment,
  }) async {
    final ref = _r('reviews/$bookId').push();
    final id = ref.key ?? _uuid.v4();
    final now = DateTime.now().toIso8601String();
    await _r('reviews/$bookId/$id').set(
      Review(
        id: id,
        bookId: bookId,
        uid: uid,
        name: name,
        stars: stars,
        comment: comment,
        createdAt: now,
      ).toMap(),
    );
  }

    Future<int> getTotalSpentByUserOnce(String uid) async {
    final snap = await _r('orders').get();
    final v = snap.value;
    if (v is! Map) return 0;

    int sum = 0;
    for (final en in v.entries) {
      final map = Map<dynamic, dynamic>.from(en.value as Map);
      if ((map['userId'] ?? '').toString() == uid) {
        final total = map['total'];
        if (total is int) sum += total;
        else sum += int.tryParse(total.toString()) ?? 0;
      }
    }
    return sum;
  }
}
