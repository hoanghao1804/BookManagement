import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../models/app_user.dart';
import '../models/order.dart';
import '../services/book_repository.dart';
import '../services/storage_service.dart';
import '../services/user_repository.dart';
import 'user_voucher_wallet_screen.dart';

// ✅ NEW
import 'purchased_books_screen.dart';

class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({super.key});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  final _userRepo = UserRepository();
  final _storage = StorageService();
  final _bookRepo = BookRepository();
  final _money = NumberFormat.decimalPattern('vi_VN');

  bool _uploading = false;

  // ===== Pastel palette =====
  static const _bg = Color(0xFFF6F8FF);
  static const _stroke = Color(0xFFE6EAF2);
  static const _blue1 = Color(0xFF6EA8FF);
  static const _blue2 = Color(0xFFBFD9FF);
  static const _danger = Color(0xFFE74C3C);

  // ===== Rank thresholds (VND) =====
  static const int _silverMax = 500000; // < 500k = Bạc
  static const int _goldMax = 1500000; // < 1.5M = Vàng, >= 1.5M = Kim cương

  String? _extFromPath(String path) {
    final i = path.lastIndexOf('.');
    if (i == -1 || i == path.length - 1) return null;
    return path.substring(i + 1).toLowerCase();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  // TODO: map role thật từ DB nếu có
  String _roleOfUser(User u) => "user";

  ({String name, Color fg, Color bg, IconData icon, int nextTarget}) _rankFromSpent(int spent) {
    if (spent < _silverMax) {
      return (
        name: "Bạc",
        fg: const Color(0xFF5B6472),
        bg: const Color(0xFFEFF2F7),
        icon: Icons.workspace_premium_outlined,
        nextTarget: _silverMax,
      );
    }
    if (spent < _goldMax) {
      return (
        name: "Vàng",
        fg: const Color(0xFF8A6A00),
        bg: const Color(0xFFFFF3CC),
        icon: Icons.emoji_events_outlined,
        nextTarget: _goldMax,
      );
    }
    return (
      name: "Kim cương",
      fg: const Color(0xFF4A2CC7),
      bg: const Color(0xFFE9E4FF),
      icon: Icons.diamond_outlined,
      nextTarget: spent,
    );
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

  // ✅ UPDATED: thêm onTap để card bấm được
  Widget _statCard({
    required IconData icon,
    required String label,
    required String value,
    Color? tint,
    VoidCallback? onTap,
  }) {
    final c = tint ?? _blue1;

    final cardChild = Card(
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
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: c.withOpacity(.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _stroke),
              ),
              child: Icon(icon, color: c),
            ),
            const SizedBox(height: 10),
            Text(label, style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w700, fontSize: 12)),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            if (onTap != null) ...[
              const SizedBox(height: 6),
              const Text(
                "Nhấn để xem",
                style: TextStyle(fontSize: 11, color: Colors.black45, fontWeight: FontWeight.w700),
              ),
            ],
          ],
        ),
      ),
    );

    return Expanded(
      child: onTap == null
          ? cardChild
          : InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: onTap,
              child: cardChild,
            ),
    );
  }

  Future<void> _changeAvatar() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return;

    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (picked == null) return;

    setState(() => _uploading = true);

    try {
      final bytes = await picked.readAsBytes();
      final ext = _extFromPath(picked.path);

      final url = await _storage.uploadUserAvatar(
        uid: u.uid,
        bytes: bytes,
        ext: ext,
      );

      await u.updatePhotoURL(url);

      await _userRepo.upsert(
        AppUser(
          uid: u.uid,
          email: u.email ?? "",
          displayName: (u.displayName?.isNotEmpty == true) ? u.displayName! : ((u.email ?? "").split("@").first),
          createdAt: DateTime.now().toIso8601String(),
          avatarUrl: url,
        ),
      );

      if (!mounted) return;
      _toast("Đã cập nhật ảnh.");
      setState(() {});
    } catch (e) {
      if (!mounted) return;
      _toast("Lỗi: $e");
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _changePasswordWithOldPassword() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return;

    final hasPasswordProvider = u.providerData.any((p) => p.providerId == 'password');
    if (!hasPasswordProvider) {
      _toast("Tài khoản Google đổi mật khẩu bên Google.");
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ChangePasswordDialog(user: u),
    );

    if (!mounted) return;
    if (ok == true) _toast("Đổi mật khẩu thành công.");
  }

  void _openDetailsSheet({required User u, required String role}) {
    final ctrl = TextEditingController(
      text: (u.displayName?.isNotEmpty == true) ? u.displayName! : ((u.email ?? "user").split("@").first),
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) {
        return Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 8,
            bottom: 16 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text("Chi tiết tài khoản", style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: ctrl,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: "Tên hiển thị",
                  filled: true,
                  fillColor: Colors.white,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: _stroke),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: _blue1.withOpacity(.75), width: 1.2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: const BorderSide(color: _stroke),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.fingerprint),
                        title: const Text("UID", style: TextStyle(fontWeight: FontWeight.w900)),
                        subtitle: Text(u.uid),
                        trailing: IconButton(
                          tooltip: "Copy",
                          onPressed: () async {
                            await Clipboard.setData(ClipboardData(text: u.uid));
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text("Đã copy UID.")),
                              );
                            }
                          },
                          icon: const Icon(Icons.copy_rounded),
                        ),
                      ),
                      const Divider(height: 18),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.admin_panel_settings_outlined),
                        title: const Text("Role", style: TextStyle(fontWeight: FontWeight.w900)),
                        subtitle: Text(role),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        side: const BorderSide(color: _stroke),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: const Text("Đóng", style: TextStyle(fontWeight: FontWeight.w900)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: _blue1,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: () async {
                        final name = ctrl.text.trim();
                        if (name.isEmpty) return;

                        try {
                          await u.updateDisplayName(name);

                          await _userRepo.upsert(
                            AppUser(
                              uid: u.uid,
                              email: u.email ?? "",
                              displayName: name,
                              createdAt: DateTime.now().toIso8601String(),
                              avatarUrl: u.photoURL ?? "",
                            ),
                          );

                          if (!context.mounted) return;
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text("Đã đổi tên.")),
                          );
                          setState(() {});
                        } catch (e) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text("Lỗi: $e")),
                          );
                        }
                      },
                      child: const Text("Lưu", style: TextStyle(fontWeight: FontWeight.w900)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _miniActionButton({
    required IconData icon,
    required String label,
    required Color bg,
    required Color fg,
    required VoidCallback? onTap,
    bool loading = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 104,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (loading) ...[
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              ),
            ] else ...[
              Icon(icon, size: 18, color: fg),
            ],
            const SizedBox(width: 8),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(label, style: TextStyle(fontWeight: FontWeight.w900, color: fg)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) {
      return const Scaffold(body: SafeArea(child: Center(child: Text("Chưa đăng nhập."))));
    }

    final isPasswordUser = u.providerData.any((p) => p.providerId == 'password');
    final displayName = (u.displayName?.isNotEmpty == true) ? u.displayName! : (u.email ?? "user");
    final role = _roleOfUser(u);

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        elevation: 0,
        foregroundColor: Colors.white,
        title: const Text("Thông tin", style: TextStyle(fontWeight: FontWeight.w900)),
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
      body: SafeArea(
        child: StreamBuilder<List<Order>>(
          stream: _bookRepo.watchOrdersByUser(u.uid),
          builder: (context, snap) {
            final orders = snap.data ?? const <Order>[];
            final orderCount = orders.length;
            final totalSpent = orders.fold<int>(0, (sum, o) => sum + o.total);

            final rank = _rankFromSpent(totalSpent);

            final showProgress = totalSpent < _goldMax;
            final nextTarget = rank.nextTarget;
            final progress = showProgress && nextTarget > 0 ? (totalSpent / nextTarget).clamp(0.0, 1.0) : 1.0;

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // ===== Top profile card =====
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: const BorderSide(color: _stroke),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Stack(
                          children: [
                            CircleAvatar(
                              radius: 34,
                              backgroundImage:
                                  (u.photoURL != null && u.photoURL!.isNotEmpty) ? NetworkImage(u.photoURL!) : null,
                              child: (u.photoURL == null || u.photoURL!.isEmpty)
                                  ? const Icon(Icons.person_outline)
                                  : null,
                            ),
                          ],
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
                                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                u.email ?? "",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.black54),
                              ),
                              const SizedBox(height: 10),
                              _pill(
                                text: "Rank: ${rank.name}",
                                bg: rank.bg,
                                fg: rank.fg,
                                icon: rank.icon,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _miniActionButton(
                              icon: Icons.photo_camera_outlined,
                              label: "Ảnh",
                              bg: const Color(0xFF24307A),
                              fg: Colors.white,
                              onTap: _uploading ? null : _changeAvatar,
                              loading: _uploading,
                            ),
                            const SizedBox(height: 10),
                            _miniActionButton(
                              icon: Icons.info_outline,
                              label: "Chi tiết",
                              bg: _blue1,
                              fg: Colors.white,
                              onTap: () => _openDetailsSheet(u: u, role: role),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // ===== Stats =====
                Row(
                  children: [
                    // ✅ NEW: bấm vào "Đơn đã mua" -> mở sách đã mua
                    _statCard(
                      icon: Icons.shopping_bag_outlined,
                      label: "Đơn đã mua",
                      value: "$orderCount",
                      tint: _blue1,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PurchasedBooksScreen(uid: u.uid),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 10),
                    _statCard(
                      icon: Icons.payments_outlined,
                      label: "Tổng chi",
                      value: "${_money.format(totalSpent)}đ",
                      tint: rank.fg,
                    ),
                  ],
                ),

                if (showProgress) ...[
                  const SizedBox(height: 10),
                  Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: const BorderSide(color: _stroke),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Tiến độ lên hạng",
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900),
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 10,
                              backgroundColor: _blue2.withOpacity(.35),
                              valueColor: const AlwaysStoppedAnimation<Color>(_blue1),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            "Còn ${_money.format((nextTarget - totalSpent).clamp(0, nextTarget))}đ để lên hạng tiếp theo.",
                            style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 12),

                // ===== Kho voucher =====
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: const BorderSide(color: _stroke),
                  ),
                  child: ListTile(
                    leading: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: _blue1.withOpacity(.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _stroke),
                      ),
                      child: const Icon(Icons.local_offer_outlined, color: _blue1),
                    ),
                    title: const Text("Kho voucher", style: TextStyle(fontWeight: FontWeight.w900)),
                    subtitle: const Text("Lưu voucher để chọn nhanh khi thanh toán"),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const UserVoucherWalletScreen()),
                      );
                    },
                  ),
                ),

                const SizedBox(height: 12),

                // ===== Change password =====
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: const BorderSide(color: _stroke),
                  ),
                  child: ListTile(
                    leading: const Icon(Icons.lock_reset),
                    title: const Text("Đổi mật khẩu", style: TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text(isPasswordUser ? "Thay đổi mật khẩu" : "Tài khoản Google đổi mật khẩu ở Google"),
                    onTap: isPasswordUser ? _changePasswordWithOldPassword : null,
                  ),
                ),

                const SizedBox(height: 12),

                // ===== Lịch sử đặt hàng =====
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: const BorderSide(color: _stroke),
                  ),
                  child: Theme(
                    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      initiallyExpanded: false,
                      tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                      title: const Text(
                        "Lịch sử đặt hàng",
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                      ),
                      trailing: _pill(
                        text: "$orderCount đơn",
                        bg: _blue1.withOpacity(.12),
                        fg: _blue1,
                        icon: Icons.receipt_long_outlined,
                      ),
                      children: [
                        if (orders.isEmpty)
                          const Align(
                            alignment: Alignment.centerLeft,
                            child: Text("Chưa có đơn nào."),
                          )
                        else
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 260),
                            child: ListView.separated(
                              shrinkWrap: true,
                              itemCount: orders.length,
                              separatorBuilder: (_, __) => const Divider(height: 18),
                              itemBuilder: (_, i) {
                                final o = orders[i];

                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            "Đơn #${o.id.substring(0, 6)}",
                                            style: const TextStyle(fontWeight: FontWeight.w900),
                                          ),
                                          const SizedBox(height: 4),
                                          Text("Ngày: ${o.createdAt}", style: const TextStyle(color: Colors.black54)),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text("${_money.format(o.total)}đ", style: const TextStyle(fontWeight: FontWeight.w900)),
                                        const SizedBox(height: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                          decoration: BoxDecoration(
                                            color: _blue1.withOpacity(.12),
                                            borderRadius: BorderRadius.circular(999),
                                            border: Border.all(color: _stroke),
                                          ),
                                          child: Text(
                                            o.status,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 12,
                                              color: _blue1,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // ===== Logout =====
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _danger.withOpacity(.12),
                      foregroundColor: _danger,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: () async {
                      await FirebaseAuth.instance.signOut();
                    },
                    icon: const Icon(Icons.logout),
                    label: const Text("Đăng xuất", style: TextStyle(fontWeight: FontWeight.w900)),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

// ==============================
// Dialog đổi mật khẩu
// ==============================
class _ChangePasswordDialog extends StatefulWidget {
  final User user;
  const _ChangePasswordDialog({required this.user});

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _oldCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _new2Ctrl = TextEditingController();

  bool _o1 = true, _o2 = true, _o3 = true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _oldCtrl.dispose();
    _newCtrl.dispose();
    _new2Ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final oldPass = _oldCtrl.text;
    final newPass = _newCtrl.text;
    final newPass2 = _new2Ctrl.text;

    setState(() => _error = null);

    if (oldPass.isEmpty || newPass.isEmpty || newPass2.isEmpty) {
      setState(() => _error = "Nhập đủ 3 ô giùm.");
      return;
    }
    if (newPass.length < 6) {
      setState(() => _error = "Mật khẩu mới phải từ 6 ký tự.");
      return;
    }
    if (newPass != newPass2) {
      setState(() => _error = "Xác nhận mật khẩu mới không khớp.");
      return;
    }

    setState(() => _saving = true);

    try {
      final email = widget.user.email;
      if (email == null || email.isEmpty) throw Exception("Tài khoản không có email.");

      final cred = EmailAuthProvider.credential(email: email, password: oldPass);

      await widget.user.reauthenticateWithCredential(cred);
      await widget.user.updatePassword(newPass);

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on FirebaseAuthException catch (e) {
      String msg;
      switch (e.code) {
        case 'wrong-password':
          msg = "Mật khẩu cũ sai.";
          break;
        case 'weak-password':
          msg = "Mật khẩu mới quá yếu.";
          break;
        case 'requires-recent-login':
          msg = "Phiên đăng nhập đã cũ, đăng nhập lại rồi thử.";
          break;
        default:
          msg = e.message ?? "Đổi mật khẩu thất bại.";
      }
      if (mounted) setState(() => _error = msg);
    } catch (e) {
      if (mounted) setState(() => _error = "Có lỗi: $e");
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text("Đổi mật khẩu"),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _oldCtrl,
              obscureText: _o1,
              decoration: InputDecoration(
                labelText: "Mật khẩu cũ",
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _o1 = !_o1),
                  icon: Icon(_o1 ? Icons.visibility : Icons.visibility_off),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _newCtrl,
              obscureText: _o2,
              decoration: InputDecoration(
                labelText: "Mật khẩu mới",
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _o2 = !_o2),
                  icon: Icon(_o2 ? Icons.visibility : Icons.visibility_off),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _new2Ctrl,
              obscureText: _o3,
              decoration: InputDecoration(
                labelText: "Xác nhận mật khẩu mới",
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _o3 = !_o3),
                  icon: Icon(_o3 ? Icons.visibility : Icons.visibility_off),
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(_error!, style: const TextStyle(color: Colors.redAccent)),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text("Huỷ"),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text("Xác nhận"),
        ),
      ],
    );
  }
}
