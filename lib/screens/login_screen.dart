import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models/app_user.dart';
import '../services/user_repository.dart';
import 'home_shell.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();

  bool _isLogin = true;
  bool _loading = false;

  final _repo = UserRepository();

  static const _stroke = Color(0xFFE6EAF2);

  // ✅ màu “pha pha” nhạt
  static const _c1 = Color(0xFF7BB2FF);
  static const _c2 = Color(0xFFA9CFFF);
  static const _c3 = Color(0xFFBFD9FF);

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _pass.dispose();
    _pass2.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  String _mapAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'Không tìm thấy tài khoản.';
      case 'wrong-password':
        return 'Sai mật khẩu.';
      case 'invalid-email':
        return 'Email không hợp lệ.';
      case 'email-already-in-use':
        return 'Email đã được dùng.';
      case 'weak-password':
        return 'Mật khẩu quá yếu.';
      default:
        return e.message ?? 'Đăng nhập/đăng ký thất bại.';
    }
  }

  Future<void> _upsertCurrentUser(User user, {String? displayName}) async {
    final name = (displayName ?? user.displayName ?? '').trim();
    final appUser = AppUser(
      uid: user.uid,
      email: user.email ?? '',
      displayName: name.isEmpty ? 'Người dùng' : name,
      avatarUrl: user.photoURL,
      createdAt: DateTime.now().toIso8601String(),
    );
    await _repo.upsert(appUser);
  }

  Future<void> _loginEmail() async {
    final email = _email.text.trim();
    final pass = _pass.text;

    if (email.isEmpty || pass.isEmpty) {
      _toast('Nhập email và mật khẩu giùm.');
      return;
    }

    setState(() => _loading = true);
    try {
      final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: pass,
      );

      final user = cred.user;
      if (user != null) {
        await _upsertCurrentUser(user);
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const HomeShell()),
        );
      }
    } on FirebaseAuthException catch (e) {
      _toast(_mapAuthError(e));
    } catch (e) {
      _toast('Có lỗi: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _registerEmail() async {
    final name = _name.text.trim();
    final email = _email.text.trim();
    final pass = _pass.text;
    final pass2 = _pass2.text;

    if (name.isEmpty) {
      _toast('Bạn quên nhập họ và tên rồi.');
      return;
    }
    if (email.isEmpty || pass.isEmpty) {
      _toast('Nhập email và mật khẩu giùm.');
      return;
    }
    if (pass.length < 6) {
      _toast('Mật khẩu phải từ 6 ký tự.');
      return;
    }
    if (pass != pass2) {
      _toast('Xác nhận mật khẩu không khớp.');
      return;
    }

    setState(() => _loading = true);
    try {
      final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: pass,
      );

      final user = cred.user;
      if (user != null) {
        await user.updateDisplayName(name);
        await _upsertCurrentUser(user, displayName: name);

        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const HomeShell()),
        );
      }
    } on FirebaseAuthException catch (e) {
      _toast(_mapAuthError(e));
    } catch (e) {
      _toast('Có lỗi: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loginGoogle() async {
    setState(() => _loading = true);
    try {
      final googleUser = await GoogleSignIn().signIn();
      if (googleUser == null) {
        setState(() => _loading = false);
        return;
      }

      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCred = await FirebaseAuth.instance.signInWithCredential(credential);
      final user = userCred.user;
      if (user != null) {
        await _upsertCurrentUser(user);
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const HomeShell()),
        );
      }
    } on FirebaseAuthException catch (e) {
      _toast(_mapAuthError(e));
    } catch (e) {
      _toast('Có lỗi: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  InputDecoration _dec({
    required String label,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _stroke),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: _c1.withOpacity(.85), width: 1.2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = _isLogin ? 'Đăng nhập' : 'Đăng ký';
    final subtitle = _isLogin
        ? 'Đăng nhập để tiếp tục sử dụng ứng dụng'
        : 'Tạo tài khoản mới để bắt đầu';

    return Scaffold(
      body: Stack(
        children: [
          // ✅ Nền “pha pha” + blob mềm
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [_c1, _c2, _c3],
                  stops: [0.05, 0.55, 0.98],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    right: -80,
                    top: -90,
                    child: Container(
                      width: 260,
                      height: 260,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(.18),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  Positioned(
                    right: -30,
                    top: 70,
                    child: Container(
                      width: 180,
                      height: 180,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(.12),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  Positioned(
                    left: -90,
                    bottom: -110,
                    child: Container(
                      width: 280,
                      height: 280,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(.10),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 28, 18, 26),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // ✅ Header cân hơn: center + chữ to
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Column(
                          children: [
                            Text(
                              title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 34,
                                height: 1.05,
                              ),
                            ),
                            const SizedBox(height: 10),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 320),
                              child: Text(
                                subtitle,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white.withOpacity(.95),
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  height: 1.25,
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),

                            // đường nhấn nhẹ cho “đủ sang”
                            Container(
                              height: 3,
                              width: 70,
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(.45),
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 18),

                      // ✅ Form card
                      Card(
                        elevation: 0,
                        color: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                          side: const BorderSide(color: _stroke),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (!_isLogin) ...[
                                TextField(
                                  controller: _name,
                                  textInputAction: TextInputAction.next,
                                  decoration: _dec(label: 'Họ và tên', icon: Icons.person_outline),
                                ),
                                const SizedBox(height: 12),
                              ],
                              TextField(
                                controller: _email,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                decoration: _dec(label: 'Email', icon: Icons.email_outlined),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _pass,
                                obscureText: true,
                                textInputAction: TextInputAction.done,
                                decoration: _dec(label: 'Mật khẩu', icon: Icons.lock_outline),
                              ),
                              if (!_isLogin) ...[
                                const SizedBox(height: 12),
                                TextField(
                                  controller: _pass2,
                                  obscureText: true,
                                  textInputAction: TextInputAction.done,
                                  decoration: _dec(label: 'Xác nhận mật khẩu', icon: Icons.lock_reset_outlined),
                                ),
                              ],
                              const SizedBox(height: 16),

                              SizedBox(
                                height: 52,
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: _c1,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                  ),
                                  onPressed: _loading
                                      ? null
                                      : () => _isLogin ? _loginEmail() : _registerEmail(),
                                  child: _loading
                                      ? const SizedBox(
                                          height: 18,
                                          width: 18,
                                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                        )
                                      : Text(
                                          _isLogin ? 'ĐĂNG NHẬP' : 'ĐĂNG KÝ',
                                          style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: .6),
                                        ),
                                ),
                              ),

                              if (_isLogin) ...[
                                const SizedBox(height: 12),
                                SizedBox(
                                  height: 52,
                                  child: OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(color: _stroke),
                                      backgroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                    ),
                                    onPressed: _loading ? null : _loginGoogle,
                                    icon: const Icon(Icons.g_mobiledata, size: 30, color: _c1),
                                    label: const Text(
                                      'Đăng nhập bằng Google',
                                      style: TextStyle(fontWeight: FontWeight.w800, color: Colors.black87),
                                    ),
                                  ),
                                ),
                              ],

                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    _isLogin ? 'Chưa có tài khoản? ' : 'Đã có tài khoản? ',
                                    style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w600),
                                  ),
                                  TextButton(
                                    onPressed: _loading ? null : () => setState(() => _isLogin = !_isLogin),
                                    child: Text(
                                      _isLogin ? 'Đăng ký ngay' : 'Đăng nhập',
                                      style: const TextStyle(fontWeight: FontWeight.w900, color: _c1),
                                    ),
                                  ),
                                ],
                              ),         
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
