// Folder: lib/screens
// File path: lib/screens/user_orders_screen.dart
// File name: user_orders_screen.dart
// Class: UserOrdersScreen
// Label: UI-UserOrders
// Mô tả: User xem đơn hàng của mình.

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import '../models/order.dart';
import '../services/book_repository.dart';

class UserOrdersScreen extends StatelessWidget {
  const UserOrdersScreen({super.key});

  // ===== Pastel palette (đồng bộ app) =====
  static const _bg = Color(0xFFF6F8FF);
  static const _stroke = Color(0xFFE6EAF2);
  static const _blue1 = Color(0xFF6EA8FF);
  static const _blue2 = Color(0xFFBFD9FF);

  Color _statusColor(String s) {
    final t = s.toLowerCase().trim();
    if (t.contains('paid') || t.contains('done') || t.contains('success')) {
      return const Color(0xFF2E7D32);
    }
    if (t.contains('cancel') || t.contains('fail')) {
      return const Color(0xFFC62828);
    }
    if (t.contains('ship') || t.contains('deliver')) {
      return const Color(0xFF1565C0);
    }
    return _blue1; // pending / unknown
  }

  Widget _statusPill(String status) {
    final c = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: c.withOpacity(.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _stroke),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontWeight: FontWeight.w900,
          fontSize: 12,
          color: c,
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: _blue1.withOpacity(.12),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _stroke),
              ),
              child: const Icon(Icons.receipt_long_outlined, size: 34, color: _blue1),
            ),
            const SizedBox(height: 12),
            const Text(
              "Chưa có đơn nào",
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
            ),
            const SizedBox(height: 6),
            const Text(
              "Mua gì đó đi cho app có dữ liệu sống 🤝",
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black54, fontWeight: FontWeight.w600),
            ),
          ],
        ),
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
        title: const Text("Đơn hàng của tôi", style: TextStyle(fontWeight: FontWeight.w900)),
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
        child: StreamBuilder<List<Order>>(
          stream: repo.watchOrdersByUser(uid),
          builder: (context, snap) {
            final orders = snap.data ?? const <Order>[];

            if (orders.isEmpty) return _emptyState();

            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: orders.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) {
                final o = orders[i];

                return Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: const BorderSide(color: _stroke),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () {
                      // Nếu sau này có OrderDetailScreen thì push ở đây.
                      // Navigator.push(...);
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  "Đơn #${o.id.substring(0, 6)}",
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              _statusPill(o.status),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: _blue1.withOpacity(.12),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: _stroke),
                                ),
                                child: const Icon(Icons.payments_outlined, color: _blue1),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      "Tổng tiền",
                                      style: TextStyle(
                                        color: Colors.black54,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      "${money.format(o.total)}đ",
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  const Text(
                                    "Ngày",
                                    style: TextStyle(
                                      color: Colors.black54,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    o.createdAt,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
