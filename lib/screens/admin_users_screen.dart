import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/role_service.dart';
import '../services/user_repository.dart';
import 'admin_user_detail_screen.dart';

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final _userRepo = UserRepository();
  final _role = RoleService();

  final _searchCtrl = TextEditingController();
  String _q = '';

  // Pastel đồng bộ
  static const _bg = Color(0xFFF6F8FF);
  static const _stroke = Color(0xFFE6EAF2);
  static const _blue1 = Color(0xFF6EA8FF);
  static const _danger = Color(0xFFE74C3C);

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _initial(String nameOrEmail) {
    final s = nameOrEmail.trim();
    if (s.isEmpty) return '?';
    return s.characters.first.toUpperCase();
  }

  Future<void> _confirmDelete({
    required BuildContext context,
    required AppUser u,
    required bool isAdmin,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Xoá người dùng?"),
        content: Text(
          "Bạn chắc chắn muốn xoá:\n\n${u.displayName}\n${u.email}\n\nKhông hoàn tác được đâu 😭",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Huỷ"),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Xoá"),
          ),
        ],
      ),
    );

    if (ok != true) return;

    try {
      await _userRepo.deleteUser(u.uid);
      if (isAdmin) {
        await _role.setAdmin(uid: u.uid, value: false);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Đã xoá user.")),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Xoá thất bại. Check quyền/Firestore rules nhé.")),
      );
    }
  }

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

  void _openDetail(AppUser u, bool isAdmin) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AdminUserDetailScreen(user: u, isAdmin: isAdmin),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _bg,
      child: StreamBuilder<List<AppUser>>(
        stream: _userRepo.watchUsers(),
        builder: (context, snap) {
          final users = snap.data ?? const <AppUser>[];

          return StreamBuilder<Set<String>>(
            stream: _role.watchAdmins(),
            builder: (context, adminSnap) {
              final admins = adminSnap.data ?? <String>{};

              if (users.isEmpty) {
                return const Center(child: Text("Chưa có user nào."));
              }

              final q = _q.trim().toLowerCase();
              final filtered = q.isEmpty
                  ? users
                  : users.where((u) {
                      final name = u.displayName.toLowerCase();
                      final email = u.email.toLowerCase();
                      final uid = u.uid.toLowerCase();
                      return name.contains(q) || email.contains(q) || uid.contains(q);
                    }).toList();

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text(
                              "Danh sách người dùng",
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                            ),
                            const Spacer(),
                            _chip(
                              icon: Icons.people_outline,
                              text: "${filtered.length}/${users.length}",
                              fg: _blue1,
                              bg: _blue1.withOpacity(.12),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _searchCtrl,
                          onChanged: (v) => setState(() => _q = v),
                          decoration: InputDecoration(
                            hintText: "Tìm theo tên, email, UID...",
                            prefixIcon: const Icon(Icons.search_rounded),
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                      ],
                    ),
                  ),

                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final u = filtered[i];
                        final isAdmin = admins.contains(u.uid);

                        final displayName = u.displayName.trim().isEmpty
                            ? (u.email.split("@").first)
                            : u.displayName;

                        return Card(
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                            side: const BorderSide(color: _stroke),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () => _openDetail(u, isAdmin), // ✅ bấm vào xem chi tiết + số sách đã mua
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  CircleAvatar(
                                    radius: 22,
                                    backgroundColor: _blue1.withOpacity(.14),
                                    child: Text(
                                      _initial(displayName),
                                      style: const TextStyle(fontWeight: FontWeight.w900, color: _blue1),
                                    ),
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
                                                displayName,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                                              ),
                                            ),
                                            const Icon(Icons.chevron_right_rounded, color: Colors.black38),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          u.email,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w700),
                                        ),
                                        const SizedBox(height: 10),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          children: [
                                            _chip(
                                              icon: isAdmin ? Icons.verified_rounded : Icons.person_outline,
                                              text: isAdmin ? "Admin" : "User",
                                              fg: isAdmin ? const Color(0xFF2E7D32) : _blue1,
                                              bg: isAdmin ? const Color(0xFFE8F5E9) : _blue1.withOpacity(.12),
                                            ),
                                            _chip(
                                              icon: Icons.fingerprint_rounded,
                                              text: u.uid.length > 10 ? "${u.uid.substring(0, 10)}..." : u.uid,
                                              fg: Colors.black54,
                                              bg: const Color(0xFFF2F4F8),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),

                                  PopupMenuButton<String>(
                                    tooltip: "Tuỳ chọn",
                                    icon: const Icon(Icons.more_vert_rounded),
                                    onSelected: (v) async {
                                      if (v == "toggle") {
                                        try {
                                          await _role.setAdmin(uid: u.uid, value: !isAdmin);
                                          if (!mounted) return;
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(content: Text(isAdmin ? "Đã gỡ admin." : "Đã set admin.")),
                                          );
                                        } catch (_) {
                                          if (!mounted) return;
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(content: Text("Không đổi role được. Check rules nhé.")),
                                          );
                                        }
                                      }

                                      if (v == "delete") {
                                        await _confirmDelete(context: context, u: u, isAdmin: isAdmin);
                                      }

                                      if (v == "detail") {
                                        _openDetail(u, isAdmin);
                                      }
                                    },
                                    itemBuilder: (_) => [
                                      PopupMenuItem(
                                        value: "detail",
                                        child: Row(
                                          children: const [
                                            Icon(Icons.info_outline_rounded),
                                            SizedBox(width: 10),
                                            Text("Xem chi tiết"),
                                          ],
                                        ),
                                      ),
                                      PopupMenuItem(
                                        value: "toggle",
                                        child: Row(
                                          children: [
                                            Icon(isAdmin
                                                ? Icons.remove_moderator_rounded
                                                : Icons.admin_panel_settings_rounded),
                                            const SizedBox(width: 10),
                                            Text(isAdmin ? "Gỡ admin" : "Cho làm admin"),
                                          ],
                                        ),
                                      ),
                                      PopupMenuItem(
                                        value: "delete",
                                        child: Row(
                                          children: const [
                                            Icon(Icons.delete_outline_rounded, color: _danger),
                                            SizedBox(width: 10),
                                            Text("Xoá user", style: TextStyle(color: _danger)),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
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
