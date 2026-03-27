import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'login_screen.dart';
import 'admin_books_screen.dart';
import 'admin_categories_screen.dart';
import 'admin_users_screen.dart';
import 'admin_orders_screen.dart';
import 'admin_dashboard_screen.dart';
import 'admin_vouchers_screen.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _index = 0;

  // ✅ Pages = 6 => NavigationBar cũng phải = 6 destinations
  late final List<Widget> _pages = const [
    AdminBooksScreen(),
    AdminCategoriesScreen(),
    AdminUsersScreen(),
    AdminOrdersScreen(),
    AdminVouchersScreen(),
    AdminDashboardScreen(),
  ];

  static const List<String> _titles = [
    "Sách",
    "Thể loại",
    "Người dùng",
    "Đơn",
    "Voucher",
    "Thống kê",
  ];

  // ===== Pastel palette đồng bộ =====
  static const _bg = Color(0xFFF6F8FF);
  static const _stroke = Color(0xFFE6EAF2);
  static const _blue1 = Color(0xFF6EA8FF);
  static const _blue2 = Color(0xFFBFD9FF);

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        elevation: 0,
        foregroundColor: Colors.white,
        title: Text(
          _titles[_index],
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
        actions: [
          IconButton(
            tooltip: "Đăng xuất",
            onPressed: _logout,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),

      // ✅ để không rebuild mất state khi chuyển tab
      body: IndexedStack(
        index: _index,
        children: _pages,
      ),

      // ✅ NavigationBar đẹp hơn (bo tròn + shadow + indicator pastel)
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          decoration: BoxDecoration(
            color: _bg,
            border: const Border(top: BorderSide(color: _stroke)),
            boxShadow: [
              BoxShadow(
                blurRadius: 18,
                offset: const Offset(0, -10),
                color: Colors.black.withOpacity(0.06),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: NavigationBarTheme(
              data: NavigationBarThemeData(
                backgroundColor: Colors.white,
                elevation: 0,
                height: 66,
                indicatorColor: _blue1.withOpacity(.18),
                labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((states) {
                  final selected = states.contains(WidgetState.selected);
                  return TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
                    color: selected ? _blue1 : Colors.black54,
                  );
                }),
                iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((states) {
                  final selected = states.contains(WidgetState.selected);
                  return IconThemeData(
                    size: 22,
                    color: selected ? _blue1 : Colors.black54,
                  );
                }),
              ),
              child: NavigationBar(
                selectedIndex: _index,
                onDestinationSelected: (i) => setState(() => _index = i),
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.library_books_outlined),
                    selectedIcon: Icon(Icons.library_books_rounded),
                    label: "Sách",
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.category_outlined),
                    selectedIcon: Icon(Icons.category_rounded),
                    label: "Thể loại",
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.people_outline),
                    selectedIcon: Icon(Icons.people_rounded),
                    label: "User",
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.receipt_long_outlined),
                    selectedIcon: Icon(Icons.receipt_long_rounded),
                    label: "Đơn",
                  ),

                  // ✅ NEW: Voucher destination (bắt buộc có vì _pages có Voucher)
                  NavigationDestination(
                    icon: Icon(Icons.discount_outlined),
                    selectedIcon: Icon(Icons.discount_rounded),
                    label: "Voucher",
                  ),

                  NavigationDestination(
                    icon: Icon(Icons.query_stats_outlined),
                    selectedIcon: Icon(Icons.query_stats_rounded),
                    label: "Thống kê",
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
