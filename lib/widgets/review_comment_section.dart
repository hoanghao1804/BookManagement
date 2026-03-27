// lib/widgets/review_comment_section.dart
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/book_comment.dart';
import '../services/comment_repository.dart';

class ReviewCommentSection extends StatefulWidget {
  final String bookId;

  /// Nếu user chưa mua/không cho tương tác => false (vẫn xem list)
  final bool canInteract;

  /// UI thống kê rating (avg + count) của code cũ
  final Widget ratingSummaryWidget;

  /// List review của code cũ
  final Widget reviewListWidget;

  /// Gửi đánh giá: stars (1..5), text
  final Future<void> Function(int stars, String text) onSubmitReview;

  const ReviewCommentSection({
    super.key,
    required this.bookId,
    required this.canInteract,
    required this.ratingSummaryWidget,
    required this.reviewListWidget,
    required this.onSubmitReview,
  });

  @override
  State<ReviewCommentSection> createState() => _ReviewCommentSectionState();
}

class _ReviewCommentSectionState extends State<ReviewCommentSection> {
  final _cmtRepo = CommentRepository();

  /// 0 = review, 1 = comment
  int _mode = 0;

  // review
  int _stars = 0;
  final _reviewCtrl = TextEditingController();

  // comment root
  final _commentCtrl = TextEditingController();

  // collapse replies by rootId
  final Map<String, bool> _expanded = {};

  // ===== pastel palette đồng bộ =====
  static const _stroke = Color(0xFFE6EAF2);
  static const _blue1 = Color(0xFF6EA8FF);
  static const _danger = Color(0xFFE74C3C);
  static const _bgSoft = Color(0xFFF6F8FF);

  @override
  void dispose() {
    _reviewCtrl.dispose();
    _commentCtrl.dispose();
    super.dispose();
  }

  String _safeName(User u) {
    final dn = (u.displayName ?? '').trim();
    if (dn.isNotEmpty) return dn;

    final email = (u.email ?? '').trim();
    if (email.isEmpty) return 'user';
    return email.split('@').first;
  }

  Widget _lockedBanner() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _bgSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _stroke),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lock_outline_rounded, color: _danger),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              "Bạn cần mua sách mới đánh giá và bình luận được nha.",
              style: TextStyle(fontWeight: FontWeight.w800, color: Colors.black87),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _sendReview() async {
    if (!widget.canInteract) return;

    final t = _reviewCtrl.text.trim();
    if (_stars <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Chọn số ⭐")),
      );
      return;
    }
    if (t.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Viết đánh giá nha 🙂")),
      );
      return;
    }

    await widget.onSubmitReview(_stars, t);

    if (!mounted) return;
    setState(() {
      _stars = 0;
      _reviewCtrl.clear();
      _mode = 0; // gửi xong ở lại tab Đánh giá
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Đã gửi đánh giá ✅")),
    );
  }

  Future<void> _sendRootComment() async {
    if (!widget.canInteract) return;

    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return;

    final body = _commentCtrl.text.trim();
    if (body.isEmpty) return;

    await _cmtRepo.add(
      bookId: widget.bookId,
      uid: u.uid,
      name: _safeName(u),
      body: body,
      parentId: null,
    );

    if (!mounted) return;
    setState(() => _commentCtrl.clear());
  }

  Future<void> _replyTo(String parentId) async {
    if (!widget.canInteract) return;

    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return;

    final ctrl = TextEditingController();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        final bottom = MediaQuery.of(ctx).viewInsets.bottom;
        return Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  "Trả lời",
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: ctrl,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: "Viết trả lời...",
                  filled: true,
                  fillColor: _bgSoft,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text("Huỷ"),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: _blue1,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text("Gửi"),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );

    if (ok != true) return;

    final body = ctrl.text.trim();
    if (body.isEmpty) return;

    await _cmtRepo.add(
      bookId: widget.bookId,
      uid: u.uid,
      name: _safeName(u),
      body: body,
      parentId: parentId,
    );

    if (!mounted) return;
    setState(() {
      _expanded[parentId] = true;
    });
  }

  Future<void> _deleteComment(BookComment c) async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return;
    if (c.uid != u.uid) return;
    if (c.deleted) return;

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Xoá bình luận?"),
        content: const Text("Bình luận sẽ chuyển sang trạng thái đã xoá."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Huỷ")),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text("Xoá")),
        ],
      ),
    );

    if (ok == true) {
      await _cmtRepo.softDelete(bookId: widget.bookId, commentId: c.id);
    }
  }

  Widget _starPicker() {
    return Row(
      children: List.generate(5, (i) {
        final v = i + 1;
        final on = v <= _stars;
        return IconButton(
          tooltip: "$v sao",
          onPressed: widget.canInteract ? () => setState(() => _stars = v) : null,
          icon: Icon(
            on ? Icons.star_rounded : Icons.star_outline_rounded,
            color: on ? Colors.amber : Colors.grey,
          ),
        );
      }),
    );
  }

  String _timeLabel(int ms) {
    if (ms <= 0) return "";
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    final now = DateTime.now();
    final diff = now.difference(dt);

    if (diff.inMinutes < 1) return "Vừa xong";
    if (diff.inMinutes < 60) return "${diff.inMinutes} phút trước";
    if (diff.inHours < 24) return "${diff.inHours} giờ trước";
    return "${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}";
  }

  Widget _pill({required String text, required IconData icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: _blue1.withOpacity(.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _stroke),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: _blue1),
          const SizedBox(width: 6),
          Text(text, style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }

  Widget _buildReviewPane() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("Đánh giá", style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        _starPicker(),
        const SizedBox(height: 6),
        TextField(
          controller: _reviewCtrl,
          enabled: widget.canInteract,
          maxLines: 3,
          decoration: InputDecoration(
            hintText: widget.canInteract ? "Viết đánh giá..." : "Mua sách để mở khoá đánh giá",
            filled: true,
            fillColor: _bgSoft,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _blue1,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            onPressed: widget.canInteract ? _sendReview : null,
            child: const Text("Gửi đánh giá", style: TextStyle(fontWeight: FontWeight.w900)),
          ),
        ),
        const SizedBox(height: 12),

        widget.ratingSummaryWidget,
        const SizedBox(height: 12),
        widget.reviewListWidget,
      ],
    );
  }

  Widget _buildCommentPane() {
    final u = FirebaseAuth.instance.currentUser;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _commentCtrl,
          enabled: widget.canInteract,
          decoration: InputDecoration(
            hintText: widget.canInteract ? "Viết bình luận công khai..." : "Mua sách để mở khoá bình luận",
            filled: true,
            fillColor: _bgSoft,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
            suffixIcon: IconButton(
              onPressed: (widget.canInteract && u != null) ? _sendRootComment : null,
              icon: const Icon(Icons.send_rounded),
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text("Bình luận công khai", style: TextStyle(fontWeight: FontWeight.w900)),
        const SizedBox(height: 10),

        StreamBuilder<List<BookComment>>(
          stream: _cmtRepo.watchByBook(widget.bookId),
          builder: (context, snap) {
            final all = snap.data ?? const <BookComment>[];

            final visibleAll = all.where((c) => !c.deleted).toList();
            final rootCount = visibleAll.where((c) => c.parentId == null).length;

            final byParent = <String?, List<BookComment>>{};
            for (final c in all) {
              byParent.putIfAbsent(c.parentId, () => <BookComment>[]).add(c);
            }
            for (final k in byParent.keys) {
              byParent[k]!.sort((a, b) => a.createdAt.compareTo(b.createdAt));
            }

            Widget node(BookComment c, int depth) {
              final indent = min(depth * 16.0, 48.0);

              final canDelete = (u != null && c.uid == u.uid && !c.deleted);
              final body = c.deleted ? "Bình luận đã bị xoá." : c.body;

              return Container(
                margin: EdgeInsets.fromLTRB(indent, 8, 0, 0),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _stroke),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: _blue1.withOpacity(.12),
                      child: const Icon(Icons.person_outline, size: 18, color: _blue1),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  c.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w900),
                                ),
                              ),
                              Text(
                                _timeLabel(c.createdAt),
                                style: const TextStyle(fontSize: 12, color: Colors.black54),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            body,
                            style: TextStyle(
                              color: c.deleted ? Colors.black45 : Colors.black87,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              TextButton.icon(
                                onPressed: (widget.canInteract && !c.deleted) ? () => _replyTo(c.id) : null,
                                icon: const Icon(Icons.reply_rounded, size: 18),
                                label: const Text("Trả lời"),
                              ),
                              if (canDelete) ...[
                                const SizedBox(width: 6),
                                TextButton.icon(
                                  onPressed: () => _deleteComment(c),
                                  icon: const Icon(Icons.delete_outline_rounded, size: 18, color: _danger),
                                  label: const Text("Xoá", style: TextStyle(color: _danger)),
                                ),
                              ],
                            ],
                          )
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }

            Widget thread(BookComment root) {
              final direct = byParent[root.id] ?? const <BookComment>[];
              final expanded = _expanded[root.id] ?? false;
              const limit = 2;

              final shown = expanded ? direct : direct.take(limit).toList();
              final hiddenCount = direct.length - shown.length;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  node(root, 0),
                  for (final ch in shown) ...[
                    node(ch, 1),
                    for (final g in (byParent[ch.id] ?? const <BookComment>[])) node(g, 2),
                  ],
                  if (direct.length > limit)
                    Padding(
                      padding: const EdgeInsets.only(left: 52, top: 6),
                      child: TextButton(
                        onPressed: () => setState(() => _expanded[root.id] = !expanded),
                        child: Text(expanded ? "Thu gọn" : "Xem thêm $hiddenCount trả lời"),
                      ),
                    ),
                ],
              );
            }

            final roots = byParent[null] ?? const <BookComment>[];

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _pill(text: "$rootCount bình luận", icon: Icons.chat_bubble_outline_rounded),
                  ],
                ),
                const SizedBox(height: 10),
                if (roots.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text("Chưa có bình luận nào.", style: TextStyle(color: Colors.black54)),
                  )
                else
                  for (final r in roots) thread(r),
              ],
            );
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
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
            const Text("Đánh giá & bình luận", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            const SizedBox(height: 10),

            // ✅ Thông báo khóa nếu chưa mua
            if (!widget.canInteract) _lockedBanner(),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text("Đánh giá"),
                  selected: _mode == 0,
                  onSelected: (_) => setState(() => _mode = 0),
                ),
                ChoiceChip(
                  label: const Text("Bình luận"),
                  selected: _mode == 1,
                  onSelected: (_) => setState(() => _mode = 1),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // giữ 2 tab luôn mounted
            IndexedStack(
              index: _mode,
              children: [
                _buildReviewPane(),
                _buildCommentPane(),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
