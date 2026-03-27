import 'package:flutter/material.dart';

import 'library_screen.dart';
import 'my_library_screen.dart';
import 'cart_screen.dart';
import 'ai_chat_screen.dart';
import 'user_profile_screen.dart';

class UserShell extends StatefulWidget {
  const UserShell({super.key});

  @override
  State<UserShell> createState() => _UserShellState();
}

class _UserShellState extends State<UserShell> {
  int _index = 0;

  // Giữ pages 1 lần, đừng tạo lại trong build
  final List<Widget> _pages = const [
    LibraryScreen(),     // Trang chủ
    MyLibraryScreen(),   // Kho đã mua
    CartScreen(),
    AiChatScreen(),
    UserProfileScreen(),
  ];

  // Pastel đồng bộ
  static const _bg = Color(0xFFF6F8FF);
  static const _stroke = Color(0xFFE6EAF2);
  static const _blue1 = Color(0xFF6EA8FF);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: IndexedStack(index: _index, children: _pages),

      // ✅ đẹp hơn: nền + bo góc + shadow nhẹ + indicator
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
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home_rounded),
                    label: "Trang chủ",
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.menu_book_outlined),
                    selectedIcon: Icon(Icons.menu_book_rounded),
                    label: "Kho sách",
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.shopping_cart_outlined),
                    selectedIcon: Icon(Icons.shopping_cart_rounded),
                    label: "Giỏ hàng",
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.auto_awesome_outlined),
                    selectedIcon: Icon(Icons.auto_awesome_rounded),
                    label: "AI",
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.person_outline),
                    selectedIcon: Icon(Icons.person_rounded),
                    label: "Tài khoản",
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
