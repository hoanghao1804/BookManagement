// Folder: lib/models
// File path: lib/models/cart_item.dart
// File name: cart_item.dart
// Class: CartItem
// Label: M-CartItem
// Mô tả: Item trong giỏ (/carts/{uid}/{bookId}).

class CartItem {
  final String bookId;
  final int qty;
  final String addedAt;

  const CartItem({required this.bookId, required this.qty, required this.addedAt});

  factory CartItem.fromMap(String bookId, Map<dynamic, dynamic> map) {
    return CartItem(
      bookId: bookId,
      qty: int.tryParse((map['qty'] ?? 1).toString()) ?? 1,
      addedAt: (map['addedAt'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toMap() => {
        'qty': qty,
        'addedAt': addedAt,
      };
}
