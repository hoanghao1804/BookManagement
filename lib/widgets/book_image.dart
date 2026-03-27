// lib/widgets/book_image.dart
import 'dart:convert';
import 'package:flutter/material.dart';

class BookImage extends StatelessWidget {
  final String? src;
  final double borderRadius;
  final BoxFit fit;

  const BookImage({
    super.key,
    required this.src,
    this.borderRadius = 16,
    this.fit = BoxFit.cover,
  });

  bool get _isDataUrl => (src ?? "").trim().startsWith("data:image");

  @override
  Widget build(BuildContext context) {
    final s = (src ?? "").trim();

    Widget child;

    if (s.isEmpty) {
      child = Container(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: const Center(child: Icon(Icons.menu_book, size: 40)),
      );
    } else if (_isDataUrl) {
      // data:image/...;base64,xxxx
      final base64Part = s.split(",").length > 1 ? s.split(",")[1] : "";
      final bytes = base64Decode(base64Part);
      child = Image.memory(
        bytes,
        fit: fit,
        filterQuality: FilterQuality.high,
      );
    } else {
      child = Image.network(
        s,
        fit: fit,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, __, ___) => Container(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: const Center(child: Icon(Icons.broken_image, size: 40)),
        ),
        loadingBuilder: (context, w, p) {
          if (p == null) return w;
          return Container(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: const Center(child: CircularProgressIndicator()),
          );
        },
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: child,
    );
  }
}
