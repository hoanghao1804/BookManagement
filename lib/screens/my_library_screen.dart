import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/book.dart';
import '../services/book_repository.dart';
import 'book_detail_screen.dart';

class MyLibraryScreen extends StatefulWidget {
  const MyLibraryScreen({super.key});

  @override
  State<MyLibraryScreen> createState() => _MyLibraryScreenState();
}

class _MyLibraryScreenState extends State<MyLibraryScreen> {
  final _repo = BookRepository();

  String _q = "";
  _SortMode _sort = _SortMode.titleAZ;
  bool _onlyReadable = false;

  // ===== Pastel palette (đồng bộ với màn kia) =====
  static const _bg = Color(0xFFF6F8FF);
  static const _stroke = Color(0xFFE6EAF2);

  static const _blue1 = Color(0xFF6EA8FF); // primary nhạt
  static const _blue2 = Color(0xFFBFD9FF); // nhạt hơn để làm gradient

  Widget _cover(BuildContext context, String imageUrl) {
    final safe = imageUrl.trim();

    if (safe.isEmpty) {
      return Container(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: const Center(child: Icon(Icons.menu_book_outlined, size: 28)),
      );
    }

    if (safe.startsWith('data:image')) {
      try {
        final bytes = base64Decode(safe.split(',').last);
        return Image.memory(bytes, fit: BoxFit.cover, filterQuality: FilterQuality.high);
      } catch (_) {
        return Container(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: const Center(child: Icon(Icons.broken_image_outlined)),
        );
      }
    }

    return Image.network(
      safe,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.high,
      errorBuilder: (_, __, ___) => Container(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: const Center(child: Icon(Icons.broken_image_outlined)),
      ),
    );
  }

  void _openSortSheet() {
    final items = const <_SortMode, String>{
      _SortMode.titleAZ: "Tên A → Z",
      _SortMode.titleZA: "Tên Z → A",
    };

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) {
        return SafeArea(
          child: ListView(
            children: items.entries.map((e) {
              final selected = e.key == _sort;
              return ListTile(
                leading: const Icon(Icons.sort),
                title: Text(e.value, style: const TextStyle(fontWeight: FontWeight.w700)),
                trailing: selected ? const Icon(Icons.check) : null,
                onTap: () {
                  setState(() => _sort = e.key);
                  Navigator.pop(context);
                },
              );
            }).toList(),
          ),
        );
      },
    );
  }

  void _openFilterSheet() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) {
        return SafeArea(
          child: StatefulBuilder(
            builder: (ctx, setLocal) {
              return ListView(
                children: [
                  const ListTile(
                    title: Text("Bộ lọc", style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                    subtitle: Text("Chọn lọc sách. 🙂"),
                  ),
                  SwitchListTile(
                    value: _onlyReadable,
                    onChanged: (v) {
                      setLocal(() => _onlyReadable = v);
                      setState(() => _onlyReadable = v);
                    },
                    title: const Text("Chỉ hiện sách có thể đọc"),
                    subtitle: const Text("Tức là có file PDF/đường dẫn đọc."),
                    secondary: const Icon(Icons.menu_book_outlined),
                  ),
                  const SizedBox(height: 8),
                ],
              );
            },
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) {
      return const Scaffold(
        body: SafeArea(child: Center(child: Text("Chưa đăng nhập."))),
      );
    }

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        elevation: 0,
        foregroundColor: Colors.white,
        title: const Text("Kho sách", style: TextStyle(fontWeight: FontWeight.w900)),
        actions: [
          IconButton(
            tooltip: "Sắp xếp",
            onPressed: _openSortSheet,
            icon: const Icon(Icons.sort_rounded),
          ),
          IconButton(
            tooltip: "Lọc",
            onPressed: _openFilterSheet,
            icon: const Icon(Icons.tune_rounded),
          ),
        ],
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
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(68),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: _SearchBar(
              primary: _blue1,
              onChanged: (v) => setState(() => _q = v),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: StreamBuilder<Set<String>>(
          stream: _repo.watchPurchases(u.uid),
          builder: (context, snapPurch) {
            final purchased = snapPurch.data ?? <String>{};

            return StreamBuilder<List<Book>>(
              stream: _repo.watchBooks(),
              builder: (context, snapBooks) {
                final books = snapBooks.data ?? const <Book>[];

                // Kho: chỉ hiển thị sách paid đã mua
                List<Book> mine = books.where((b) {
                  if (b.isPaid != true) return false;
                  return purchased.contains(b.id);
                }).toList();

                // Search
                if (_q.trim().isNotEmpty) {
                  final qq = _q.toLowerCase();
                  mine = mine.where((b) {
                    return b.title.toLowerCase().contains(qq) ||
                        b.author.toLowerCase().contains(qq);
                  }).toList();
                }

                // Filter: only readable
                if (_onlyReadable) {
                  mine = mine.where((b) => b.pdfUrl.trim().isNotEmpty).toList();
                }

                // Sort
                mine.sort((a, b) {
                  switch (_sort) {
                    case _SortMode.titleAZ:
                      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
                    case _SortMode.titleZA:
                      return b.title.toLowerCase().compareTo(a.title.toLowerCase());
                  }
                });

                return AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: mine.isEmpty
                      ? _EmptyState(
                          key: const ValueKey("empty"),
                          title: _q.trim().isEmpty && !_onlyReadable
                              ? "Bạn chưa mua sách nào."
                              : "Không thấy sách phù hợp.",
                          subtitle: _q.trim().isEmpty && !_onlyReadable
                              ? "Mua xong thì nó mới chịu hiện ở đây."
                              : "Thử đổi từ khoá hoặc tắt bớt bộ lọc.",
                          primary: _blue1,
                        )
                      : ListView.separated(
                          key: const ValueKey("list"),
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                          itemCount: mine.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (_, i) {
                            final b = mine[i];
                            final readable = b.pdfUrl.trim().isNotEmpty;

                            return _BookTile(
                              book: b,
                              readable: readable,
                              primary: _blue1,
                              coverBuilder: () => _cover(context, b.imageUrl),
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => BookDetailScreen(book: b)),
                                );
                              },
                            );
                          },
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

enum _SortMode { titleAZ, titleZA }

class _SearchBar extends StatelessWidget {
  final ValueChanged<String> onChanged;
  final Color primary;

  const _SearchBar({required this.onChanged, required this.primary});

  @override
  Widget build(BuildContext context) {
    return TextField(
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: "Tìm kiếm sách, tác giả...",
        prefixIcon: const Icon(Icons.search),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: _MyLibraryScreenState._stroke),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: primary.withOpacity(.75), width: 1.2),
        ),
      ),
    );
  }
}

class _BookTile extends StatelessWidget {
  final Book book;
  final bool readable;
  final Color primary;
  final Widget Function() coverBuilder;
  final VoidCallback onTap;

  const _BookTile({
    required this.book,
    required this.readable,
    required this.primary,
    required this.coverBuilder,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: _MyLibraryScreenState._stroke),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 62,
                  height: 88,
                  child: coverBuilder(),
                ),
              ),
              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      book.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      book.author.isEmpty ? "Đang cập nhật..." : book.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _ChipBadge(
                          text: "Đã mua",
                          icon: Icons.verified_outlined,
                          bg: primary.withOpacity(.14),
                          fg: primary,
                        ),
                        _ChipBadge(
                          text: readable ? "Có thể đọc" : "Chưa có file",
                          icon: readable ? Icons.menu_book_outlined : Icons.warning_amber_rounded,
                          bg: readable
                              ? scheme.surfaceContainerHighest
                              : scheme.error.withOpacity(.12),
                          fg: readable ? scheme.onSurface : scheme.error,
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 10),

              Container(
                decoration: BoxDecoration(
                  color: primary.withOpacity(.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: IconButton(
                  tooltip: "Đọc",
                  onPressed: onTap,
                  icon: Icon(Icons.chrome_reader_mode_outlined, color: primary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChipBadge extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color bg;
  final Color fg;

  const _ChipBadge({
    required this.text,
    required this.icon,
    required this.bg,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: bg,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(fontWeight: FontWeight.w800, color: fg, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color primary;

  const _EmptyState({
    super.key,
    required this.title,
    required this.subtitle,
    required this.primary,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: _MyLibraryScreenState._stroke),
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
                    color: primary.withOpacity(.14),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(Icons.library_books_outlined, size: 34, color: primary),
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
