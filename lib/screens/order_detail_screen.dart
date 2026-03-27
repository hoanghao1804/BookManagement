// Folder: lib/screens
// File path: lib/screens/order_detail_screen.dart
// File name: order_detail_screen.dart
// Class: OrderDetailScreen
// Label: UI-Order-Detail
// Mô tả: Admin xem/sửa/xoá đơn. (✅ Bổ sung hiển thị FULL ID + copy)

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:flutter/services.dart';

import '../models/order.dart';
import '../services/book_repository.dart';

class OrderDetailScreen extends StatefulWidget {
  final Order order;
  const OrderDetailScreen({super.key, required this.order});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  final repo = BookRepository();
  late String status;

  @override
  void initState() {
    super.initState();
    status = widget.order.status;
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Đã copy ID ✅")),
    );
  }

  @override
  Widget build(BuildContext context) {
    final money = NumberFormat.decimalPattern('vi_VN');
    final shortId = widget.order.id.length > 6 ? widget.order.id.substring(0, 6) : widget.order.id;

    return Scaffold(
      appBar: AppBar(title: Text("Đơn #$shortId")),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ✅ NEW: FULL Order ID + Copy
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.fingerprint, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                "Order ID",
                                style: TextStyle(fontWeight: FontWeight.w900),
                              ),
                              const SizedBox(height: 2),
                              SelectableText(
                                widget.order.id,
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: "Copy ID",
                          onPressed: () => _copy(widget.order.id),
                          icon: const Icon(Icons.copy),
                        ),
                      ],
                    ),

                    const Divider(height: 16),

                    Text("User: ${widget.order.userEmail}"),
                    const SizedBox(height: 6),
                    Text("SĐT: ${widget.order.phone}"),
                    const SizedBox(height: 6),
                    Text("Địa chỉ: ${widget.order.address}"),
                    const SizedBox(height: 6),
                    Text("Tổng: ${money.format(widget.order.total)}đ"),
                    const SizedBox(height: 6),
                    Text("Tạo lúc: ${widget.order.createdAt}"),

                    const SizedBox(height: 12),

                    DropdownButtonFormField<String>(
                      value: status,
                      decoration: const InputDecoration(labelText: "Trạng thái"),
                      items: const [
                        DropdownMenuItem(value: "pending", child: Text("pending")),
                        DropdownMenuItem(value: "paid", child: Text("paid")),
                        DropdownMenuItem(value: "cancelled", child: Text("cancelled")),
                        // Nếu em có dùng thêm status thì mở sẵn cho tiện
                        DropdownMenuItem(value: "done", child: Text("done")),
                      ],
                      onChanged: (v) => setState(() => status = v ?? status),
                    ),

                    const SizedBox(height: 10),

                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: () async {
                              await repo.updateOrderStatus(orderId: widget.order.id, status: status);
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text("Đã cập nhật trạng thái.")),
                              );
                            },
                            child: const Text("Lưu"),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () async {
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (_) => AlertDialog(
                                  title: const Text("Xoá đơn?"),
                                  content: const Text("Xoá là mất luôn nha."),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(context, false),
                                      child: const Text("Huỷ"),
                                    ),
                                    FilledButton(
                                      onPressed: () => Navigator.pop(context, true),
                                      child: const Text("Xoá"),
                                    ),
                                  ],
                                ),
                              );
                              if (ok == true) {
                                await repo.deleteOrder(widget.order.id);
                                if (!mounted) return;
                                Navigator.pop(context);
                              }
                            },
                            child: const Text("Xoá"),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            Expanded(
              child: ListView(
                children: widget.order.lines.map((l) {
                  return Card(
                    child: ListTile(
                      title: Text(l.title),
                      subtitle: Text("qty: ${l.qty} • ${money.format(l.price)}đ"),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
