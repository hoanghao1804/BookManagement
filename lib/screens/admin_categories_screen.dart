// Folder: lib/screens
// File path: lib/screens/admin_categories_screen.dart
// File name: admin_categories_screen.dart
// Class: AdminCategoriesScreen
// Mô tả: Admin quản lý thể loại: thêm/sửa/xoá (UI đơn giản, pastel).

import 'package:flutter/material.dart';
import '../models/category.dart';
import '../services/category_repository.dart';

class AdminCategoriesScreen extends StatelessWidget {
  const AdminCategoriesScreen({super.key});

  // Pastel đồng bộ
  static const _bg = Color(0xFFF6F8FF);
  static const _stroke = Color(0xFFE6EAF2);
  static const _blue1 = Color(0xFF6EA8FF);
  static const _danger = Color(0xFFE74C3C);

  InputDecoration _dec(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _stroke),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: _blue1.withOpacity(.85), width: 1.2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = CategoryRepository();

    Future<void> upsertDialog({Category? editing}) async {
      final ctrl = TextEditingController(text: editing?.name ?? "");

      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: _bg,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
            editing == null ? "Thêm thể loại" : "Sửa thể loại",
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
          content: TextField(
            controller: ctrl,
            decoration: _dec("Tên thể loại"),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => Navigator.pop(ctx, true),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text("Huỷ"),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _blue1,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text("Lưu", style: TextStyle(fontWeight: FontWeight.w900)),
            ),
          ],
        ),
      );

      if (ok == true) {
        final name = ctrl.text.trim();
        if (name.isEmpty) return;

        if (editing == null) {
          await repo.add(name);
        } else {
          await repo.update(Category(id: editing.id, name: name));
        }
      }
    }

    Future<void> confirmDelete(Category c) async {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: _bg,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text("Xoá thể loại?", style: TextStyle(fontWeight: FontWeight.w900)),
          content: Text("Xoá \"${c.name}\" nha?"),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text("Huỷ"),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _danger,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text("Xoá", style: TextStyle(fontWeight: FontWeight.w900)),
            ),
          ],
        ),
      );

      if (ok == true) {
        await repo.remove(c.id);
      }
    }

    return StreamBuilder<List<Category>>(
      stream: repo.watchCategories(),
      builder: (context, snap) {
        final cats = snap.data ?? const <Category>[];

        return Scaffold(
          backgroundColor: _bg,

          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: _blue1,
            foregroundColor: Colors.white,
            onPressed: () => upsertDialog(),
            icon: const Icon(Icons.add_rounded),
            label: const Text("Thêm", style: TextStyle(fontWeight: FontWeight.w900)),
          ),

          body: Padding(
            padding: const EdgeInsets.all(16),
            child: cats.isEmpty
                ? Center(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: _stroke),
                      ),
                      child: const Text(
                        "Chưa có thể loại. Bấm Thêm để tạo.",
                        style: TextStyle(fontWeight: FontWeight.w800, color: Colors.black54),
                      ),
                    ),
                  )
                : ListView.separated(
                    itemCount: cats.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final c = cats[i];
                      return Card(
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: const BorderSide(color: _stroke),
                        ),
                        child: ListTile(
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: _blue1.withOpacity(.12),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: _stroke),
                            ),
                            child: const Icon(Icons.category_rounded, color: _blue1),
                          ),
                          title: Text(
                            c.name,
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                          // ✅ bỏ subtitle ID luôn
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: "Sửa",
                                icon: const Icon(Icons.edit_rounded),
                                color: _blue1,
                                onPressed: () => upsertDialog(editing: c),
                              ),
                              IconButton(
                                tooltip: "Xoá",
                                icon: const Icon(Icons.delete_outline_rounded),
                                color: _danger,
                                onPressed: () => confirmDelete(c),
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
}
