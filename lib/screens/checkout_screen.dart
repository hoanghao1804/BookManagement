import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';
import 'package:intl/intl.dart';
import 'package:firebase_database/firebase_database.dart';

import '../models/order.dart';
import '../services/book_repository.dart';
import '../services/notification_repository.dart';
import '../services/voucher_repository.dart';
import '../services/user_voucher_repository.dart';

class CheckoutScreen extends StatefulWidget {
  final int total;

  // ✅ chỉ checkout những bookId đã chọn
  final List<String> selectedBookIds;

  const CheckoutScreen({
    super.key,
    required this.total,
    required this.selectedBookIds,
  });

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _repo = BookRepository();
  final _voucherRepo = VoucherRepository();

  final _phone = TextEditingController();
  final _address = TextEditingController();

  // voucher input
  final _voucherCtrl = TextEditingController();
  String? _voucherCode;
  int _voucherDiscount = 0;
  String? _voucherMsg;

  // rank voucher
  bool _useRankVoucher = false;
  String _rankKey = "silver"; // silver/gold/diamond (rank hiện tại của user)
  bool _rankEligible = false;
  bool _rankAlreadyUsed = false;
  int _rankDiscount = 0;

  String _method = 'Demo Payment';
  bool _loading = false;

  // Rank thresholds (theo logic em đã dùng trước đó)
  static const int _silverMax = 500000; // < 500k = bạc
  static const int _goldMax = 1500000; // < 1.5m = vàng, >= = kim cương

  @override
  void initState() {
    super.initState();
    _loadRankInfo();
  }

  @override
  void dispose() {
    _phone.dispose();
    _address.dispose();
    _voucherCtrl.dispose();
    super.dispose();
  }

  Set<String> get _selectedSet => widget.selectedBookIds.map((e) => e.toString()).toSet();

  String _buildBookNamesForNoti(List<OrderLine> lines) {
    if (lines.isEmpty) return "Không có sách";
    final titles = lines.map((e) => e.title.trim()).where((t) => t.isNotEmpty).toList();
    if (titles.isEmpty) return "Sách (không có tên)";

    const maxShow = 3;
    if (titles.length <= maxShow) return titles.join(", ");
    final shown = titles.take(maxShow).join(", ");
    return "$shown, và ${titles.length - maxShow} sách khác";
  }

  // ✅ Tính tổng chi từ orders (RTDB)
  Future<int> _getTotalSpent(String uid) async {
    final q = FirebaseDatabase.instance.ref('orders').orderByChild('userId').equalTo(uid);
    final snap = await q.get();
    final v = snap.value;
    if (v is! Map) return 0;

    int sum = 0;
    for (final en in v.entries) {
      final map = Map<dynamic, dynamic>.from(en.value as Map);
      if ((map['status'] ?? '').toString() == 'paid') {
        final total = map['total'];
        if (total is int) sum += total;
        else sum += int.tryParse(total.toString()) ?? 0;
      }
    }
    return sum;
  }

  String _rankFromSpent(int spent) {
    if (spent < _silverMax) return 'silver';
    if (spent < _goldMax) return 'gold';
    return 'diamond';
  }

  String _rankLabel(String rk) {
    if (rk == 'gold') return "Vàng";
    if (rk == 'diamond') return "Kim cương";
    return "Bạc";
  }

  Future<void> _loadRankInfo() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return;

    try {
      final spent = await _getTotalSpent(u.uid);
      final rk = _rankFromSpent(spent);

      final eligible = (rk == 'gold' || rk == 'diamond');
      final alreadyUsed = eligible ? !(await _voucherRepo.canUseRankVoucher(uid: u.uid, rankKey: rk)) : false;

      setState(() {
        _rankKey = rk;
        _rankEligible = eligible;
        _rankAlreadyUsed = alreadyUsed;
        _rankDiscount = eligible ? _voucherRepo.rankDiscountOf(rk) : 0;
      });
    } catch (_) {
      // ignore
    }
  }

  Future<void> _applyVoucher(int subTotal) async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return;

    setState(() {
      _voucherMsg = null;
      _voucherDiscount = 0;
      _voucherCode = null;
    });

    final res = await _voucherRepo.validateForUser(
      uid: u.uid,
      codeRaw: _voucherCtrl.text,
      subTotal: subTotal,
    );

    if (!mounted) return;

    setState(() {
      _voucherMsg = res.message;
      if (res.ok) {
        _voucherCode = res.code;
        _voucherDiscount = res.discount;

        // ✅ không cho chồng
        _useRankVoucher = false;
      }
    });
  }

  void _clearVoucher() {
    setState(() {
      _voucherCtrl.clear();
      _voucherCode = null;
      _voucherDiscount = 0;
      _voucherMsg = null;
    });
  }

  void _clearAllDiscount() {
    setState(() {
      _useRankVoucher = false;
      _clearVoucher();
    });
  }

  int _finalDiscount(int subTotal) {
    if (_useRankVoucher && _rankEligible && !_rankAlreadyUsed) {
      return _rankDiscount.clamp(0, subTotal);
    }
    return _voucherDiscount.clamp(0, subTotal);
  }

  String? _finalVoucherCode() {
    if (_useRankVoucher && _rankEligible && !_rankAlreadyUsed) {
      return _rankKey == 'gold' ? "RANK_GOLD" : "RANK_DIAMOND";
    }
    return _voucherCode;
  }

  // ✅ NEW: Chọn voucher từ Kho voucher (đã lưu)
  Future<void> _openVoucherPicker(int subTotal) async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return;

    final savedRepo = UserVoucherRepository();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) {
        final height = MediaQuery.of(context).size.height * 0.78;

        return SizedBox(
          height: height,
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 6, 16, 8),
                child: Row(
                  children: [
                    Icon(Icons.local_offer_outlined),
                    SizedBox(width: 8),
                    Text("Chọn voucher", style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _voucherCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          hintText: "Nhập mã voucher (VD: SALE10)",
                        ),
                        onChanged: (_) {
                          if (_useRankVoucher) {
                            setState(() => _useRankVoucher = false);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      onPressed: _loading
                          ? null
                          : () async {
                              Navigator.pop(context);
                              await _applyVoucher(subTotal);
                            },
                      child: const Text("Áp dụng"),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: StreamBuilder<Set<String>>(
                  stream: savedRepo.watchSavedCodes(u.uid),
                  builder: (context, snap) {
                    final saved = (snap.data ?? <String>{}).toList()..sort();

                    return ListView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      children: [
                        if (_rankEligible) ...[
                          Card(
                            child: ListTile(
                              leading: const Icon(Icons.workspace_premium_outlined),
                              title: Text(
                                _rankKey == 'gold' ? "Ưu đãi hạng Vàng" : "Ưu đãi hạng Kim cương",
                                style: const TextStyle(fontWeight: FontWeight.w900),
                              ),
                              subtitle: Text(
                                _rankAlreadyUsed
                                    ? "Bạn đã dùng ưu đãi này rồi."
                                    : (_rankKey == 'gold'
                                        ? "Giảm 150.000đ (dùng 1 lần)"
                                        : "Giảm 300.000đ (dùng 1 lần)"),
                              ),
                              trailing: Switch(
                                value: _useRankVoucher,
                                onChanged: (_rankAlreadyUsed || _loading)
                                    ? null
                                    : (v) {
                                        setState(() {
                                          _useRankVoucher = v;
                                          if (v) _clearVoucher();
                                        });
                                      },
                              ),
                              onTap: (_rankAlreadyUsed || _loading)
                                  ? null
                                  : () {
                                      setState(() {
                                        _useRankVoucher = true;
                                        _clearVoucher();
                                      });
                                      Navigator.pop(context);
                                    },
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        Card(
                          child: ListTile(
                            leading: const Icon(Icons.clear_all),
                            title: const Text("Không dùng voucher", style: TextStyle(fontWeight: FontWeight.w900)),
                            subtitle: const Text("Xóa giảm giá đang áp dụng"),
                            onTap: () {
                              _clearAllDiscount();
                              Navigator.pop(context);
                            },
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text("Voucher đã lưu", style: TextStyle(fontWeight: FontWeight.w900)),
                        const SizedBox(height: 8),
                        if (saved.isEmpty)
                          const Card(
                            child: Padding(
                              padding: EdgeInsets.all(14),
                              child: Row(
                                children: [
                                  Icon(Icons.inbox_outlined),
                                  SizedBox(width: 10),
                                  Expanded(child: Text("Chưa lưu voucher nào.")),
                                ],
                              ),
                            ),
                          )
                        else
                          ...saved.map((code) {
                            final isRank = code == "RANK_GOLD" || code == "RANK_DIAMOND";

                            return Card(
                              child: ListTile(
                                leading: Icon(isRank ? Icons.workspace_premium_outlined : Icons.local_offer_outlined),
                                title: Text(code, style: const TextStyle(fontWeight: FontWeight.w900)),
                                subtitle: Text(
                                  isRank
                                      ? "Voucher rank (áp dụng bằng công tắc ưu đãi rank)"
                                      : "Chọn để áp dụng vào đơn hiện tại",
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: _loading
                                    ? null
                                    : () async {
                                        if (isRank) {
                                          if (_rankEligible && !_rankAlreadyUsed) {
                                            setState(() {
                                              _useRankVoucher = true;
                                              _clearVoucher();
                                            });
                                          }
                                          Navigator.pop(context);
                                          return;
                                        }

                                        setState(() {
                                          _voucherCtrl.text = code;
                                          _useRankVoucher = false;
                                        });

                                        Navigator.pop(context);
                                        await _applyVoucher(subTotal);
                                      },
                              ),
                            );
                          }),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pay() async {
    if (_loading) return;

    final phone = _phone.text.trim();
    final address = _address.text.trim();
    if (phone.isEmpty || address.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Nhập đủ SĐT và địa chỉ nha.")),
      );
      return;
    }

    setState(() => _loading = true);

    try {
      final u = FirebaseAuth.instance.currentUser!;
      final selected = _selectedSet;

      final cartAll = await _repo.getCartOnce(u.uid);
      final cart = cartAll.where((e) => selected.contains(e.bookId)).toList();

      if (cart.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Bạn chưa chọn sản phẩm nào để thanh toán.")),
        );
        return;
      }

      final bookIds = cart.map((e) => e.bookId).toList();
      final books = await _repo.getBooksOnceByIds(bookIds);
      final bookMap = {for (final b in books) b.id: b};

      final lines = <OrderLine>[];
      int subTotal = 0;

      for (final c in cart) {
        final b = bookMap[c.bookId];
        if (b == null) continue;

        final price = b.isPaid ? b.price : 0;
        final qty = b.isPaid ? 1 : c.qty;

        subTotal += price * qty;

        lines.add(OrderLine(
          bookId: b.id,
          title: b.title,
          price: price,
          qty: qty,
        ));
      }

      final discount = _finalDiscount(subTotal);
      final totalFinal = (subTotal - discount).clamp(0, subTotal);
      final vCode = _finalVoucherCode();

      final orderId = const Uuid().v4();

      final order = Order(
        id: orderId,
        userId: u.uid,
        userEmail: u.email ?? "anonymous",
        phone: phone,
        address: address,
        subTotal: subTotal,
        discountAmount: discount,
        voucherCode: vCode,
        total: totalFinal,
        status: "paid",
        paymentMethod: _method,
        createdAt: DateTime.now().toIso8601String(),
        lines: lines,
      );

      await _repo.createOrder(order);

      for (final c in cart) {
        await _repo.removeCartItem(uid: u.uid, bookId: c.bookId);
      }

      final paidIds = books.where((b) => b.isPaid).map((b) => b.id).toList();
      if (paidIds.isNotEmpty) {
        await _repo.grantPurchase(uid: u.uid, bookIds: paidIds);
        for (final id in paidIds) {
          await _repo.setStatus(uid: u.uid, bookId: id, status: "purchased");
        }
      }

      if (discount > 0) {
        if (_useRankVoucher && _rankEligible && !_rankAlreadyUsed) {
          await _voucherRepo.consumeRankVoucher(uid: u.uid, rankKey: _rankKey);
        } else if (_voucherCode != null) {
          await _voucherRepo.consumeVoucher(uid: u.uid, codeRaw: _voucherCode!);
        }
      }

      final shortId = orderId.length > 6 ? orderId.substring(0, 6) : orderId;
      final bookNames = _buildBookNamesForNoti(lines);

      await NotificationRepository().push(
        uid: u.uid,
        title: "Mua hàng thành công ✅",
        body: "Đơn #$shortId\nSách: $bookNames\nBạn có thể xem sách ngay bây giờ trong Kho sách 📚",
        type: "order",
        refId: orderId,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Thanh toán thành công ✅")),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Lỗi: $e")),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final money = NumberFormat.decimalPattern('vi_VN');

    return Scaffold(
      appBar: AppBar(title: const Text("Thanh toán")),

      // ✅ FIX: khai báo generic để snap.data là Map<String,int>?
      body: FutureBuilder<Map<String, int>>(
        future: _buildPreviewTotals(),
        builder: (context, snap) {
          // ✅ FIX: hết warning vàng, khỏi cast lằng nhằng
          final subTotal = snap.data?['subTotal'] ?? widget.total;

          final discount = _finalDiscount(subTotal);
          final totalFinal = (subTotal - discount).clamp(0, subTotal);

          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text("Giá: ${money.format(subTotal)}đ",
                                  style: const TextStyle(fontWeight: FontWeight.w900)),
                              const SizedBox(height: 6),
                              Text("Giảm: -${money.format(discount)}đ",
                                  style: const TextStyle(fontWeight: FontWeight.w800)),
                              const SizedBox(height: 6),
                              Text("Tổng: ${money.format(totalFinal)}đ",
                                  style: const TextStyle(fontWeight: FontWeight.w900)),
                              const SizedBox(height: 8),
                              Text(
                                "Rank hiện tại: ${_rankLabel(_rankKey)}",
                                style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text("Voucher", style: TextStyle(fontWeight: FontWeight.w900)),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _voucherCtrl,
                                      textCapitalization: TextCapitalization.characters,
                                      decoration: InputDecoration(
                                        hintText: "Nhập mã hoặc chọn từ kho",
                                        suffixIcon: _voucherCode != null
                                            ? IconButton(onPressed: _clearVoucher, icon: const Icon(Icons.close))
                                            : null,
                                      ),
                                      onChanged: (_) {
                                        if (_voucherCode != null) _clearVoucher();
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  IconButton.filledTonal(
                                    tooltip: "Chọn từ kho voucher",
                                    onPressed: _loading ? null : () => _openVoucherPicker(subTotal),
                                    icon: const Icon(Icons.inventory_2_outlined),
                                  ),
                                  const SizedBox(width: 10),
                                  FilledButton(
                                    onPressed: _loading ? null : () => _applyVoucher(subTotal),
                                    child: const Text("Áp dụng"),
                                  ),
                                ],
                              ),
                              if (_voucherMsg != null) ...[
                                const SizedBox(height: 8),
                                Text(
                                  _voucherMsg!,
                                  style: TextStyle(
                                    color: (_voucherCode != null) ? Colors.green : Colors.red,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                              if (_useRankVoucher) ...[
                                const SizedBox(height: 6),
                                Text(
                                  "Đang dùng ưu đãi rank (không dùng chung mã nhập).",
                                  style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_rankEligible) ...[
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  _rankKey == 'gold' ? "Ưu đãi hạng Vàng" : "Ưu đãi hạng Kim cương",
                                  style: const TextStyle(fontWeight: FontWeight.w900)),
                                const SizedBox(height: 6),
                                Text(
                                  _rankAlreadyUsed
                                      ? "Bạn đã dùng ưu đãi này rồi."
                                      : (_rankKey == 'gold'
                                          ? "Giảm 150.000đ (dùng 1 lần)"
                                          : "Giảm 300.000đ (dùng 1 lần)"),
                                ),
                                const SizedBox(height: 8),
                                SwitchListTile(
                                  value: _useRankVoucher,
                                  onChanged: (_rankAlreadyUsed || _loading)
                                      ? null
                                      : (v) {
                                          setState(() {
                                            _useRankVoucher = v;
                                            if (v) _clearVoucher();
                                          });
                                        },
                                  title: const Text("Áp dụng ưu đãi rank", style: TextStyle(fontWeight: FontWeight.w900)),
                                  subtitle: const Text("Không dùng chung với voucher nhập mã"),
                                  contentPadding: EdgeInsets.zero,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text("Phương thức"),
                              const SizedBox(height: 8),
                              DropdownButtonFormField<String>(
                                value: _method,
                                items: const [
                                  DropdownMenuItem(value: "Demo Payment", child: Text("Ngân hàng")),
                                  DropdownMenuItem(value: "COD", child: Text("MoMo")),
                                ],
                                onChanged: _loading ? null : (v) => setState(() => _method = v ?? "Payment"),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(labelText: "Số điện thoại"),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _address,
                        decoration: const InputDecoration(labelText: "Địa chỉ"),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _loading ? null : _pay,
                    child: _loading
                        ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text("Xác nhận thanh toán"),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ✅ Preview subtotal theo selection
  Future<Map<String, int>> _buildPreviewTotals() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return {'subTotal': widget.total};

    try {
      final selected = _selectedSet;
      final cartAll = await _repo.getCartOnce(u.uid);
      final cart = cartAll.where((e) => selected.contains(e.bookId)).toList();
      if (cart.isEmpty) return {'subTotal': 0};

      final bookIds = cart.map((e) => e.bookId).toList();
      final books = await _repo.getBooksOnceByIds(bookIds);
      final bookMap = {for (final b in books) b.id: b};

      int subTotal = 0;
      for (final c in cart) {
        final b = bookMap[c.bookId];
        if (b == null) continue;
        final price = b.isPaid ? b.price : 0;
        final qty = b.isPaid ? 1 : c.qty;
        subTotal += price * qty;
      }
      return {'subTotal': subTotal};
    } catch (_) {
      return {'subTotal': widget.total};
    }
  }
}
