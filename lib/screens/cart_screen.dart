import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import 'book_detail_screen.dart';
import '../models/book.dart';
import '../models/cart_item.dart';
import '../services/book_repository.dart';
import 'checkout_screen.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  // ===== Pastel palette (đồng bộ mấy màn trước) =====
  static const _bg = Color(0xFFF6F8FF);
  static const _stroke = Color(0xFFE6EAF2);
  static const _blue1 = Color(0xFF6EA8FF);
  static const _blue2 = Color(0xFFBFD9FF);
  static const _danger = Color(0xFFE74C3C);

  // ✅ NEW: selection state
  final Set<String> _selectedIds = <String>{};
  bool _selectionInitialized = false;

  Widget _cover(String imageUrl) {
    final r = BorderRadius.circular(14);
    final safe = imageUrl.trim();

    if (safe.isEmpty) {
      return ClipRRect(
        borderRadius: r,
        child: Container(
          color: Colors.black12,
          child: const Center(child: Icon(Icons.menu_book_outlined)),
        ),
      );
    }

    if (safe.startsWith('data:image')) {
      try {
        final bytes = base64Decode(safe.split(',').last);
        return ClipRRect(
          borderRadius: r,
          child: Image.memory(bytes, fit: BoxFit.cover, filterQuality: FilterQuality.high),
        );
      } catch (_) {
        return ClipRRect(
          borderRadius: r,
          child: Container(
            color: Colors.black12,
            child: const Center(child: Icon(Icons.broken_image_outlined)),
          ),
        );
      }
    }

    return ClipRRect(
      borderRadius: r,
      child: Image.network(
        safe,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, __, ___) => Container(
          color: Colors.black12,
          child: const Center(child: Icon(Icons.broken_image_outlined)),
        ),
      ),
    );
  }

  Widget _pill({
    required String text,
    IconData? icon,
    required Color bg,
    required Color fg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _stroke),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: 6),
          ],
          Text(text, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: fg)),
        ],
      ),
    );
  }

  Widget _qtyButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _stroke),
        ),
        child: Icon(icon, size: 18, color: Colors.black87),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return const Scaffold(
        body: SafeArea(child: Center(child: Text("Chưa đăng nhập."))),
      );
    }

    final repo = BookRepository();
    final money = NumberFormat.decimalPattern('vi_VN');

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        elevation: 0,
        foregroundColor: Colors.white,
        title: const Text("Giỏ hàng", style: TextStyle(fontWeight: FontWeight.w900)),
        backgroundColor: _blue1,
        flexibleSpace: const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [_blue1, _blue2],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: StreamBuilder<List<Book>>(
          stream: repo.watchBooks(),
          builder: (context, snapBooks) {
            final books = snapBooks.data ?? const <Book>[];
            final bookMap = {for (final b in books) b.id: b};

            return StreamBuilder<Map<String, CartItem>>(
              stream: repo.watchCart(uid),
              builder: (context, snapCart) {
                final cart = snapCart.data ?? const <String, CartItem>{};

                final lines = <({Book b, CartItem it})>[];
                cart.forEach((bookId, it) {
                  final b = bookMap[bookId];
                  if (b == null) return;
                  lines.add((b: b, it: it));
                });

                // ✅ giữ selection đúng với items hiện tại
                final currentIds = lines.map((e) => e.b.id).toSet();
                _selectedIds.removeWhere((id) => !currentIds.contains(id));

                if (!_selectionInitialized && lines.isNotEmpty) {
                  _selectedIds.addAll(currentIds); // default chọn tất cả lần đầu
                  _selectionInitialized = true;
                }

                // tính tổng theo selection
                int totalSelected = 0;
                for (final row in lines) {
                  if (!_selectedIds.contains(row.b.id)) continue;
                  final b = row.b;
                  final it = row.it;
                  final price = b.isPaid ? b.price : 0;
                  final qty = b.isPaid ? 1 : it.qty;
                  totalSelected += price * qty;
                }

                final allSelected = lines.isNotEmpty && _selectedIds.length == currentIds.length;

                if (lines.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Card(
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: const BorderSide(color: _stroke),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 62,
                                height: 62,
                                decoration: BoxDecoration(
                                  color: _blue1.withOpacity(.14),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: _stroke),
                                ),
                                child: const Icon(Icons.shopping_cart_outlined, size: 34, color: _blue1),
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                "Giỏ hàng trống.",
                                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                "Hãy thêm sách vào giỏ để mua nhé!",
                                style: TextStyle(color: Colors.black54),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }

                return Stack(
                  children: [
                    ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 140),
                      itemCount: lines.length + 1,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        // ✅ Header chọn tất cả
                        if (i == 0) {
                          return Card(
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                              side: const BorderSide(color: _stroke),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  Checkbox(
                                    value: allSelected,
                                    onChanged: (v) {
                                      setState(() {
                                        if (v == true) {
                                          _selectedIds.addAll(currentIds);
                                        } else {
                                          _selectedIds.clear();
                                        }
                                      });
                                    },
                                  ),
                                  const Expanded(
                                    child: Text(
                                      "Chọn tất cả",
                                      style: TextStyle(fontWeight: FontWeight.w900),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () => setState(() => _selectedIds.clear()),
                                    child: const Text("Bỏ chọn"),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        final row = lines[i - 1];
                        final b = row.b;
                        final it = row.it;

                        final selected = _selectedIds.contains(b.id);
                        final price = b.isPaid ? b.price : 0;
                        final qty = b.isPaid ? 1 : it.qty;

                        return Card(
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                            side: const BorderSide(color: _stroke),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // ✅ Checkbox
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Checkbox(
                                    value: selected,
                                    onChanged: (v) {
                                      setState(() {
                                        if (v == true) {
                                          _selectedIds.add(b.id);
                                        } else {
                                          _selectedIds.remove(b.id);
                                        }
                                      });
                                    },
                                  ),
                                ),

                                SizedBox(
                                  width: 62,
                                  height: 88,
                                  child: InkWell(
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(builder: (_) => BookDetailScreen(book: b)),
                                      );
                                    },
                                    child: _cover(b.imageUrl),
                                  ),
                                ),
                                const SizedBox(width: 12),

                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      InkWell(
                                        onTap: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(builder: (_) => BookDetailScreen(book: b)),
                                          );
                                        },
                                        child: Text(
                                          b.title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          _pill(
                                            text: b.isPaid ? "${money.format(price)}đ" : "Free",
                                            icon: Icons.sell_outlined,
                                            bg: _blue1.withOpacity(.12),
                                            fg: _blue1,
                                          ),
                                          _pill(
                                            text: "x$qty",
                                            icon: Icons.confirmation_number_outlined,
                                            bg: Colors.white,
                                            fg: Colors.black87,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),

                                      Row(
                                        children: [
                                          if (!b.isPaid) ...[
                                            _qtyButton(
                                              icon: Icons.remove,
                                              onTap: () {
                                                final next = it.qty - 1;
                                                if (next <= 0) {
                                                  repo.removeCartItem(uid: uid, bookId: b.id);
                                                  setState(() => _selectedIds.remove(b.id));
                                                } else {
                                                  repo.updateCartQty(uid: uid, bookId: b.id, qty: next);
                                                }
                                              },
                                            ),
                                            const SizedBox(width: 10),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius: BorderRadius.circular(12),
                                                border: Border.all(color: _stroke),
                                              ),
                                              child: Text(
                                                "${it.qty}",
                                                style: const TextStyle(fontWeight: FontWeight.w900),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            _qtyButton(
                                              icon: Icons.add,
                                              onTap: () => repo.updateCartQty(
                                                uid: uid,
                                                bookId: b.id,
                                                qty: it.qty + 1,
                                              ),
                                            ),
                                          ] else ...[
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                              decoration: BoxDecoration(
                                                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                                borderRadius: BorderRadius.circular(12),
                                                border: Border.all(color: _stroke),
                                              ),
                                              child: const Text(
                                                "Sách trả phí",
                                                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                ),

                                const SizedBox(width: 10),

                                InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () {
                                    repo.removeCartItem(uid: uid, bookId: b.id);
                                    setState(() => _selectedIds.remove(b.id));
                                  },
                                  child: Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: _danger.withOpacity(.10),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: _stroke),
                                    ),
                                    child: const Icon(Icons.delete_outline, color: _danger),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),

                    // Bottom bar theo selection
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 14,
                      child: Card(
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: const BorderSide(color: _stroke),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      "Đã chọn: ${_selectedIds.length}/${lines.length}",
                                      style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w700),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      "${money.format(totalSelected)}đ",
                                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
                                    ),
                                  ],
                                ),
                              ),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: _blue1,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                                ),
                                onPressed: _selectedIds.isEmpty
                                    ? null
                                    : () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => CheckoutScreen(
                                              total: totalSelected,
                                              selectedBookIds: _selectedIds.toList(),
                                            ),
                                          ),
                                        );
                                      },
                                child: const Text("Thanh toán", style: TextStyle(fontWeight: FontWeight.w900)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}
