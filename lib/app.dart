import 'package:flutter/material.dart';
import 'screens/splash_gate.dart';

class BookApp extends StatelessWidget {
  const BookApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Màu chủ đạo nhẹ nhàng, thư giãn hơn cho app sách
    const primarySeed    = Color(0xFF1A237E);     // Indigo đậm nhẹ → cảm giác sách cổ điển + hiện đại
    const secondarySeed  = Color(0xFF673AB7);     // Deep Purple → điểm nhấn
    const background     = Color(0xFFFAFBFF);     // Xám xanh rất nhạt, dễ chịu hơn F6F7FB
    const surface        = Color(0xFFFFFFFF);
    const cardSurface    = Color(0xFFFDFDFE);     // Card hơi sáng hơn bg một chút

    final colorScheme = ColorScheme.fromSeed(
      seedColor: primarySeed,
      brightness: Brightness.light,
      primary: primarySeed,
      secondary: secondarySeed,
      surface: surface,
      background: background,
      error: const Color(0xFFDC3545),
    );

    final theme = ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,

      // Nền tổng thể nhẹ nhàng, thư giãn khi đọc lâu
      scaffoldBackgroundColor: background,

      // AppBar trong suốt + shadow nhẹ khi scroll
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 1.5,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          color: colorScheme.onBackground,
        ),
      ),

      // Card hiện đại hơn: elevation nhẹ, viền mỏng hoặc không viền
      cardTheme: CardThemeData(
        color: cardSurface,
        elevation: 0.8,               // elevation rất nhẹ thay vì 0
        margin: const EdgeInsets.symmetric(horizontal: 0, vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        clipBehavior: Clip.antiAlias,
      ),

      // Input fields đẹp hơn, focus nổi bật
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: colorScheme.primary.withOpacity(0.7),
            width: 2,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFDC3545), width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFDC3545), width: 2),
        ),
        labelStyle: TextStyle(color: colorScheme.onSurfaceVariant),
      ),

      // Nút FilledButton nổi bật hơn
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          elevation: 1.5,
          shadowColor: colorScheme.primary.withOpacity(0.25),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.1,
          ),
        ),
      ),

      // OutlinedButton và TextButton
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: colorScheme.outline.withOpacity(0.7)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 22),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colorScheme.primary,
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
      ),

      // Typography – chữ đẹp và dễ đọc hơn cho app sách
      textTheme: TextTheme(
        displayMedium: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
          color: colorScheme.onBackground,
        ),
        headlineMedium: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
        titleLarge: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
        ),
        bodyLarge: const TextStyle(
          fontSize: 16,
          height: 1.48,
          letterSpacing: 0.15,
        ),
        bodyMedium: const TextStyle(
          fontSize: 14.5,
          height: 1.45,
        ),
        labelLarge: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
        ),
      ),

      // SnackBar đẹp hơn, floating kiểu hiện đại
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        backgroundColor: colorScheme.inverseSurface,
        actionTextColor: colorScheme.inversePrimary,
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      ),

      // Divider nhẹ nhàng hơn
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant.withOpacity(0.4),
        thickness: 1,
        space: 1,
      ),
    );

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Quản Lý Sách',
      theme: theme,
      // darkTheme: ... (nếu muốn hỗ trợ dark mode sau này)
      // themeMode: ThemeMode.light,
      home: const SplashGate(),
    );
  }
}