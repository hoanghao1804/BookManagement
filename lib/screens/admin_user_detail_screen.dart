import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';

import '../models/app_user.dart';
import '../services/book_repository.dart';

class AdminUserDetailScreen extends StatefulWidget {
  final AppUser user;
  final bool isAdmin;

  const AdminUserDetailScreen({
    super.key,
    required this.user,
    required this.isAdmin,
  });

  @override
  State<AdminUserDetailScreen> createState() => _AdminUserDetailScreenState();
}

class _AdminUserDetailScreenState extends State<AdminUserDetailScreen> {
  final _repo = BookRepository();

  // ✅ Ảnh em gửi RTDB có node "books_public" -> dùng node này để lấy tên sách
  static const String _booksNode = "books_public";

  // cache để tránh fetch lại liên tục
  String _titlesKey = "";
  Future<Map<String, String>>? _titlesFuture;

  // Pastel đồng bộ
  static const _bg = Color(0xFFF6F8FF);
  static const _stroke = Color(0xFFE6EAF2);
  static const _blue1 = Color(0xFF6EA8FF);
  static const _danger = Color(0xFFE74C3C);

  Widget _chip({
    required IconData icon,
    required String text,
    Color? fg,
    Color? bg,
  }) {
    final fgColor = fg ?? _blue1;
    final bgColor = bg ?? _blue1.withOpacity(.12);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _stroke),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: fgColor),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              color: fgColor,
            ),
          ),
        ],
      ),
    );
  }

  String _makeKey(Set<String> ids) {
    final list = ids.toList()..sort();
    return list.join("|");
  }

  String _extractTitle(dynamic value, String fallbackId) {
    // RTDB trả về dynamic: có thể là Map, String, null...
    if (value == null) return fallbackId;

    if (value is String) {
      final s = value.trim();
      return s.isEmpty ? fallbackId : s;
    }

    if (value is Map) {
      dynamic pick(dynamic v) => v;

      // phổ biến: title / name / bookName
      final t = pick(value['title']) ??
          pick(value['name']) ??
          pick(value['bookName']) ??
          pick(value['tenSach']) ??
          pick(value['book_title']);

      if (t != null) {
        final s = t.toString().trim();
        return s.isEmpty ? fallbackId : s;
      }

      // đôi khi data nằm trong "info" hoặc "data"
      final info = value['info'] ?? value['data'];
      if (info is Map) {
        final t2 = info['title'] ?? info['name'] ?? info['bookName'];
        if (t2 != null) {
          final s = t2.toString().trim();
          return s.isEmpty ? fallbackId : s;
        }
      }
    }

    return fallbackId;
  }

  /// ✅ RTDB: fetch map bookId -> title từ node books_public/<bookId>
  Future<Map<String, String>> _fetchBookTitlesRtdb(Set<String> ids) async {
    if (ids.isEmpty) return {};

    final ref = FirebaseDatabase.instance.ref(_booksNode);
    final list = ids.toList()..sort();

    // Thường user mua không nhiều, đọc từng cuốn là ổn.
    // (Nếu em mua 500 cuốn thì… thôi cũng chịu 😭)
    final futures = list.map((id) async {
      final snap = await ref.child(id).get();
      if (!snap.exists) return MapEntry(id, id);
      return MapEntry(id, _extractTitle(snap.value, id));
    }).toList();

    final entries = await Future.wait(futures);
    return Map<String, String>.fromEntries(entries);
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final isAdmin = widget.isAdmin;

    final displayName = user.displayName.trim().isEmpty
        ? user.email.split("@").first
        : user.displayName;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        elevation: 0,
        title: const Text(
          "Chi tiết người dùng",
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        backgroundColor: _blue1,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<Set<String>>(
        // em đang có stream này sẵn
        stream: _repo.watchPurchases(user.uid),
        builder: (context, snap) {
          final purchased = snap.data ?? <String>{};
          final count = purchased.length;

          // ✅ cache theo set id
          final key = _makeKey(purchased);
          if (_titlesKey != key) {
            _titlesKey = key;
            _titlesFuture = _fetchBookTitlesRtdb(purchased);
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Header card
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: const BorderSide(color: _stroke),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: _blue1.withOpacity(.14),
                        child: const Icon(Icons.person_outline, color: _blue1),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              user.email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.black54,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _chip(
                                  icon: isAdmin
                                      ? Icons.verified_rounded
                                      : Icons.person_outline,
                                  text: isAdmin ? "Admin" : "User",
                                  fg: isAdmin
                                      ? const Color(0xFF2E7D32)
                                      : _blue1,
                                  bg: isAdmin
                                      ? const Color(0xFFE8F5E9)
                                      : _blue1.withOpacity(.12),
                                ),
                                _chip(
                                  icon: Icons.fingerprint_rounded,
                                  text: user.uid,
                                  fg: Colors.black54,
                                  bg: const Color(0xFFF2F4F8),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Purchases stats
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: const BorderSide(color: _stroke),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: _blue1.withOpacity(.12),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: _stroke),
                        ),
                        child: const Icon(
                          Icons.menu_book_rounded,
                          color: _blue1,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              "Số sách đã mua",
                              style: TextStyle(
                                color: Colors.black54,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              "$count cuốn",
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 18,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // ✅ Hiện tên sách thay vì ID
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: const BorderSide(color: _stroke),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Danh sách sách đã mua",
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 10),

                      if (count == 0)
                        const Text(
                          "Chưa mua cuốn nào.",
                          style: TextStyle(color: Colors.black54),
                        )
                      else
                        FutureBuilder<Map<String, String>>(
                          future: _titlesFuture,
                          builder: (context, titleSnap) {
                            if (titleSnap.connectionState ==
                                ConnectionState.waiting) {
                              return const Row(
                                children: [
                                  SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                  SizedBox(width: 10),
                                  Text(
                                    "Đang tải tên sách...",
                                    style: TextStyle(color: Colors.black54),
                                  ),
                                ],
                              );
                            }

                            if (titleSnap.hasError) {
                              return Text(
                                "Lỗi tải tên sách (RTDB): ${titleSnap.error}",
                                style: const TextStyle(
                                  color: _danger,
                                  fontWeight: FontWeight.w800,
                                ),
                              );
                            }

                            final titles = titleSnap.data ?? {};
                            final ids = purchased.toList()
                              ..sort((a, b) {
                                final ta = (titles[a] ?? a).toLowerCase();
                                final tb = (titles[b] ?? b).toLowerCase();
                                return ta.compareTo(tb);
                              });

                            return Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: ids.map((id) {
                                final title = titles[id] ?? id;
                                final short = title.length > 18
                                    ? "${title.substring(0, 18)}..."
                                    : title;

                                return Tooltip(
                                  message: "$title\nID: $id",
                                  child: _chip(
                                    icon: Icons.bookmark_added_outlined,
                                    text: short,
                                    fg: Colors.black54,
                                    bg: const Color(0xFFF2F4F8),
                                  ),
                                );
                              }).toList(),
                            );
                          },
                        ),

                      const SizedBox(height: 6),
                    ],
                  ),
                ),
              ),

              // ✅ FIX: em bị typo trong file cũ: if (snap.hasError) .[  -> phải là ...[
              if (snap.hasError) ...[
                const SizedBox(height: 12),
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: const BorderSide(color: _stroke),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Icon(Icons.error_outline, color: _danger),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            "Lỗi tải dữ liệu mua hàng. Check RTDB rules/node.",
                            style: TextStyle(
                              color: _danger,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
