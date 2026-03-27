// Folder: lib/screens
// File path: lib/screens/admin_books_screen.dart
// File name: admin_books_screen.dart
// Class: AdminBooksScreen
// Mô tả: Admin quản lý sách: list + thêm/sửa/xoá (UI đơn giản, pastel).

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/book.dart';
import '../services/book_repository.dart';
import 'admin_book_form_screen.dart';

class AdminBooksScreen extends StatelessWidget {
  const AdminBooksScreen({super.key});

  // Pastel đồng bộ
  static const _bg = Color(0xFFF6F8FF);
  static const _stroke = Color(0xFFE6EAF2);
  static const _blue1 = Color(0xFF6EA8FF);
  static const _danger = Color(0xFFE74C3C);

  @override
  Widget build(BuildContext context) {
    final repo = BookRepository();
    final money = NumberFormat.decimalPattern('vi_VN');

    return StreamBuilder<List<Book>>(
      stream: repo.watchBooks(),
      builder: (context, snap) {
        final books = snap.data ?? const <Book>[];

        return Scaffold(
          backgroundColor: _bg,

          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: _blue1,
            foregroundColor: Colors.white,
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AdminBookFormScreen()),
              );
            },
            icon: const Icon(Icons.add_rounded),
            label: const Text("Thêm", style: TextStyle(fontWeight: FontWeight.w900)),
          ),

          body: Padding(
            padding: const EdgeInsets.all(16),
            child: books.isEmpty
                ? Center(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: _stroke),
                      ),
                      child: const Text(
                        "Chưa có sách. Bấm Thêm để tạo.",
                        style: TextStyle(fontWeight: FontWeight.w800, color: Colors.black54),
                      ),
                    ),
                  )
                : ListView.separated(
                    itemCount: books.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final b = books[i];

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
                              // Cover nhỏ gọn (admin thôi mà)
                              Container(
                                width: 44,
                                height: 58,
                                decoration: BoxDecoration(
                                  color: _blue1.withOpacity(.10),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: _stroke),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: (b.imageUrl.trim().isEmpty)
                                      ? const Icon(Icons.menu_book_rounded, color: _blue1)
                                      : Image.network(
                                          b.imageUrl,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => const Icon(
                                            Icons.broken_image_outlined,
                                            color: Colors.black38,
                                          ),
                                        ),
                                ),
                              ),

                              const SizedBox(width: 12),

                              // Info
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      b.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      b.author.isEmpty ? "—" : b.author,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.black54,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      children: [
                                        _chip(
                                          icon: b.isPaid ? Icons.sell_outlined : Icons.verified_outlined,
                                          text: b.isPaid
                                              ? "${money.format(b.price)}đ"
                                              : "Free",
                                          fg: b.isPaid ? const Color(0xFF8A6A00) : const Color(0xFF2E7D32),
                                          bg: b.isPaid ? const Color(0xFFFFF3CC) : const Color(0xFFE8F5E9),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),

                              // Actions
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: "Sửa",
                                    icon: const Icon(Icons.edit_rounded),
                                    color: _blue1,
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => AdminBookFormScreen(editing: b),
                                        ),
                                      );
                                    },
                                  ),
                                  IconButton(
                                    tooltip: "Xoá",
                                    icon: const Icon(Icons.delete_outline_rounded),
                                    color: _danger,
                                    onPressed: () async {
                                      final ok = await showDialog<bool>(
                                        context: context,
                                        builder: (ctx) => AlertDialog(
                                          title: const Text("Xoá sách?"),
                                          content: Text("Xoá \"${b.title}\" nha?"),
                                          actions: [
                                            TextButton(
                                              onPressed: () => Navigator.pop(ctx, false),
                                              child: const Text("Huỷ"),
                                            ),
                                            FilledButton(
                                              style: FilledButton.styleFrom(backgroundColor: _danger),
                                              onPressed: () => Navigator.pop(ctx, true),
                                              child: const Text("Xoá"),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (ok == true) {
                                        await repo.deleteBook(b.id);
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        );
      },
    );
  }

  static Widget _chip({
    required IconData icon,
    required String text,
    required Color fg,
    required Color bg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _stroke),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: fg),
          ),
        ],
      ),
    );
  }
}
