import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/book.dart';
import '../models/category.dart';
import '../models/order.dart';
import '../services/book_repository.dart';
import '../services/category_repository.dart';
import '../services/user_repository.dart';

class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  // Pastel đồng bộ
  static const _bg = Color(0xFFF6F8FF);
  static const _stroke = Color(0xFFE6EAF2);
  static const _blue1 = Color(0xFF6EA8FF);
  static const _blue2 = Color(0xFFBFD9FF);
  static const _danger = Color(0xFFE74C3C);

  // ✅ Chiều cao khung "Đơn gần đây"
  static const double _recentBoxHeight = 340;

  @override
  Widget build(BuildContext context) {
    final bookRepo = BookRepository();
    final userRepo = UserRepository();
    final catRepo = CategoryRepository();
    final money = NumberFormat.decimalPattern('vi_VN');

    return Container(
      color: _bg,
      child: StreamBuilder<List<Order>>(
        stream: bookRepo.watchOrdersAll(),
        builder: (context, snapOrders) {
          final orders = snapOrders.data ?? const <Order>[];
          final paid = orders.where((o) => o.status == 'paid').toList();

          // ======================
          // ✅ Voucher stats
          // ======================
          final revenue = paid.fold<int>(0, (p, o) => p + o.total);
          final totalDiscount = paid.fold<int>(0, (p, o) => p + o.discountAmount);

          int voucherUsedCount = 0;
          final voucherCountMap = <String, int>{};
          final voucherDiscountMap = <String, int>{};

          for (final o in paid) {
            final code = (o.voucherCode ?? '').trim();
            final hasVoucher = code.isNotEmpty && (o.discountAmount > 0);
            if (!hasVoucher) continue;

            voucherUsedCount += 1;
            voucherCountMap[code] = (voucherCountMap[code] ?? 0) + 1;
            voucherDiscountMap[code] = (voucherDiscountMap[code] ?? 0) + o.discountAmount;
          }

          String topVoucher = "-";
          int topVoucherCount = 0;
          voucherCountMap.forEach((k, v) {
            if (v > topVoucherCount) {
              topVoucherCount = v;
              topVoucher = k;
            }
          });

          // ======================
          // ✅ Book purchase stats
          // ======================
          final bookBuyCount = <String, int>{}; // bookId -> total qty
          final bookTitle = <String, String>{}; // bookId -> title

          for (final o in paid) {
            for (final line in o.lines) {
              // chỉ tính sách có giá (thường là sách mua)
              if (line.price <= 0) continue;

              final id = line.bookId.trim();
              if (id.isEmpty) continue;

              bookBuyCount[id] = (bookBuyCount[id] ?? 0) + line.qty;
              if ((bookTitle[id] ?? "").trim().isEmpty) {
                bookTitle[id] = line.title;
              }
            }
          }

          // Đơn gần đây (top 10)
          final recent = orders.length <= 10 ? orders : orders.take(10).toList();

          if (snapOrders.connectionState == ConnectionState.waiting && orders.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          return CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    children: [
                      // Row 1: Users + Thể loại
                      Row(
                        children: [
                          Expanded(
                            child: FutureBuilder<int>(
                              future: userRepo.countUsers(),
                              builder: (_, s) => _statCard(
                                context,
                                title: "Users",
                                value: (s.data ?? 0).toString(),
                                icon: Icons.people_outline,
                                compact: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: StreamBuilder<List<Category>>(
                              stream: catRepo.watchCategories(),
                              builder: (_, snap) => _statCard(
                                context,
                                title: "Thể loại",
                                value: "${snap.data?.length ?? 0}",
                                icon: Icons.category_outlined,
                                compact: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Row 2: Sách (tappable) + Đơn paid
                      Row(
                        children: [
                          Expanded(
                            child: StreamBuilder<List<Book>>(
                              stream: bookRepo.watchBooks(),
                              builder: (_, snap) => _statCard(
                                context,
                                title: "Sách",
                                value: "${snap.data?.length ?? 0}",
                                subtitle: "Bấm để xem lượt mua",
                                icon: Icons.menu_book_outlined,
                                compact: true,
                                tappable: true,
                                trailing: const Icon(Icons.chevron_right, color: Colors.black54),
                                onTap: () => _openBookPurchaseSheet(
                                  context,
                                  bookBuyCount: bookBuyCount,
                                  bookTitle: bookTitle,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _statCard(
                              context,
                              title: "Đơn (paid)",
                              value: "${paid.length}",
                              icon: Icons.receipt_long_outlined,
                              compact: true,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Row 3: Voucher dùng (tappable) + Tổng giảm
                      Row(
                        children: [
                          Expanded(
                            child: _statCard(
                              context,
                              title: "Voucher dùng",
                              value: "$voucherUsedCount",
                              subtitle: topVoucher == "-" ? "Chưa có top" : "Top: $topVoucher • $topVoucherCount lượt",
                              icon: Icons.local_offer_outlined,
                              compact: true,
                              tappable: true,
                              trailing: const Icon(Icons.chevron_right, color: Colors.black54),
                              onTap: () => _openVoucherUsageSheet(
                                context,
                                voucherCountMap: voucherCountMap,
                                voucherDiscountMap: voucherDiscountMap,
                                money: money,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _statCard(
                              context,
                              title: "Tổng giảm",
                              value: "${money.format(totalDiscount)}đ",
                              icon: Icons.discount_outlined,
                              compact: true,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Doanh thu (full width)
                      _statCard(
                        context,
                        title: "Doanh thu",
                        value: "${money.format(revenue)}đ",
                        icon: Icons.attach_money_rounded,
                        highlight: true,
                        compact: false,
                      ),

                      const SizedBox(height: 14),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          "Đơn gần đây",
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w900,
                              ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),

              // ✅ "Đơn gần đây" giới hạn trong khung + lướt bên trong
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                sliver: SliverToBoxAdapter(
                  child: Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: const BorderSide(color: _stroke),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: SizedBox(
                        height: _recentBoxHeight,
                        child: recent.isEmpty
                            ? const Center(
                                child: Text(
                                  "Chưa có đơn nào.",
                                  style: TextStyle(color: Colors.black54, fontWeight: FontWeight.w700),
                                ),
                              )
                            : Scrollbar(
                                radius: const Radius.circular(999),
                                child: ListView.separated(
                                  physics: const BouncingScrollPhysics(),
                                  itemCount: recent.length,
                                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                                  itemBuilder: (_, i) => _orderRow(context, recent[i], money),
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 90)),
            ],
          );
        },
      ),
    );
  }

  // =========================
  // ✅ Bottom sheet list voucher usage
  // =========================
  void _openVoucherUsageSheet(
    BuildContext context, {
    required Map<String, int> voucherCountMap,
    required Map<String, int> voucherDiscountMap,
    required NumberFormat money,
  }) {
    // ✅ FIX: sort đúng kiểu (..sort), không gán void
    final items = voucherCountMap.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) {
        final h = MediaQuery.of(context).size.height * 0.75;

        return SizedBox(
          height: h,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [_blue1, _blue2]),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.local_offer_outlined, color: Colors.white),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        "Thống kê voucher",
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                      ),
                    ),
                    Text(
                      "${items.length} mã",
                      style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (items.isEmpty)
                  const Expanded(
                    child: Center(
                      child: Text(
                        "Chưa có đơn nào dùng voucher.",
                        style: TextStyle(color: Colors.black54, fontWeight: FontWeight.w700),
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: ListView.separated(
                      physics: const BouncingScrollPhysics(),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final code = items[i].key;
                        final count = items[i].value;
                        final dis = (voucherDiscountMap[code] ?? 0);

                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: _stroke),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: _blue1.withOpacity(.12),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: _stroke),
                                ),
                                child: const Icon(Icons.confirmation_number_outlined, color: _blue1),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(code, style: const TextStyle(fontWeight: FontWeight.w900)),
                                    const SizedBox(height: 4),
                                    Text(
                                      "Số lượt dùng: $count • Tổng giảm: ${money.format(dis)}đ",
                                      style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: _blue1.withOpacity(.10),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: _stroke),
                                ),
                                child: Text(
                                  "$count",
                                  style: const TextStyle(fontWeight: FontWeight.w900, color: _blue1),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  // =========================
  // ✅ Bottom sheet list sách được mua nhiều
  // =========================
  void _openBookPurchaseSheet(
    BuildContext context, {
    required Map<String, int> bookBuyCount,
    required Map<String, String> bookTitle,
  }) {
    // ✅ FIX: sort đúng kiểu (..sort), không gán void
    final items = bookBuyCount.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) {
        final h = MediaQuery.of(context).size.height * 0.75;

        return SizedBox(
          height: h,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [_blue1, _blue2]),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.menu_book_outlined, color: Colors.white),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        "Thống kê sách",
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                      ),
                    ),
                    Text(
                      "${items.length} sách",
                      style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (items.isEmpty)
                  const Expanded(
                    child: Center(
                      child: Text(
                        "Chưa có dữ liệu mua sách.",
                        style: TextStyle(color: Colors.black54, fontWeight: FontWeight.w700),
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: ListView.separated(
                      physics: const BouncingScrollPhysics(),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final bookId = items[i].key;
                        final count = items[i].value;
                        final title = (bookTitle[bookId] ?? "").trim().isEmpty
                            ? "Không rõ tên sách"
                            : bookTitle[bookId]!.trim();

                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: _stroke),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: _blue1.withOpacity(.12),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: _stroke),
                                ),
                                child: const Icon(Icons.menu_book_outlined, color: _blue1),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
                                    const SizedBox(height: 4),
                                    Text(
                                      "BookId: ${bookId.length > 8 ? bookId.substring(0, 8) : bookId}",
                                      style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: _blue1.withOpacity(.10),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: _stroke),
                                ),
                                child: Text(
                                  "$count lượt",
                                  style: const TextStyle(fontWeight: FontWeight.w900, color: _blue1),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _orderRow(BuildContext context, Order o, NumberFormat money) {
    final shortId = o.id.length > 6 ? o.id.substring(0, 6) : o.id;
    final code = (o.voucherCode ?? '').trim();
    final hasVoucher = code.isNotEmpty && (o.discountAmount > 0);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _stroke),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: _blue1.withOpacity(.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _stroke),
            ),
            child: const Icon(Icons.receipt_long_rounded, color: _blue1),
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
                        style: const TextStyle(fontWeight: FontWeight.w900),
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

                // ✅ FIX overflow: voucher chip bọc Flexible + ellipsis
                Row(
                  children: [
                    Text(
                      "Tổng: ${money.format(o.total)}đ",
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                    if (hasVoucher) ...[
                      const SizedBox(width: 10),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: _blue1.withOpacity(.10),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: _stroke),
                          ),
                          child: Text(
                            "$code (-${money.format(o.discountAmount)}đ)",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 12,
                              color: _blue1,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statCard(
    BuildContext context, {
    required String title,
    required String value,
    String? subtitle,
    required IconData icon,
    bool highlight = false,
    bool compact = false,
    bool tappable = false,
    VoidCallback? onTap,
    Widget? trailing,
  }) {
    final pad = compact ? 12.0 : 14.0;

    final card = Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: _stroke),
      ),
      child: Padding(
        padding: EdgeInsets.all(pad),
        child: Row(
          children: [
            Container(
              width: compact ? 40 : 42,
              height: compact ? 40 : 42,
              decoration: BoxDecoration(
                gradient: highlight
                    ? const LinearGradient(
                        colors: [_blue1, _blue2],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : null,
                color: highlight ? null : _blue1.withOpacity(.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _stroke),
              ),
              child: Icon(icon, color: highlight ? Colors.white : _blue1),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: compact ? 16 : 18,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.black45, fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              trailing,
            ],
          ],
        ),
      ),
    );

    if (!tappable) return card;

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: card,
    );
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
