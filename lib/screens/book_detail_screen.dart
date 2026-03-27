// lib/screens/book_detail_screen.dart
// Mô tả: Chi tiết sách + trạng thái + yêu thích + giỏ hàng + đánh giá (UI pastel đồng bộ)

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/book.dart';
import '../models/review.dart';
import '../models/user_book.dart';
import '../services/book_repository.dart';
import '../widgets/review_comment_section.dart';

class BookDetailScreen extends StatefulWidget {
  final Book book;
  const BookDetailScreen({super.key, required this.book});

  @override
  State<BookDetailScreen> createState() => _BookDetailScreenState();
}

class _BookDetailScreenState extends State<BookDetailScreen> {
  final _repo = BookRepository();
  final _money = NumberFormat.decimalPattern('vi_VN');

  // ===== Pastel palette (đồng bộ app) =====
  static const _bg = Color(0xFFF6F8FF);
  static const _stroke = Color(0xFFE6EAF2);
  static const _blue1 = Color(0xFF6EA8FF);
  static const _blue2 = Color(0xFFBFD9FF);
  static const _danger = Color(0xFFE74C3C);

  Future<void> _openPdf(String url) async {
    if (url.trim().isEmpty) return;
    final uri = Uri.parse(url.trim());
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Không mở được link PDF.")),
      );
    }
  }

  // ✅ BỎ "planned_buy" & "planned" (dự định mua/đọc)
  // Paid: will_buy / purchased
  // Free: reading / done
  String _normalizeStatus(String? raw, {required bool isPaid}) {
    final paidSet = {'will_buy', 'purchased'};
    final freeSet = {'reading', 'done'};

    if (isPaid) {
      if (raw == null || raw.isEmpty) return 'will_buy';
      if (paidSet.contains(raw)) return raw;

      if (raw == 'planned_buy' || raw == 'planned') return 'will_buy';
      if (raw == 'done') return 'purchased';
      if (raw == 'reading') return 'will_buy';

      return 'will_buy';
    } else {
      if (raw == null || raw.isEmpty) return 'reading';
      if (freeSet.contains(raw)) return raw;

      if (raw == 'planned') return 'reading';
      if (raw == 'purchased') return 'done';
      if (raw == 'planned_buy') return 'reading';
      if (raw == 'will_buy') return 'reading';

      return 'reading';
    }
  }

  String _statusLabel(String v, {required bool isPaid}) {
    if (isPaid) {
      switch (v) {
        case 'will_buy':
          return 'Sẽ mua';
        case 'purchased':
          return 'Đã mua';
      }
    } else {
      switch (v) {
        case 'reading':
          return 'Đang đọc';
        case 'done':
          return 'Đã đọc';
      }
    }
    return v;
  }

  IconData _statusIcon(String v, {required bool isPaid}) {
    if (isPaid) {
      switch (v) {
        case 'will_buy':
          return Icons.shopping_bag_outlined;
        case 'purchased':
          return Icons.verified_outlined;
      }
    } else {
      switch (v) {
        case 'reading':
          return Icons.menu_book_outlined;
        case 'done':
          return Icons.done_all_rounded;
      }
    }
    return Icons.info_outline;
  }

  Widget _pill({
    required String text,
    required IconData icon,
    Color? fg,
    Color? bg,
  }) {
    final fgColor = fg ?? _blue1;
    final bgColor = bg ?? _blue1.withOpacity(.12);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _stroke),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: fgColor),
          const SizedBox(width: 8),
          Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w900,
              color: fgColor,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  // ✅ Bottom sheet chọn trạng thái (đã bỏ planned/planned_buy)
  Future<String?> _pickStatusSheet({
    required bool isPaid,
    required String current,
  }) async {
    final items = isPaid ? const ['will_buy', 'purchased'] : const ['reading', 'done'];

    return showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  "Chọn trạng thái",
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                ),
                const SizedBox(height: 10),
                ...items.map((v) {
                  final selected = v == current;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: selected ? _blue1.withOpacity(.10) : _bg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: selected ? _blue1.withOpacity(.45) : _stroke),
                    ),
                    child: ListTile(
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: _blue1.withOpacity(.14),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: _stroke),
                        ),
                        child: Icon(_statusIcon(v, isPaid: isPaid), color: _blue1),
                      ),
                      title: Text(
                        _statusLabel(v, isPaid: isPaid),
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                      trailing: selected
                          ? const Icon(Icons.check_circle_rounded, color: _blue1)
                          : const Icon(Icons.chevron_right_rounded, color: Colors.black45),
                      onTap: () => Navigator.pop(ctx, v),
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _reviewCard(Review r) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: _stroke),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: _blue1.withOpacity(.14),
              child: const Icon(Icons.person_outline, color: _blue1),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          r.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.star_rounded, size: 18, color: Color(0xFFFFB300)),
                          const SizedBox(width: 4),
                          Text("${r.stars}", style: const TextStyle(fontWeight: FontWeight.w900)),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    r.comment,
                    style: const TextStyle(
                      height: 1.25,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ✅ Cover: THON lại (ít dư trắng), KHÔNG crop, và KHÔNG dài quá (clamp chiều cao)
  Widget _coverBox() {
    const coverRatio = 2 / 3; // ✅ thon hơn 3/4
    final url = widget.book.imageUrl.trim();
    final hasImage = url.isNotEmpty;

    Widget img;
    if (!hasImage) {
      img = Container(
        decoration: BoxDecoration(
          color: _blue1.withOpacity(.10),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _stroke),
        ),
        child: const Center(
          child: Icon(Icons.menu_book_rounded, size: 58, color: _blue1),
        ),
      );
    } else if (url.startsWith('data:image')) {
      img = Image.memory(
        base64Decode(url.split(',').last),
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, __, ___) => Container(
          decoration: BoxDecoration(
            color: _blue1.withOpacity(.10),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _stroke),
          ),
          child: const Center(child: Icon(Icons.broken_image_outlined, size: 44)),
        ),
      );
    } else {
      img = Image.network(
        url,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, __, ___) => Container(
          decoration: BoxDecoration(
            color: _blue1.withOpacity(.10),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _stroke),
          ),
          child: const Center(child: Icon(Icons.broken_image_outlined, size: 44)),
        ),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 330),
        child: Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: _stroke),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.all(6),
              child: LayoutBuilder(
                builder: (context, c) {
                  const maxH = 360.0;
                  final desiredH = c.maxWidth / coverRatio;
                  final h = desiredH > maxH ? maxH : desiredH;
                  final w = h * coverRatio;

                  return Center(
                    child: SizedBox(
                      width: w,
                      height: h,
                      child: img,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final u = FirebaseAuth.instance.currentUser;
    final isPaid = widget.book.isPaid;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        elevation: 0,
        foregroundColor: Colors.white,
        title: Text(
          widget.book.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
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
      body: u == null
          ? const Center(child: Text("Bạn chưa đăng nhập."))
          : StreamBuilder<Map<String, UserBook>>(
              stream: _repo.watchUserBooks(u.uid),
              builder: (context, snapUb) {
                final ubMap = snapUb.data ?? <String, UserBook>{};
                final ub = ubMap[widget.book.id];

                return StreamBuilder<Set<String>>(
                  stream: _repo.watchPurchases(u.uid),
                  builder: (context, snapPurch) {
                    final purchased = snapPurch.data ?? <String>{};
                    final hasBought = purchased.contains(widget.book.id);

                    final canRead = !isPaid || hasBought;
                    final showAddToCart = isPaid && !hasBought;

                    final currentStatus = _normalizeStatus(ub?.status, isPaid: isPaid);
                    final fav = ub?.favorite ?? false;

                    final canInteract = canRead; // đã mua hoặc sách free

                    return ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        _coverBox(),
                        const SizedBox(height: 14),

                        Text(
                          widget.book.title,
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w900,
                              ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          widget.book.author.isEmpty ? "Đang cập nhật..." : widget.book.author,
                          style: const TextStyle(
                            color: Colors.black54,
                            fontWeight: FontWeight.w700,
                          ),
                        ),

                        const SizedBox(height: 12),

                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            isPaid
                                ? _pill(
                                    text: "Tốn phí • ${_money.format(widget.book.price)}đ",
                                    icon: Icons.sell_outlined,
                                    fg: const Color(0xFF8A6A00),
                                    bg: const Color(0xFFFFF3CC),
                                  )
                                : _pill(
                                    text: "Free",
                                    icon: Icons.verified_outlined,
                                    fg: const Color(0xFF2E7D32),
                                    bg: const Color(0xFFE8F5E9),
                                  ),
                            _pill(
                              text: "PDF",
                              icon: Icons.picture_as_pdf_outlined,
                              fg: _blue1,
                              bg: _blue1.withOpacity(.12),
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),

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
                                Expanded(
                                  child: FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: _blue1,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                      padding: const EdgeInsets.symmetric(vertical: 12),
                                    ),
                                    onPressed: canRead ? () => _openPdf(widget.book.pdfUrl) : null,
                                    icon: const Icon(Icons.menu_book_rounded),
                                    label: Text(
                                      canRead ? "Đọc truyện" : "Chưa mua",
                                      style: const TextStyle(fontWeight: FontWeight.w900),
                                    ),
                                  ),
                                ),
                                if (showAddToCart) ...[
                                  const SizedBox(width: 10),
                                  IconButton.filledTonal(
                                    tooltip: "Thêm giỏ hàng",
                                    style: IconButton.styleFrom(
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                    ),
                                    onPressed: () async {
                                      await _repo.addToCart(uid: u.uid, book: widget.book);
                                      if (!mounted) return;
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text("Đã thêm vào giỏ hàng.")),
                                      );
                                    },
                                    icon: const Icon(Icons.shopping_cart_outlined),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),

                        if (isPaid && !hasBought) ...[
                          const SizedBox(height: 10),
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
                                  Icon(Icons.info_outline, color: _danger),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      "Sách này tốn phí. Vui lòng mua trong Giỏ hàng để đọc.",
                                      style: TextStyle(color: _danger, fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],

                        const SizedBox(height: 14),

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
                                Expanded(
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(16),
                                    onTap: () async {
                                      final picked = await _pickStatusSheet(
                                        isPaid: isPaid,
                                        current: currentStatus,
                                      );
                                      if (picked == null) return;
                                      await _repo.setStatus(
                                        uid: u.uid,
                                        bookId: widget.book.id,
                                        status: picked,
                                      );
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(color: _stroke),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 40,
                                            height: 40,
                                            decoration: BoxDecoration(
                                              color: _blue1.withOpacity(.12),
                                              borderRadius: BorderRadius.circular(14),
                                              border: Border.all(color: _stroke),
                                            ),
                                            child: Icon(
                                              _statusIcon(currentStatus, isPaid: isPaid),
                                              color: _blue1,
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                const Text(
                                                  "Trạng thái",
                                                  style: TextStyle(
                                                    color: Colors.black54,
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                                const SizedBox(height: 3),
                                                Text(
                                                  _statusLabel(currentStatus, isPaid: isPaid),
                                                  style: const TextStyle(fontWeight: FontWeight.w900),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const Icon(Icons.expand_more_rounded, color: Colors.black54),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                IconButton(
                                  tooltip: "Yêu thích",
                                  onPressed: () async {
                                    await _repo.toggleFavorite(uid: u.uid, bookId: widget.book.id);
                                  },
                                  style: IconButton.styleFrom(
                                    backgroundColor: fav ? Colors.red.withOpacity(.12) : _blue1.withOpacity(.12),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                  ),
                                  icon: Icon(
                                    fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                    color: fav ? Colors.redAccent : _blue1,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 14),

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
                                  "Mô tả",
                                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  widget.book.description.isEmpty ? "Chưa có mô tả." : widget.book.description,
                                  style: const TextStyle(height: 1.25, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 16),

                        // ✅ GỘP ĐÁNH GIÁ + BÌNH LUẬN VỀ 1 KHU (ReviewCommentSection)
                        ReviewCommentSection(
                          bookId: widget.book.id,
                          canInteract: canInteract,
                          ratingSummaryWidget: StreamBuilder<List<Review>>(
                            stream: _repo.watchReviews(widget.book.id),
                            builder: (context, snap) {
                              final rs = snap.data ?? const <Review>[];
                              final count = rs.length;
                              final avg = count == 0
                                  ? 0.0
                                  : rs.fold<int>(0, (sum, r) => sum + r.stars) / count;

                              return Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  _pill(
                                    text: "⭐ ${avg.toStringAsFixed(1)} / 5",
                                    icon: Icons.star_rounded,
                                    fg: const Color(0xFFFFB300),
                                    bg: const Color(0xFFFFF3CC),
                                  ),
                                  _pill(
                                    text: "$count đánh giá",
                                    icon: Icons.rate_review_outlined,
                                    fg: _blue1,
                                    bg: _blue1.withOpacity(.12),
                                  ),
                                ],
                              );
                            },
                          ),
                          reviewListWidget: StreamBuilder<List<Review>>(
                            stream: _repo.watchReviews(widget.book.id),
                            builder: (context, snap) {
                              final rs = snap.data ?? const <Review>[];
                              if (rs.isEmpty) {
                                return const Padding(
                                  padding: EdgeInsets.only(top: 10),
                                  child: Text("Chưa có đánh giá nào.", style: TextStyle(color: Colors.black54)),
                                );
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: Column(children: rs.map(_reviewCard).toList()),
                              );
                            },
                          ),
                          onSubmitReview: (stars, text) async {
                            final cu = FirebaseAuth.instance.currentUser;
                            if (cu == null) return;

                            final email = cu.email ?? "";
                            final name = email.isEmpty ? "user" : email.split("@").first;

                            await _repo.addReview(
                              bookId: widget.book.id,
                              uid: cu.uid,
                              name: name,
                              stars: stars,
                              comment: text.trim(),
                            );

                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text("Đã gửi đánh giá ✅")),
                            );
                          },
                        ),
                      ],
                    );
                  },
                );
              },
            ),
    );
  }
}
