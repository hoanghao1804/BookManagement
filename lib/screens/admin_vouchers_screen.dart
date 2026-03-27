import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/voucher.dart';
import '../services/voucher_repository.dart';
import '../services/notification_repository.dart';

class AdminVouchersScreen extends StatefulWidget {
  const AdminVouchersScreen({super.key});

  @override
  State<AdminVouchersScreen> createState() => _AdminVouchersScreenState();
}

class _AdminVouchersScreenState extends State<AdminVouchersScreen> {
  final _repo = VoucherRepository();
  final _money = NumberFormat.decimalPattern('vi_VN');

  final _searchCtrl = TextEditingController();
  int _filter = 0; // 0 all, 1 active, 2 inactive

  static const _bg = Color(0xFFF6FAFF);
  static const _blue1 = Color(0xFF2F80ED);
  static const _blue2 = Color(0xFF56CCF2);
  static const _stroke = Color(0xFFE5E7EB);
  static const _danger = Color(0xFFE53935);

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openUpsertSheet({Voucher? editing}) async {
    final isEdit = editing != null;

    final codeCtrl = TextEditingController(text: editing?.code ?? "");
    final valueCtrl = TextEditingController(text: (editing?.value ?? 0).toString());
    final minCtrl = TextEditingController(text: (editing?.minOrder ?? 0).toString());
    final maxUsesCtrl = TextEditingController(text: (editing?.maxUses ?? 0).toString());

    String type = editing?.type ?? 'money'; // money | percent
    bool active = editing?.active ?? true;

    // ✅ mặc định tạo mới thì gửi thông báo
    bool sendNoti = !isEdit;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;

            InputDecoration deco(String label, {String? hint, IconData? icon}) {
              return InputDecoration(
                labelText: label,
                hintText: hint,
                prefixIcon: icon == null ? null : Icon(icon),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              );
            }

            Widget chipType(String key, String text, IconData icon) {
              final selected = type == key;
              return InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => setSheet(() => type = key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: selected ? const LinearGradient(colors: [_blue1, _blue2]) : null,
                    color: selected ? null : _bg,
                    border: Border.all(color: selected ? Colors.transparent : _stroke),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 18, color: selected ? Colors.white : Colors.black87),
                      const SizedBox(width: 8),
                      Text(
                        text,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: selected ? Colors.white : Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(16, 10, 16, 16 + bottomInset),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [_blue1, _blue2]),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(isEdit ? Icons.edit : Icons.add, color: Colors.white),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          isEdit ? "Sửa voucher" : "Tạo voucher",
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Code
                  TextField(
                    controller: codeCtrl,
                    enabled: !isEdit, // code = key, sửa dễ loạn
                    textCapitalization: TextCapitalization.characters,
                    decoration: deco("Mã voucher", icon: Icons.confirmation_number_outlined),
                  ),
                  const SizedBox(height: 12),

                  // Type
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      "Loại giảm",
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      chipType('money', "Giảm tiền", Icons.payments_outlined),
                      chipType('percent', "Giảm %", Icons.percent),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Value
                  TextField(
                    controller: valueCtrl,
                    keyboardType: TextInputType.number,
                    decoration: deco(
                      "Giá trị",
                      hint: type == 'percent' ? "VD: 10 (10%)" : "VD: 150000",
                      icon: type == 'percent' ? Icons.percent : Icons.payments_outlined,
                    ),
                  ),
                  const SizedBox(height: 12),

                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: minCtrl,
                          keyboardType: TextInputType.number,
                          decoration: deco("Đơn tối thiểu", hint: "0", icon: Icons.shopping_bag_outlined),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: maxUsesCtrl,
                          keyboardType: TextInputType.number,
                          decoration: deco("Số lượt dùng", hint: "0 = vô hạn", icon: Icons.group_outlined),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Active + Noti toggle
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _bg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _stroke),
                    ),
                    child: Column(
                      children: [
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: active,
                          onChanged: (v) => setSheet(() => active = v),
                          title: const Text("Kích hoạt voucher", style: TextStyle(fontWeight: FontWeight.w800)),
                          subtitle: Text(active ? "Voucher đang dùng được" : "Voucher đang tắt"),
                        ),
                        if (!isEdit) ...[
                          const Divider(height: 1),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            value: sendNoti,
                            onChanged: (v) => setSheet(() => sendNoti = v),
                            title: const Text("Gửi thông báo cho user", style: TextStyle(fontWeight: FontWeight.w800)),
                            subtitle: const Text("Thông báo đến người dùng 🔔"),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(ctx),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            side: const BorderSide(color: _stroke),
                          ),
                          child: const Text("Huỷ", style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: () async {
                            final code = codeCtrl.text.trim().toUpperCase();
                            if (code.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text("Nhập mã voucher đã.")),
                              );
                              return;
                            }

                            final value = int.tryParse(valueCtrl.text.trim()) ?? 0;
                            final minOrder = int.tryParse(minCtrl.text.trim()) ?? 0;
                            final maxUses = int.tryParse(maxUsesCtrl.text.trim()) ?? 0;

                            if (value <= 0) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text("Giá trị voucher phải > 0.")),
                              );
                              return;
                            }

                            final v = Voucher(
                              code: code,
                              type: type,
                              value: value,
                              minOrder: minOrder,
                              maxUses: maxUses,
                              usedCount: editing?.usedCount ?? 0,
                              active: active,
                            );

                            try {
                              await _repo.upsert(v);

                              // ✅ gửi thông báo cho toàn bộ user khi tạo voucher mới
                              if (!isEdit && sendNoti) {
                                final desc = type == 'percent'
                                    ? "Giảm ${value}%"
                                    : "Giảm ${_money.format(value)}đ";

                                final cond = minOrder > 0
                                    ? "Áp dụng đơn từ ${_money.format(minOrder)}đ"
                                    : "Áp dụng mọi đơn";

                                await NotificationRepository().pushToAllUsers(
                                  title: "Voucher mới 🎁",
                                  body: "Mã: $code\n$desc\n$cond\nVào Kho voucher để lưu nhé!",
                                  type: "voucher",
                                  refId: code,
                                );
                              }

                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(isEdit ? "Đã lưu ✅" : "Đã tạo voucher ✅")),
                                );
                              }
                              if (ctx.mounted) Navigator.pop(ctx);
                            } catch (e) {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text("Lỗi: $e")),
                                );
                              }
                            }
                          },
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: Text(isEdit ? "Lưu" : "Tạo", style: const TextStyle(fontWeight: FontWeight.w900)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _confirmDelete(String code) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Xoá voucher?"),
        content: Text("Xoá mã \"$code\" nha?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Huỷ")),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text("Xoá")),
        ],
      ),
    );
    if (ok == true) {
      await _repo.delete(code);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Đã xoá ✅")));
      }
    }
  }

  List<Voucher> _applyFilter(List<Voucher> items) {
    final q = _searchCtrl.text.trim().toUpperCase();

    var list = items;
    if (_filter == 1) list = list.where((e) => e.active).toList();
    if (_filter == 2) list = list.where((e) => !e.active).toList();

    if (q.isNotEmpty) {
      list = list.where((e) => e.code.toUpperCase().contains(q)).toList();
    }

    list.sort((a, b) => a.code.compareTo(b.code));
    return list;
  }

  Widget _pill({required String text, required Color bg, required Color fg, IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _stroke),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: 6),
          ],
          Text(text, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: fg)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,

      // ✅ FIX: XÓA appBar ở đây để tránh bị 2 thanh "Voucher"
      // Vì màn cha (tab/bottom nav) đã có AppBar rồi (cái có icon thoát).
      // appBar: AppBar(...),  <-- xoá nguyên khối này là hết double.

      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openUpsertSheet(),
        icon: const Icon(Icons.add),
        label: const Text("Tạo voucher"),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Search + filter
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Column(
                children: [
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: "Tìm theo mã",
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: _stroke),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: _blue1, width: 1.4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _filterChip(
                          text: "Tất cả",
                          selected: _filter == 0,
                          onTap: () => setState(() => _filter = 0),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _filterChip(
                          text: "Đang bật",
                          selected: _filter == 1,
                          onTap: () => setState(() => _filter = 1),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _filterChip(
                          text: "Đã tắt",
                          selected: _filter == 2,
                          onTap: () => setState(() => _filter = 2),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            Expanded(
              child: StreamBuilder<List<Voucher>>(
                stream: _repo.watchAll(),
                builder: (context, snap) {
                  final all = snap.data ?? const <Voucher>[];
                  final list = _applyFilter(all);

                  if (list.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Card(
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                            side: const BorderSide(color: _stroke),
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
                                    color: _blue1.withOpacity(.14),
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(color: _stroke),
                                  ),
                                  child: const Icon(Icons.confirmation_number_outlined, size: 34, color: _blue1),
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  "Chưa có voucher nào.",
                                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  "Tạo voucher” để thêm mã mới.",
                                  style: TextStyle(color: Colors.black54),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final v = list[i];
                      final desc = v.type == 'percent'
                          ? "Giảm ${v.value}%"
                          : "Giảm ${_money.format(v.value)}đ";

                      final cond = v.minOrder > 0
                          ? "Đơn tối thiểu: ${_money.format(v.minOrder)}đ"
                          : "Không yêu cầu đơn tối thiểu";

                      final uses = v.maxUses > 0 ? "${v.usedCount}/${v.maxUses}" : "${v.usedCount}/∞";

                      return Card(
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: const BorderSide(color: _stroke),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(colors: [_blue1, _blue2]),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Icon(Icons.confirmation_number_outlined, color: Colors.white),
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
                                            v.code,
                                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                                          ),
                                        ),
                                        _pill(
                                          text: v.active ? "Đang bật" : "Đã tắt",
                                          icon: v.active ? Icons.check_circle_outline : Icons.pause_circle_outline,
                                          bg: v.active ? _blue1.withOpacity(.12) : Colors.black12,
                                          fg: v.active ? _blue1 : Colors.black54,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(desc, style: const TextStyle(fontWeight: FontWeight.w800)),
                                    const SizedBox(height: 4),
                                    Text(cond, style: const TextStyle(color: Colors.black54)),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        _pill(
                                          text: "Lượt dùng: $uses",
                                          icon: Icons.group_outlined,
                                          bg: Colors.white,
                                          fg: Colors.black87,
                                        ),
                                        _pill(
                                          text: v.type == 'percent' ? "Percent" : "Money",
                                          icon: v.type == 'percent' ? Icons.percent : Icons.payments_outlined,
                                          bg: Colors.white,
                                          fg: Colors.black87,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Column(
                                children: [
                                  IconButton(
                                    tooltip: "Sửa",
                                    onPressed: () => _openUpsertSheet(editing: v),
                                    icon: const Icon(Icons.edit_outlined),
                                  ),
                                  IconButton(
                                    tooltip: "Xoá",
                                    onPressed: () => _confirmDelete(v.code),
                                    icon: const Icon(Icons.delete_outline, color: _danger),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterChip({required String text, required bool selected, required VoidCallback onTap}) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: selected ? const LinearGradient(colors: [_blue1, _blue2]) : null,
          color: selected ? null : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? Colors.transparent : _stroke),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontWeight: FontWeight.w900,
            color: selected ? Colors.white : Colors.black87,
          ),
        ),
      ),
    );
  }
}
