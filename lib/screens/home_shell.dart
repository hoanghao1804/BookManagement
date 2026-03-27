// lib/screens/home_shell.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/role_service.dart';
import 'admin_shell.dart';
import 'user_shell.dart';
import 'login_screen.dart';

class HomeShell extends StatelessWidget {
  const HomeShell({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        final u = snap.data;
        if (u == null) return const LoginScreen();

        return FutureBuilder<bool>(
          future: RoleService().isAdmin(),
          builder: (context, adminSnap) {
            if (!adminSnap.hasData) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            final isAdmin = adminSnap.data!;
            return isAdmin ? const AdminShell() : const UserShell();
          },
        );
      },
    );
  }
}
