
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import '../models/book.dart';
import '../models/category.dart';
import '../models/user_book.dart';
import '../services/book_repository.dart';
import '../services/category_repository.dart';
import 'book_detail_screen.dart';
import '../widgets/bell_badge_button.dart';


class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _bookRepo = BookRepository();
  final _catRepo = CategoryRepository();
  final _money = NumberFormat.decimalPattern('vi_VN');

  // ====== UI pastel palette (nhạt hơn) ======
  static const _bg = Color(0xFFF6F8FF);

  static const _blue1 = Color(0xFF6EA8FF); // primary nhạt
  static const _blue2 = Color(0xFFBFD9FF); // gradient nhạt

  static const _stroke = Color(0xFFE6EAF2);
  static const _chipFill = Colors.white;

  static const _mintSel = Color(0xFFDFF6F2);
  static const _mintSel2 = Color(0xFFBDEEE7);

  // ====== Filters ======
  String _q = "";
  String _status = "all";
  bool _favOnly = false;

  // chọn danh mục
  String _categoryId = "all";

  // sort giá (chọn bằng bottom sheet)
  String _priceSort = "none";
  final _priceSortItems = const <String, String>{
    "none": "Giá: --",
    "asc": "Giá: thấp → cao",
    "desc": "Giá: cao → thấp",
  };

  final _statusItems = const <String, String>{
    "all": "Tất cả",
    "reading": "Đang đọc",
    "done": "Đã đọc",
    "will_buy": "Sẽ mua",
    "purchased": "Đã mua",
  };

  // ====== Helpers ======
  Widget _coverSmall(String imageUrl) {
    final r = BorderRadius.circular(14);

    if (imageUrl.trim().isEmpty) {
      return ClipRRect(
        borderRadius: r,
        child: Container(
          color: Colors.black12,
          child: const Center(child: Icon(Icons.image)),
        ),
      );
    }

    if (imageUrl.startsWith("data:image")) {
      final base64Str = imageUrl.split(',').last;
      final bytes = base64Decode(base64Str);
      return ClipRRect(
        borderRadius: r,
        child: Image.memory(
          bytes,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
        ),
      );
    }

    return ClipRRect(
      borderRadius: r,
      child: Image.network(
        imageUrl,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, __, ___) => Container(
          color: Colors.black12,
          child: const Center(child: Icon(Icons.broken_image)),
        ),
      ),
    );
  }

  DateTime _tryParseDate(String s) {
    try {
      return DateTime.parse(s);
    } catch (_) {
      return DateTime.fromMillisecondsSinceEpoch(0);
    }
  }

  double _priceOf(Book b) {
    if (!b.isPaid) return 0;
    return b.price.toDouble();
  }

  IconData _iconForCategoryName(String name) {
    final n = name.toLowerCase();
    if (n.contains('tiểu thuyết')) return Icons.menu_book_outlined;
    if (n.contains('văn học')) return Icons.auto_stories_outlined;
    if (n.contains('kinh') || n.contains('tài chính')) return Icons.savings_outlined;
    if (n.contains('thiếu nhi')) return Icons.child_care_outlined;
    if (n.contains('kỹ năng')) return Icons.psychology_outlined;
    if (n.contains('lịch sử')) return Icons.account_balance_outlined;
    if (n.contains('khoa học')) return Icons.science_outlined;
    return Icons.category_outlined;
  }

  // ====== Top UI widgets ======
  Widget _searchBar() {
    return TextField(
      onChanged: (v) => setState(() => _q = v),
      decoration: InputDecoration(
        hintText: "Tìm kiếm sách, tác giả...",
        prefixIcon: const Icon(Icons.search),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: _stroke),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: _blue1.withOpacity(.70), width: 1.2),
        ),
      ),
    );
  }

  Widget _filterChipsBar() {
    return Row(
      children: [
        Expanded(
          child: _chipButton(
            icon: Icons.calendar_today_outlined,
            label: _statusItems[_status] ?? "Tất cả",
            onTap: _pickStatusSheet, // ✅ bấm -> list dọc
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _chipButton(
            icon: Icons.sell_outlined,
            label: _priceSortItems[_priceSort] ?? "Giá: --",
            onTap: _pickPriceSortSheet, // ✅ bấm -> list dọc
          ),
        ),
        const SizedBox(width: 10),
        _chipIconToggle(
          iconOn: Icons.favorite,
          iconOff: Icons.favorite_border,
          isOn: _favOnly,
          onTap: () => setState(() => _favOnly = !_favOnly),
        ),
      ],
    );
  }

  Widget _chipButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: _chipFill,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _stroke),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: Colors.black87),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.expand_more, size: 18, color: Colors.black54), // nhỏ xíu cho biết có dropdown
          ],
        ),
      ),
    );
  }

  Widget _chipIconToggle({
    required IconData iconOn,
    required IconData iconOff,
    required bool isOn,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        height: 44,
        width: 54,
        decoration: BoxDecoration(
          color: _chipFill,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _stroke),
        ),
        child: Icon(
          isOn ? iconOn : iconOff,
          size: 20,
          color: isOn ? Colors.red : Colors.black87,
        ),
      ),
    );
  }

  // ====== Bottom sheets chọn filter ======
  void _pickStatusSheet() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) {
        return SafeArea(
          child: ListView(
            children: _statusItems.entries.map((e) {
              final selected = e.key == _status;
              return ListTile(
                title: Text(e.value, style: const TextStyle(fontWeight: FontWeight.w600)),
                trailing: selected ? const Icon(Icons.check) : null,
                onTap: () {
                  setState(() => _status = e.key);
                  Navigator.pop(context);
                },
              );
            }).toList(),
          ),
        );
      },
    );
  }

  void _pickPriceSortSheet() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) {
        return SafeArea(
          child: ListView(
            children: _priceSortItems.entries.map((e) {
              final selected = e.key == _priceSort;
              return ListTile(
                title: Text(e.value, style: const TextStyle(fontWeight: FontWeight.w600)),
                trailing: selected ? const Icon(Icons.check) : null,
                onTap: () {
                  setState(() => _priceSort = e.key);
                  Navigator.pop(context);
                },
              );
            }).toList(),
          ),
        );
      },
    );
  }

  // ====== Sections ======
  Widget _sectionHeader(String title, {VoidCallback? onMore}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
          ),
          if (onMore != null)
            TextButton(onPressed: onMore, child: const Text("Xem all")),
        ],
      ),
    );
  }

  Widget _bannerFeatured(List<Book> featured) {
    if (featured.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 150,
      child: PageView.builder(
        itemCount: featured.length,
        controller: PageController(viewportFraction: 0.92),
        itemBuilder: (context, i) {
          final b = featured[i];
          return Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Card(
              elevation: 0,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: const BorderSide(color: _stroke),
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [_blue1, _blue2],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    top: 18,
                    right: 140,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Sách Mới\nNổi Bật",
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 18,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.28),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            b.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        )
                      ],
                    ),
                  ),
                  Positioned(
                    right: 14,
                    top: 14,
                    bottom: 14,
                    width: 110,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: _coverSmall(b.imageUrl),
                    ),
                  ),
                  Positioned.fill(
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => BookDetailScreen(book: b)),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _categoryRow(List<Category> cats) {
    final allCats = <Category>[
      const Category(id: "all", name: "Tất cả"),
      ...cats,
    ];

    return SizedBox(
      height: 88,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: allCats.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          final c = allCats[i];
          final selected = c.id == _categoryId;

          return InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => setState(() => _categoryId = c.id),
            child: Container(
              width: 74,
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: selected ? _mintSel : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _stroke),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: selected ? _mintSel2 : const Color(0xFFF0F2F7),
                    child: Icon(
                      _iconForCategoryName(c.name),
                      size: 18,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    c.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                      color: selected ? Colors.black : Colors.black54,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ====== Main build ======
  @override
  Widget build(BuildContext context) {
    final u = FirebaseAuth.instance.currentUser;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        centerTitle: true,
        elevation: 0,
        backgroundColor: _blue1,
        foregroundColor: Colors.white,
        title: const Text(
          "Trang chủ",
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          // thêm chuông thông báo
          const BellBadgeButton(),
        ],
      ),
      body: SafeArea(
        child: u == null
            ? const Center(child: Text("Bạn chưa đăng nhập."))
            : StreamBuilder<List<Category>>(
                stream: _catRepo.watchCategories(),
                builder: (context, snapCat) {
                  final cats = snapCat.data ?? const <Category>[];

                  return StreamBuilder<List<Book>>(
                    stream: _bookRepo.watchBooks(),
                    builder: (context, snapBooks) {
                      final books = snapBooks.data ?? const <Book>[];

                      return StreamBuilder<Map<String, UserBook>>(
                        stream: _bookRepo.watchUserBooks(u.uid),
                        builder: (context, snapUb) {
                          final ubMap = snapUb.data ?? const <String, UserBook>{};

                          return StreamBuilder<Set<String>>(
                            stream: _bookRepo.watchPurchases(u.uid),
                            builder: (context, snapPurch) {
                              final purchased = snapPurch.data ?? <String>{};

                              // lọc + sort
                              List<Book> filtered = books.toList();

                              // lọc theo danh mục
                              if (_categoryId != "all") {
                                filtered =
                                    filtered.where((b) => b.categoryId == _categoryId).toList();
                              }

                              // search
                              if (_q.trim().isNotEmpty) {
                                final qq = _q.toLowerCase();
                                filtered = filtered.where((b) {
                                  return b.title.toLowerCase().contains(qq) ||
                                      b.author.toLowerCase().contains(qq);
                                }).toList();
                              }

                              // fav
                              if (_favOnly) {
                                filtered = filtered.where((b) {
                                  final ub = ubMap[b.id];
                                  return (ub?.favorite == true);
                                }).toList();
                              }

                              // status
                              if (_status != "all") {
                                filtered = filtered.where((b) {
                                  final ub = ubMap[b.id];
                                  final st = (ub?.status ?? "").toString();
                                  return st == _status;
                                }).toList();
                              }

                              // sort theo giá
                              if (_priceSort != "none") {
                                filtered.sort((a, b) {
                                  final pa = _priceOf(a);
                                  final pb = _priceOf(b);
                                  final cmp = (_priceSort == "asc")
                                      ? pa.compareTo(pb)
                                      : pb.compareTo(pa);
                                  if (cmp != 0) return cmp;
                                  return a.title
                                      .toLowerCase()
                                      .compareTo(b.title.toLowerCase());
                                });
                              }

                              // featured: newest
                              final featured = books.toList()
                                ..sort((a, b) => _tryParseDate(b.createdAt)
                                    .compareTo(_tryParseDate(a.createdAt)));
                              final featuredTop = featured.take(5).toList();

                              return Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  children: [
                                    _searchBar(),
                                    const SizedBox(height: 10),
                                    _filterChipsBar(),
                                    const SizedBox(height: 12),

                                    Expanded(
                                      child: CustomScrollView(
                                        slivers: [
                                          SliverToBoxAdapter(
                                              child: _bannerFeatured(featuredTop)),
                                          const SliverToBoxAdapter(
                                              child: SizedBox(height: 14)),

                                          SliverToBoxAdapter(
                                              child: _sectionHeader("Danh mục")),
                                          SliverToBoxAdapter(
                                              child: _categoryRow(cats)),
                                          const SliverToBoxAdapter(
                                              child: SizedBox(height: 14)),

                                          SliverToBoxAdapter(
                                            child: _sectionHeader("Thịnh hành",
                                                onMore: () {}),
                                          ),

                                          SliverPadding(
                                            padding: const EdgeInsets.only(
                                                top: 2, bottom: 10),
                                            sliver: filtered.isEmpty
                                                ? const SliverToBoxAdapter(
                                                    child: Padding(
                                                      padding:
                                                          EdgeInsets.only(top: 24),
                                                      child: Center(
                                                          child: Text(
                                                              "Chưa có sách nào.")),
                                                    ),
                                                  )
                                                : SliverGrid(
                                                    gridDelegate:
                                                        const SliverGridDelegateWithFixedCrossAxisCount(
                                                      crossAxisCount: 2,
                                                      mainAxisSpacing: 12,
                                                      crossAxisSpacing: 12,
                                                      childAspectRatio: 0.62,
                                                    ),
                                                    delegate:
                                                        SliverChildBuilderDelegate(
                                                      (context, i) {
                                                        final b = filtered[i];
                                                        final ub = ubMap[b.id];
                                                        final isFav =
                                                            ub?.favorite == true;

                                                        final priceText = b.isPaid
                                                            ? "₫${_money.format(b.price)}"
                                                            : "Free";
                                                        final hasBought = !b.isPaid ||
                                                            purchased.contains(b.id);

                                                        return InkWell(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                  18),
                                                          onTap: () {
                                                            Navigator.push(
                                                              context,
                                                              MaterialPageRoute(
                                                                  builder: (_) =>
                                                                      BookDetailScreen(
                                                                          book: b)),
                                                            );
                                                          },
                                                          child: Card(
                                                            elevation: 0,
                                                            shape:
                                                                RoundedRectangleBorder(
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(18),
                                                              side: const BorderSide(
                                                                  color: _stroke),
                                                            ),
                                                            clipBehavior:
                                                                Clip.antiAlias,
                                                            child: Column(
                                                              crossAxisAlignment:
                                                                  CrossAxisAlignment
                                                                      .start,
                                                              children: [
                                                                Expanded(
                                                                  child: Stack(
                                                                    children: [
                                                                      Positioned.fill(
                                                                          child: _coverSmall(
                                                                              b.imageUrl)),
                                                                      Positioned(
                                                                        top: 8,
                                                                        right: 8,
                                                                        child: Icon(
                                                                          isFav
                                                                              ? Icons
                                                                                  .favorite
                                                                              : Icons
                                                                                  .favorite_border,
                                                                          color: isFav
                                                                              ? Colors
                                                                                  .red
                                                                              : Colors
                                                                                  .white,
                                                                        ),
                                                                      ),
                                                                      Positioned(
                                                                        left: 8,
                                                                        bottom: 8,
                                                                        child: Container(
                                                                          padding: const EdgeInsets
                                                                              .symmetric(
                                                                              horizontal:
                                                                                  10,
                                                                              vertical:
                                                                                  6),
                                                                          decoration:
                                                                              BoxDecoration(
                                                                            color: Colors
                                                                                .black
                                                                                .withOpacity(
                                                                                    .55),
                                                                            borderRadius:
                                                                                BorderRadius
                                                                                    .circular(
                                                                                        999),
                                                                          ),
                                                                          child: Text(
                                                                            priceText,
                                                                            style:
                                                                                const TextStyle(
                                                                              color: Colors
                                                                                  .white,
                                                                              fontWeight:
                                                                                  FontWeight
                                                                                      .w700,
                                                                              fontSize:
                                                                                  12,
                                                                            ),
                                                                          ),
                                                                        ),
                                                                      ),
                                                                    ],
                                                                  ),
                                                                ),
                                                                Padding(
                                                                  padding:
                                                                      const EdgeInsets
                                                                          .all(10),
                                                                  child: Column(
                                                                    crossAxisAlignment:
                                                                        CrossAxisAlignment
                                                                            .start,
                                                                    children: [
                                                                      Text(
                                                                        b.title,
                                                                        maxLines: 1,
                                                                        overflow:
                                                                            TextOverflow
                                                                                .ellipsis,
                                                                        style: const TextStyle(
                                                                            fontWeight:
                                                                                FontWeight
                                                                                    .w800),
                                                                      ),
                                                                      const SizedBox(
                                                                          height: 4),
                                                                      Text(
                                                                        b.author,
                                                                        maxLines: 1,
                                                                        overflow:
                                                                            TextOverflow
                                                                                .ellipsis,
                                                                        style: const TextStyle(
                                                                            color: Colors
                                                                                .black54),
                                                                      ),
                                                                      const SizedBox(
                                                                          height: 10),
                                                                      Row(
                                                                        children: [
                                                                          Expanded(
                                                                            child: hasBought
                                                                                ? FilledButton
                                                                                    .tonalIcon(
                                                                                    onPressed:
                                                                                        () {
                                                                                      Navigator
                                                                                          .push(
                                                                                        context,
                                                                                        MaterialPageRoute(
                                                                                            builder:
                                                                                                (_) =>
                                                                                                    BookDetailScreen(book: b)),
                                                                                      );
                                                                                    },
                                                                                    icon:
                                                                                        const Icon(Icons.menu_book),
                                                                                    label:
                                                                                        const Text("Đọc"),
                                                                                  )
                                                                                : FilledButton
                                                                                    .tonalIcon(
                                                                                    onPressed:
                                                                                        () async {
                                                                                      await _bookRepo.addToCart(
                                                                                          uid:
                                                                                              u.uid,
                                                                                          bookId:
                                                                                              b.id);
                                                                                      if (!mounted)
                                                                                        return;
                                                                                      ScaffoldMessenger.of(context)
                                                                                          .showSnackBar(
                                                                                        const SnackBar(
                                                                                            content: Text(
                                                                                                "Đã thêm vào giỏ hàng.")),
                                                                                      );
                                                                                    },
                                                                                    icon:
                                                                                        const Icon(Icons.add_shopping_cart),
                                                                                    label:
                                                                                        const Text("Giỏ"),
                                                                                  ),
                                                                          ),
                                                                        ],
                                                                      ),
                                                                    ],
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        );
                                                      },
                                                      childCount: filtered.length,
                                                    ),
                                                  ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          );
                        },
                      );
                    },
                  );
                },
              ),
      ),
    );
  }
}
