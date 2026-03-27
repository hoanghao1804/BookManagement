import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';

import '../services/book_repository.dart';

class PurchasedBooksScreen extends StatefulWidget {
  final String uid;
  const PurchasedBooksScreen({super.key, required this.uid});

  @override
  State<PurchasedBooksScreen> createState() => _PurchasedBooksScreenState();
}

class _PurchasedBooksScreenState extends State<PurchasedBooksScreen> {
  final _repo = BookRepository();

  // RTDB node theo ảnh em gửi
  static const String _booksNode = "books_public";

  // pastel đồng bộ
  static const _bg = Color(0xFFF6F8FF);
  static const _stroke = Color(0xFFE6EAF2);
  static const _blue1 = Color(0xFF6EA8FF);

  final _searchCtrl = TextEditingController();
  String _key = "";
  Future<Map<String, Map<String, dynamic>>>? _futureBooks;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _makeKey(Set<String> ids) {
    final list = ids.toList()..sort();
    return list.join("|");
  }

  String _pickTitle(dynamic value, String fallback) {
    if (value is Map) {
      final t = value['title'] ?? value['name'] ?? value['bookName'] ?? value['tenSach'];
      if (t != null) {
        final s = t.toString().trim();
        if (s.isNotEmpty) return s;
      }
    }
    if (value is String) {
      final s = value.trim();
      if (s.isNotEmpty) return s;
    }
    return fallback;
  }

  String _pickAuthor(dynamic value) {
    if (value is Map) {
      final a = value['author'] ?? value['tacGia'] ?? value['writer'];
      if (a != null) return a.toString().trim();
    }
    return "";
  }

  String _pickCover(dynamic value) {
    if (value is Map) {
      final c = value['coverUrl'] ?? value['imageUrl'] ?? value['thumbnail'] ?? value['cover'];
      if (c != null) return c.toString().trim();
    }
    return "";
  }

  Future<Map<String, Map<String, dynamic>>> _fetchBooks(Set<String> ids) async {
    if (ids.isEmpty) return {};

    final ref = FirebaseDatabase.instance.ref(_booksNode);
    final list = ids.toList()..sort();

    final futures = list.map((id) async {
      final snap = await ref.child(id).get();
      if (!snap.exists) return MapEntry(id, <String, dynamic>{'id': id, 'title': id});

      final v = snap.value;
      final title = _pickTitle(v, id);
      final author = _pickAuthor(v);
      final cover = _pickCover(v);

      return MapEntry(id, <String, dynamic>{
        'id': id,
        'title': title,
        'author': author,
        'cover': cover,
      });
    }).toList();

    final entries = await Future.wait(futures);
    return Map<String, Map<String, dynamic>>.fromEntries(entries);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: _blue1,
        foregroundColor: Colors.white,
        title: const Text("Sách đã mua", style: TextStyle(fontWeight: FontWeight.w900)),
      ),
      body: SafeArea(
        child: StreamBuilder<Set<String>>(
          stream: _repo.watchPurchases(widget.uid),
          builder: (context, snap) {
            final purchased = snap.data ?? <String>{};

            // cache future theo list id
            final newKey = _makeKey(purchased);
            if (_key != newKey) {
              _key = newKey;
              _futureBooks = _fetchBooks(purchased);
            }

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: "Tìm theo tên sách...",
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: Colors.white,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: _stroke),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: _blue1.withOpacity(.9), width: 1.2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                if (purchased.isEmpty)
                  Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: const BorderSide(color: _stroke),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Icon(Icons.inbox_outlined),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              "Bạn chưa mua sách nào.",
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  FutureBuilder<Map<String, Map<String, dynamic>>>(
                    future: _futureBooks,
                    builder: (context, fsnap) {
                      if (fsnap.connectionState == ConnectionState.waiting) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 18),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }

                      final map = fsnap.data ?? {};
                      final q = _searchCtrl.text.trim().toLowerCase();

                      final list = map.values.toList()
                        ..sort((a, b) => (a['title'] ?? '').toString().compareTo((b['title'] ?? '').toString()));

                      final filtered = q.isEmpty
                          ? list
                          : list.where((e) => (e['title'] ?? '').toString().toLowerCase().contains(q)).toList();

                      return Column(
                        children: [
                          Row(
                            children: [
                              _pill(text: "${filtered.length} sách", icon: Icons.menu_book_outlined),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ...filtered.map((b) => _bookTile(b)).toList(),
                        ],
                      );
                    },
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _pill({required String text, required IconData icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: _blue1.withOpacity(.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _stroke),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: _blue1),
          const SizedBox(width: 6),
          Text(text, style: const TextStyle(fontWeight: FontWeight.w900, color: _blue1)),
        ],
      ),
    );
  }

  Widget _bookTile(Map<String, dynamic> b) {
    final title = (b['title'] ?? b['id']).toString();
    final author = (b['author'] ?? '').toString();
    final cover = (b['cover'] ?? '').toString();
    final id = (b['id'] ?? '').toString();

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: _stroke),
      ),
      child: ListTile(
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 46,
            height: 46,
            color: _blue1.withOpacity(.12),
            child: cover.isEmpty
                ? const Icon(Icons.book_outlined, color: _blue1)
                : Image.network(
                    cover,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Icon(Icons.book_outlined, color: _blue1),
                  ),
          ),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
        subtitle: Text(
          author.isNotEmpty ? author : "ID: $id",
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}
