import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/order.dart';
import '../models/voucher.dart';
import '../services/book_repository.dart';
import '../services/user_voucher_repository.dart';
import '../services/voucher_repository.dart';

class UserVoucherWalletScreen extends StatelessWidget {
  const UserVoucherWalletScreen({super.key});

  static const _bg = Color(0xFFF6F8FF);
  static const _stroke = Color(0xFFE6EAF2);
  static const _blue1 = Color(0xFF6EA8FF);
  static const _blue2 = Color(0xFFBFD9FF);

  String _rankFromTotal(int total) {
    if (total >= 1500000) return "Kim cương";
    if (total >= 500000) return "Vàng";
    return "Bạc";
  }

  @override
  Widget build(BuildContext context) {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) {
      return const Scaffold(body: SafeArea(child: Center(child: Text("Chưa đăng nhập."))));
    }

    final voucherRepo = VoucherRepository();
    final savedRepo = UserVoucherRepository();
    final orderRepo = BookRepository();
    final money = NumberFormat.decimalPattern('vi_VN');

    return Scaffold(
      appBar: AppBar(title: const Text("Kho voucher")),
      body: Container(
        color: _bg,
        child: StreamBuilder<List<Order>>(
          stream: orderRepo.watchOrdersByUser(u.uid),
          builder: (context, snapOrder) {
            final orders = snapOrder.data ?? const <Order>[];
            final paid = orders.where((o) => o.status == "paid").toList();
            final totalSpent = paid.fold<int>(0, (p, o) => p + o.total);
            final rank = _rankFromTotal(totalSpent);

            return StreamBuilder<Set<String>>(
              stream: savedRepo.watchSavedCodes(u.uid),
              builder: (context, snapSaved) {
                final saved = snapSaved.data ?? <String>{};

                return StreamBuilder<List<Voucher>>(
                  stream: voucherRepo.watchAll(),
                  builder: (context, snapV) {
                    final all = snapV.data ?? const <Voucher>[];
                    final active = all.where((x) => x.active).toList();

                    return DefaultTabController(
                      length: 2,
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                            child: _header(rank: rank, totalSpent: totalSpent, money: money),
                          ),
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: _stroke),
                            ),
                            child: TabBar(
                              indicator: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                gradient: const LinearGradient(colors: [_blue1, _blue2]),
                              ),
                              indicatorSize: TabBarIndicatorSize.tab,
                              labelColor: Colors.white,
                              unselectedLabelColor: Theme.of(context).colorScheme.onSurface,
                              tabs: const [
                                Tab(text: "Đã lưu"),
                                Tab(text: "Tất cả"),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Expanded(
                            child: TabBarView(
                              children: [
                                _buildList(
                                  context,
                                  title: "Voucher rank",
                                  rank: rank,
                                  saved: saved,
                                  onSave: (code) => savedRepo.save(uid: u.uid, code: code),
                                  onUnsave: (code) => savedRepo.unsave(uid: u.uid, code: code),
                                  vouchers: active.where((x) => saved.contains(x.code)).toList(),
                                  showOnlySaved: true,
                                  money: money,
                                ),
                                _buildList(
                                  context,
                                  title: "Voucher rank",
                                  rank: rank,
                                  saved: saved,
                                  onSave: (code) => savedRepo.save(uid: u.uid, code: code),
                                  onUnsave: (code) => savedRepo.unsave(uid: u.uid, code: code),
                                  vouchers: active,
                                  showOnlySaved: false,
                                  money: money,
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
        ),
      ),
    );
  }

  Widget _header({required String rank, required int totalSpent, required NumberFormat money}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [_blue1, _blue2]),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 18,
            offset: const Offset(0, 10),
          )
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.25),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withOpacity(0.35)),
            ),
            child: const Icon(Icons.confirmation_number_outlined, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Rank: $rank",
                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 4),
                Text(
                  "Tổng chi: ${money.format(totalSpent)}đ",
                  style: TextStyle(color: Colors.white.withOpacity(0.9), fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(
    BuildContext context, {
    required String title,
    required String rank,
    required Set<String> saved,
    required Future<void> Function(String code) onSave,
    required Future<void> Function(String code) onUnsave,
    required List<Voucher> vouchers,
    required bool showOnlySaved,
    required NumberFormat money,
  }) {
    // Rank voucher cards (hiện theo rank user)
    final rankCards = <_RankVoucherCardData>[];

    if (rank == "Vàng" || rank == "Kim cương") {
      rankCards.add(
        _RankVoucherCardData(
          code: VoucherRepository.rankGoldCode,
          label: "Voucher rank Vàng",
          discount: 150000,
        ),
      );
    }
    if (rank == "Kim cương") {
      rankCards.add(
        _RankVoucherCardData(
          code: VoucherRepository.rankDiamondCode,
          label: "Voucher rank Kim cương",
          discount: 300000,
        ),
      );
    }

    final visibleRankCards = showOnlySaved
        ? rankCards.where((c) => saved.contains(c.code)).toList()
        : rankCards;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      children: [
        if (visibleRankCards.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          ),
          ...visibleRankCards.map((c) => _rankCard(c, saved, onSave, onUnsave, money)),
          const SizedBox(height: 14),
        ],

        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            showOnlySaved ? "Voucher đã lưu" : "Voucher từ admin",
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
          ),
        ),

        if (vouchers.isEmpty)
          _emptyCard(showOnlySaved ? "Chưa lưu voucher nào." : "Chưa có voucher nào được tạo.")
        else
          ...vouchers.map((v) => _voucherCard(v, saved, onSave, onUnsave, money)),
      ],
    );
  }

  Widget _emptyCard(String text) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _stroke),
      ),
      child: Row(
        children: [
          const Icon(Icons.inbox_outlined),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700))),
        ],
      ),
    );
  }

  Widget _rankCard(
    _RankVoucherCardData c,
    Set<String> saved,
    Future<void> Function(String) onSave,
    Future<void> Function(String) onUnsave,
    NumberFormat money,
  ) {
    final isSaved = saved.contains(c.code);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _stroke),
      ),
      child: ListTile(
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [_blue1, _blue2]),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(Icons.workspace_premium_outlined, color: Colors.white),
        ),
        title: Text(c.label, style: const TextStyle(fontWeight: FontWeight.w900)),
        subtitle: Text("Giảm ${money.format(c.discount)}đ • Code: ${c.code}"),
        trailing: isSaved
            ? OutlinedButton.icon(
                onPressed: () => onUnsave(c.code),
                icon: const Icon(Icons.bookmark_remove_outlined),
                label: const Text("Bỏ lưu"),
              )
            : FilledButton.icon(
                onPressed: () => onSave(c.code),
                icon: const Icon(Icons.bookmark_add_outlined),
                label: const Text("Lưu"),
              ),
      ),
    );
  }

  Widget _voucherCard(
    Voucher v,
    Set<String> saved,
    Future<void> Function(String) onSave,
    Future<void> Function(String) onUnsave,
    NumberFormat money,
  ) {
    final isSaved = saved.contains(v.code);
    final left = (v.maxUses == 0) ? null : (v.maxUses - v.usedCount);

    // ✅ FIX: v.type là String ('percent' / 'fixed'), không dùng enum
    final isPercent = v.type == 'percent';
    final typeLabel = isPercent ? "Giảm %" : "Giảm tiền";
    final valueLabel = isPercent ? "${v.value}%" : "${money.format(v.value)}đ";

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _stroke),
      ),
      child: ListTile(
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: const Color(0xFFEFF5FF),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _stroke),
          ),
          child: const Icon(Icons.local_offer_outlined),
        ),
        title: Text(v.code, style: const TextStyle(fontWeight: FontWeight.w900)),
        subtitle: Text(
          "$typeLabel: $valueLabel"
          " • Min: ${money.format(v.minOrder)}đ"
          "${left == null ? "" : " • Còn: $left"}",
        ),
        trailing: isSaved
            ? OutlinedButton(
                onPressed: () => onUnsave(v.code),
                child: const Text("Bỏ lưu"),
              )
            : FilledButton(
                onPressed: () => onSave(v.code),
                child: const Text("Lưu"),
              ),
      ),
    );
  }
}

class _RankVoucherCardData {
  final String code;
  final String label;
  final int discount;

  _RankVoucherCardData({
    required this.code,
    required this.label,
    required this.discount,
  });
}
