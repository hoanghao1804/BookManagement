// Folder: lib/screens
// File path: lib/screens/splash_gate.dart
// File name: splash_gate.dart
// Class: SplashGate
// Label: UI-Boot-Gate
// Mô tả: Gate authStateChanges -> HomeShell / LoginScreen.

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'login_screen.dart';
import 'home_shell.dart';

class SplashGate extends StatelessWidget {
  const SplashGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        if (!snap.hasData) return const LoginScreen();
        return const HomeShell();
      },
    );
  }
}
