// Folder: lib/screens
// File path: lib/screens/admin_orders_screen.dart
// File name: admin_orders_screen.dart
// Class: AdminOrdersScreen
// Mô tả: Admin quản lý đơn: xem (UI đơn giản, pastel).

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/order.dart';
import '../services/book_repository.dart';
import 'order_detail_screen.dart';

class AdminOrdersScreen extends StatelessWidget {
  const AdminOrdersScreen({super.key});

  // Pastel đồng bộ
  static const _bg = Color(0xFFF6F8FF);
  static const _stroke = Color(0xFFE6EAF2);
  static const _blue1 = Color(0xFF6EA8FF);
  static const _danger = Color(0xFFE74C3C);

  @override
  Widget build(BuildContext context) {
    final repo = BookRepository();
    final money = NumberFormat.decimalPattern('vi_VN');

    return Container(
      color: _bg,
      child: StreamBuilder<List<Order>>(
        stream: repo.watchOrdersAll(),
        builder: (context, snap) {
          final orders = snap.data ?? const <Order>[];

          if (orders.isEmpty) {
            return Center(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: _stroke),
                ),
                child: const Text(
                  "Chưa có đơn nào.",
                  style: TextStyle(fontWeight: FontWeight.w800, color: Colors.black54),
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: orders.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final o = orders[i];
              final shortId = o.id.length > 6 ? o.id.substring(0, 6) : o.id;

              return Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: const BorderSide(color: _stroke),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => OrderDetailScreen(order: o)),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: _blue1.withOpacity(.12),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: _stroke),
                          ),
                          child: Icon(_statusIcon(o.status), color: _blue1),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      "Đơn #$shortId",
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  _statusChip(o.status),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                o.userEmail,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.black54,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                "Tổng: ${money.format(o.total)}đ",
                                style: const TextStyle(fontWeight: FontWeight.w900),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.chevron_right_rounded, color: Colors.black38),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  static IconData _statusIcon(String status) {
    switch (status) {
      case "paid":
        return Icons.verified_rounded;
      case "pending":
        return Icons.hourglass_bottom_rounded;
      case "cancel":
      case "canceled":
        return Icons.cancel_rounded;
      default:
        return Icons.receipt_long_rounded;
    }
  }

  static Widget _statusChip(String status) {
    Color fg;
    Color bg;

    switch (status) {
      case "paid":
        fg = const Color(0xFF2E7D32);
        bg = const Color(0xFFE8F5E9);
        break;
      case "pending":
        fg = const Color(0xFF8A6A00);
        bg = const Color(0xFFFFF3CC);
        break;
      case "cancel":
      case "canceled":
        fg = _danger;
        bg = _danger.withOpacity(.10);
        break;
      default:
        fg = Colors.black54;
        bg = const Color(0xFFF2F4F8);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _stroke),
      ),
      child: Text(
        status,
        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: fg),
      ),
    );
  }
}
