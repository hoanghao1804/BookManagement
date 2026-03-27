import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

import '../models/book.dart';
import '../models/category.dart';
import '../services/ai_service.dart';
import '../services/book_repository.dart';
import '../services/category_repository.dart';

typedef ChatMsg = ({String role, String text});

class AiChatScreen extends StatefulWidget {
  const AiChatScreen({super.key});

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen>
    with AutomaticKeepAliveClientMixin {
  final _ai = AiService();
  final _repo = BookRepository();
  final _catRepo = CategoryRepository();

  final _input = TextEditingController();
  final _scroll = ScrollController();

  static final Map<String, List<ChatMsg>> _cacheByUid = <String, List<ChatMsg>>{};
  final List<ChatMsg> _msgs = <ChatMsg>[];

  // ✅ chỉ show action khi chắc chắn 1 cuốn
  final Map<int, String> _actionBookIdByMsgIndex = <int, String>{};

  bool _sending = false;
  String? _uid;

  static const _bg = Color(0xFFF6F8FF);
  static const _stroke = Color(0xFFE6EAF2);
  static const _blue1 = Color(0xFF6EA8FF);
  static const _blue2 = Color(0xFFBFD9FF);

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _uid = FirebaseAuth.instance.currentUser?.uid;
    final uid = _uid;
    if (uid != null && uid.isNotEmpty) {
      _msgs.addAll(List<ChatMsg>.from(_cacheByUid[uid] ?? const <ChatMsg>[]));
    }
  }

  @override
  void dispose() {
    _saveCache();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _saveCache() {
    final uid = _uid;
    if (uid != null && uid.isNotEmpty) {
      _cacheByUid[uid] = List<ChatMsg>.from(_msgs);
    }
  }

  void _switchUser(String newUid) {
    _saveCache();
    _uid = newUid;
    _msgs
      ..clear()
      ..addAll(List<ChatMsg>.from(_cacheByUid[newUid] ?? const <ChatMsg>[]));
    _actionBookIdByMsgIndex.clear();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  // =========================
  // Helpers
  // =========================

  String _stripMarkdown(String s) {
    var x = s;
    x = x.replaceAll(RegExp(r'```[\s\S]*?```'), '');
    x = x.replaceAll('`', '');
    x = x.replaceAll(RegExp(r'\*\*(.*?)\*\*'), r'$1');
    x = x.replaceAll(RegExp(r'\*(.*?)\*'), r'$1');
    x = x.replaceAll(RegExp(r'^\s{0,3}#{1,6}\s*', multiLine: true), '');
    x = x.replaceAll(RegExp(r'^\s*[-*+]\s+', multiLine: true), '• ');
    x = x.replaceAll('*', '');
    x = x.replaceAll(RegExp(r'\n{3,}'), '\n\n');
    return x.trim();
  }

  String _norm(String s) {
    var x = s.toLowerCase().trim();
    const from =
        'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
    const to =
        'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';
    for (var i = 0; i < from.length; i++) {
      x = x.replaceAll(from[i], to[i]);
    }
    x = x.replaceAll(RegExp(r'[^a-z0-9\s]'), ' ');
    x = x.replaceAll(RegExp(r'\s+'), ' ').trim();
    return x;
  }

  String _cleanPersonPrefix(String s) {
    var x = _norm(s);
    // bỏ các tiền tố kiểu "a", "anh", "chi", "co", "ong", "ba"...
    x = x.replaceAll(RegExp(r'^(a|anh|chi|co|ong|ba|chu|thay|cau)\s+'), '');
    return x.trim();
  }

  int? _parseMoneyLimit(String q) {
    final x = _norm(q);
    final m = RegExp(r'(\d{1,9})\s*(k|nghin|ngan)?').firstMatch(x);
    if (m == null) return null;
    final raw = int.tryParse(m.group(1) ?? '');
    if (raw == null) return null;
    final unit = (m.group(2) ?? '').trim();
    return (unit == 'k' || unit == 'nghin' || unit == 'ngan') ? raw * 1000 : raw;
  }

  // ✅ Fix “mua đỏ”:
  // - query ngắn vẫn match được nếu nằm trong title (>=2 ký tự)
  // - nếu user gõ kiểu lệnh thiếu chữ, vẫn thử match theo cả câu
  Book? _bestBookMatch(String text, List<Book> books) {
    final x = _norm(text);
    if (x.isEmpty) return null;

    Book? best;
    var bestScore = 0;

    for (final b in books) {
      final t = _norm(b.title);
      final a = _norm(b.author);
      if (t.isEmpty) continue;

      var s = 0;

      // match theo cụm
      if (x.contains(t)) s += 30;
      if (t.contains(x) && x.length >= 2) s += 16;

      // nếu query rất ngắn (vd "đỏ" -> "do"), vẫn cho điểm nếu title chứa
      if (x.length <= 3 && t.contains(x)) s += 18;

      // match theo từ
      for (final w in x.split(' ').where((w) => w.length >= 2)) {
        if (t.contains(w)) s += 3;
        if (a.contains(w)) s += 1;
      }

      if (s > bestScore) {
        bestScore = s;
        best = b;
      }
    }

    // ngưỡng: query càng ngắn càng dễ fail -> hạ threshold
    final threshold = x.length <= 3 ? 8 : 10;
    return bestScore >= threshold ? best : null;
  }

  Category? _bestCategoryMatch(String text, List<Category> cats) {
    final x = _norm(text);
    if (x.isEmpty) return null;

    for (final c in cats) {
      final n = _norm(c.name);
      if (n.isEmpty) continue;
      if (x == n) return c;
      if (x.contains('the loai') && x.contains(n)) return c;
      if (x.contains(n) && x.contains('the loai')) return c;
    }
    return null;
  }

  String _extractAskedCategory(String q) {
    var x = _norm(q);
    x = x.replaceAll(RegExp(r'(?i)the\s*loai'), '');
    x = x.replaceAll(RegExp(r'(?i)genre|category|loai\s*sach'), '');
    return x.trim();
  }

  String _listCategoriesText(List<Category> cats, {String asked = ''}) {
    final names = cats.map((c) => c.name.trim()).where((s) => s.isNotEmpty).toList();
    if (names.isEmpty) return 'Hiện hệ thống chưa có thể loại nào.';
    final lines = names.map((c) => '• $c').join('\n');

    if (asked.trim().isEmpty) return 'Danh sách thể loại đang có:\n$lines';
    return 'Chưa có thể loại “$asked”.\nDanh sách thể loại đang có:\n$lines';
  }

  String _catNameOf(Book b, List<Category> cats) {
    return cats.where((c) => c.id == b.categoryId).map((c) => c.name).firstOrNull ?? '';
  }

  List<Book> _booksByAuthor(String authorQuery, List<Book> books) {
    final q = _cleanPersonPrefix(authorQuery);
    if (q.isEmpty) return const <Book>[];
    return books.where((b) {
      final a = _cleanPersonPrefix(b.author);
      return a.contains(q) || q.contains(a);
    }).toList();
  }

  Future<void> _addToCart(String uid, Book b) async {
    final ref = FirebaseDatabase.instance.ref('carts/$uid/${b.id}');
    final snap = await ref.get();

    int oldQty = 0;
    final v = snap.value;
    if (v is Map) {
      oldQty = int.tryParse((v['qty'] ?? v['quantity'] ?? 0).toString()) ?? 0;
    } else if (v != null) {
      oldQty = int.tryParse(v.toString()) ?? 0;
    }

    await ref.set({'bookId': b.id, 'qty': (oldQty <= 0 ? 1 : oldQty + 1)});
  }

  Future<void> _saveToLibrary(String uid, Book b) async {
    await _repo.setStatus(uid: uid, bookId: b.id, status: 'saved');
  }

  Widget _statusChip({required bool purchased}) {
    final bg = purchased ? const Color(0xFFE8F5E9) : const Color(0xFFF2F4F8);
    final fg = purchased ? const Color(0xFF2E7D32) : const Color(0xFF5B6472);
    final icon = purchased ? Icons.verified_rounded : Icons.lock_outline;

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
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 6),
          Text(purchased ? 'Đã mua' : 'Chưa mua',
              style: TextStyle(fontWeight: FontWeight.w900, color: fg)),
        ],
      ),
    );
  }

  Widget _chipText(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: _bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: _stroke),
        ),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w900)),
      );

  // ✅ Sheet tác giả: list tác phẩm + thể loại + trạng thái mua
  void _openAuthorSheet(
    String authorName,
    List<Book> books,
    List<Category> cats,
    Set<String> purchased,
  ) {
    final list = _booksByAuthor(authorName, books);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.85,
          minChildSize: 0.45,
          maxChildSize: 0.95,
          builder: (ctx, controller) {
            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              authorName.trim().isEmpty ? 'Tác giả' : authorName.trim(),
                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 10),
                          _chipText('${list.length} tác phẩm'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: list.isEmpty
                          ? const Center(child: Text('Chưa có tác phẩm của tác giả này trong app.'))
                          : ListView.separated(
                              controller: controller,
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                              itemCount: list.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 10),
                              itemBuilder: (_, i) {
                                final b = list[i];
                                final catName = _catNameOf(b, cats).trim();
                                final price = b.isPaid ? '${b.price}đ' : 'Free';
                                final isPurchased = purchased.contains(b.id);

                                return InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: () {
                                    Navigator.of(sheetCtx).pop();
                                    _openBookSheet(b, cats, purchased: isPurchased, books: books, purchasedSet: purchased);
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(color: _stroke),
                                      boxShadow: [
                                        BoxShadow(
                                          blurRadius: 14,
                                          offset: const Offset(0, 10),
                                          color: Colors.black.withOpacity(0.05),
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          b.title,
                                          style: const TextStyle(fontWeight: FontWeight.w900),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 6),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          children: [
                                            _statusChip(purchased: isPurchased),
                                            if (catName.isNotEmpty) _chipText(catName),
                                            _chipText(price),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ✅ FIX overflow: Book detail sheet scroll được + bấm tác giả mở danh sách
  void _openBookSheet(
    Book b,
    List<Category> cats, {
    required bool purchased,
    required List<Book> books,
    required Set<String> purchasedSet,
  }) {
    final catName = _catNameOf(b, cats);
    final priceText = b.isPaid ? '${b.price}đ' : 'Free';
    final author = b.author.trim();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.85,
          minChildSize: 0.45,
          maxChildSize: 0.95,
          builder: (ctx, controller) {
            final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: SingleChildScrollView(
                        controller: controller,
                        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + bottomInset),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              b.title,
                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
                            ),
                            const SizedBox(height: 8),

                            // ✅ Tác giả clickable
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                const Text('Tác giả: ', style: TextStyle(fontWeight: FontWeight.w600)),
                                InkWell(
                                  onTap: author.isEmpty
                                      ? null
                                      : () {
                                          Navigator.of(sheetCtx).pop();
                                          _openAuthorSheet(author, books, cats, purchasedSet);
                                        },
                                  child: Text(
                                    author.isEmpty ? 'N/A' : author,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      color: author.isEmpty ? Colors.black54 : _blue1,
                                      decoration: author.isEmpty ? null : TextDecoration.underline,
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _statusChip(purchased: purchased),
                                _chipText('Giá: $priceText'),
                                if (catName.trim().isNotEmpty) _chipText(catName.trim()),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              b.description.trim().isEmpty ? 'Chưa có mô tả.' : b.description.trim(),
                              style: const TextStyle(height: 1.35),
                            ),
                            const SizedBox(height: 16),

                            // ✅ Đã mua thì không có giỏ
                            if (purchased)
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFFE8F5E9),
                                    foregroundColor: const Color(0xFF2E7D32),
                                  ),
                                  onPressed: null,
                                  icon: const Icon(Icons.verified_rounded),
                                  label: const Text('Bạn đã mua sách này'),
                                ),
                              )
                            else
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(backgroundColor: _blue1),
                                  onPressed: () async {
                                    final uid = _uid;
                                    if (uid == null || uid.isEmpty) return;

                                    final nav = Navigator.of(sheetCtx);
                                    final messenger = ScaffoldMessenger.of(context);

                                    if (b.isPaid) {
                                      await _addToCart(uid, b);
                                      if (!mounted) return;
                                      nav.pop();
                                      messenger.showSnackBar(
                                        SnackBar(content: Text('Đã thêm “${b.title}” vào giỏ 🛒')),
                                      );
                                    } else {
                                      await _saveToLibrary(uid, b);
                                      if (!mounted) return;
                                      nav.pop();
                                      messenger.showSnackBar(
                                        SnackBar(content: Text('Đã nhận miễn phí “${b.title}” ✅')),
                                      );
                                    }
                                  },
                                  icon: Icon(b.isPaid ? Icons.add_shopping_cart : Icons.download_done),
                                  label: Text(b.isPaid ? 'Thêm giỏ' : 'Nhận miễn phí'),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  String? _pickSingleActionBook(String q, String ans, List<Book> books) {
    final xq = _norm(q);
    final xa = _norm(ans);

    final scored = <({String id, int score})>[];
    for (final b in books) {
      final t = _norm(b.title);
      if (t.isEmpty) continue;

      var s = 0;
      if (xq.contains(t)) s += 30;
      if (xa.contains(t)) s += 10;

      for (final w in xq.split(' ').where((w) => w.length >= 2)) {
        if (t.contains(w)) s += 2;
      }

      // query rất ngắn
      if (xq.length <= 3 && t.contains(xq)) s += 8;

      if (s > 0) scored.add((id: b.id, score: s));
    }

    scored.sort((a, b) => b.score.compareTo(a.score));
    if (scored.isEmpty) return null;

    final top = scored.first;
    final second = scored.length >= 2 ? scored[1] : null;

    final sure = top.score >= 18 && (second == null || top.score - second.score >= 8);
    return sure ? top.id : null;
  }

  // =========================
  // Local answers
  // =========================
  Future<({String text, bool isList, String? actionId, void Function()? afterShown})?>
      _localAnswerIfAny(
    String q,
    List<Book> books,
    List<Category> cats,
    Set<String> purchased,
  ) async {
    final x = _norm(q);

    // ✅ Hỏi tác phẩm của tác giả: "các tác phẩm của ...", "sách của ...", "truyện của ..."
    final authorPattern = RegExp(r'(cac\s+)?(tac\s+pham|sach|truyen)\s+cua\s+(.+)$');
    final mAuthor = authorPattern.firstMatch(x);
    if (mAuthor != null) {
      final authorQ = mAuthor.group(3)?.trim() ?? '';
      final list = _booksByAuthor(authorQ, books);
      if (list.isEmpty) {
        return (
          text: 'Chưa có tác phẩm của “$authorQ” trong ứng dụng.',
          isList: true,
          actionId: null,
          afterShown: null,
        );
      }

      final lines = list.take(30).map((b) {
        final price = b.isPaid ? '${b.price}đ' : 'Free';
        final catName = _catNameOf(b, cats).trim();
        final catPart = catName.isEmpty ? '' : ' | $catName';
        return '• ${b.title} | ${b.author}$catPart | $price';
      }).join('\n');

      return (
        text: 'Tác phẩm của “$authorQ” trong app:\n$lines\n',
        isList: true,
        actionId: null,
        afterShown: null,
      );
    }

    // “thể loại” -> list
    if (x == 'the loai' ||
        x == 'cac the loai' ||
        x == 'danh sach the loai' ||
        (x.contains('the loai') && _extractAskedCategory(q).isEmpty)) {
      return (text: _listCategoriesText(cats), isList: true, actionId: null, afterShown: null);
    }

    // “thể loại <abc>” nhưng không tồn tại -> báo chưa có + list
    if (x.contains('the loai')) {
      final asked = _extractAskedCategory(q);
      final catTry = _bestCategoryMatch(q, cats);
      if (catTry == null && asked.isNotEmpty) {
        return (
          text: _listCategoriesText(cats, asked: asked),
          isList: true,
          actionId: null,
          afterShown: null,
        );
      }
    }

    // filter theo thể loại (tồn tại)
    final cat = _bestCategoryMatch(q, cats);
    if (cat != null) {
      final inCat = books.where((b) => b.categoryId == cat.id).toList();
      if (inCat.isEmpty) {
        return (text: 'Thể loại “${cat.name}” hiện chưa có sách.', isList: true, actionId: null, afterShown: null);
      }

      final lines = inCat.take(30).map((b) {
        final price = b.isPaid ? '${b.price}đ' : 'Free';
        return '• ${b.title} | ${b.author} | $price';
      }).join('\n');

      final extra = inCat.length >= 2 ? '\n\nGõ: mở <tên sách> để xem chi tiết.' : '';
      return (text: 'Thể loại “${cat.name}” đang có:\n$lines$extra', isList: true, actionId: null, afterShown: null);
    }

    // lọc giá
    final isPriceFilter = x.contains('loc gia') || x.contains('gia duoi') || x.contains('duoi');
    if (isPriceFilter && (x.contains('k') || RegExp(r'\d').hasMatch(x))) {
      final limit = _parseMoneyLimit(q);
      if (limit == null) {
        return (text: 'Bạn muốn lọc dưới bao nhiêu? Ví dụ: “lọc giá dưới 50k”.', isList: false, actionId: null, afterShown: null);
      }
      final filtered = books.where((b) => !b.isPaid || b.price <= limit).toList(growable: false);
      if (filtered.isEmpty) {
        return (text: 'Không có sách nào dưới ${limit}đ (hoặc Free) trong hệ thống.', isList: true, actionId: null, afterShown: null);
      }

      final lines = filtered.take(30).map((b) {
        final price = b.isPaid ? '${b.price}đ' : 'Free';
        final catName = _catNameOf(b, cats).trim();
        final catPart = catName.isEmpty ? '' : ' | $catName';
        return '• ${b.title} | ${b.author}$catPart | $price';
      }).join('\n');

      return (text: 'Sách dưới ${limit}đ (và Free) mình tìm được:\n$lines\n\nGõ: mở <tên sách> để xem chi tiết.', isList: true, actionId: null, afterShown: null);
    }

    // lệnh thao tác
    String? cmd;
    if (x.startsWith('mo ')) cmd = 'open';
    if (x.startsWith('them gio ') || x.startsWith('them vao gio ')) cmd = 'cart';
    if (x.startsWith('mua ')) cmd = 'buy';

    if (cmd != null) {
      // phần sau lệnh
      final after = q.substring(q.indexOf(' ') + 1).trim();

      // ✅ Fix: thử match bằng cả câu trước, rồi mới fallback sang phần sau
      final b = _bestBookMatch(q, books) ?? _bestBookMatch(after, books);

      if (b == null) {
        return (text: 'Mình không tìm thấy sách khớp với “$after”.', isList: false, actionId: null, afterShown: null);
      }

      final uid = _uid;
      if (uid == null || uid.isEmpty) {
        return (text: 'Bạn chưa đăng nhập nên mình không thao tác giỏ được.', isList: false, actionId: b.id, afterShown: null);
      }

      final isPurchased = purchased.contains(b.id);

      if (cmd == 'open') {
        return (
          text: 'Đã mở chi tiết “${b.title}”.',
          isList: false,
          actionId: b.id,
          afterShown: () => _openBookSheet(b, cats, purchased: isPurchased, books: books, purchasedSet: purchased),
        );
      }

      if (isPurchased) {
        return (
          text: 'Cuốn “${b.title}” bạn đã mua rồi. Mở chi tiết nhé.',
          isList: false,
          actionId: b.id,
          afterShown: () => _openBookSheet(b, cats, purchased: true, books: books, purchasedSet: purchased),
        );
      }

      if (cmd == 'cart' || cmd == 'buy') {
        if (b.isPaid) {
          await _addToCart(uid, b);
          return (text: 'Đã thêm “${b.title}” vào giỏ 🛒.', isList: false, actionId: b.id, afterShown: null);
        } else {
          await _saveToLibrary(uid, b);
          return (text: 'Cuốn này Free. Mình đã nhận và lưu vào kho ✅.', isList: false, actionId: b.id, afterShown: null);
        }
      }
    }

    return null;
  }

  // =========================
  // SEND (API chạy song song, delay 1s)
  // =========================
  Future<void> _send(
    List<Book> books,
    List<Category> cats,
    Set<String> purchased,
  ) async {
    final q = _input.text.trim();
    if (q.isEmpty || _sending) return;

    setState(() {
      _sending = true;
      _msgs.add((role: 'user', text: q));
      _msgs.add((role: 'ai', text: 'Đang nghĩ…'));
      _input.clear();
      _saveCache();
    });
    _scrollToBottom();

    final history = _msgs
        .where((m) => m.text.trim().isNotEmpty && m.text != 'Đang nghĩ…')
        .map((m) => {'role': m.role == 'user' ? 'user' : 'assistant', 'content': m.text})
        .toList(growable: false);

    final apiFuture = _ai
        .answer(question: q, books: books, categories: cats, history: history)
        .timeout(const Duration(seconds: 22))
        .then(_stripMarkdown)
        .catchError((_) => '');

    final local = await _localAnswerIfAny(q, books, cats, purchased);

    await Future.delayed(const Duration(seconds: 1));

    String finalText = '';
    String? actionBookId;
    void Function()? afterShown;

    if (local != null) {
      finalText = _stripMarkdown(local.text);
      actionBookId = local.actionId;
      afterShown = local.afterShown;

      // local dạng list -> không append AI cho khỏi thừa, nhưng vẫn gọi API
      unawaited(apiFuture);
    } else {
      final apiText = await apiFuture;
      finalText = apiText.trim().isEmpty
          ? 'Mình không lấy được câu trả lời từ AI. Kiểm tra mạng/API key giúp mình nhé.'
          : apiText;

      actionBookId = _pickSingleActionBook(q, finalText, books);
    }

    if (!mounted) return;

    setState(() {
      if (_msgs.isNotEmpty && _msgs.last.text == 'Đang nghĩ…') {
        final idx = _msgs.length - 1;
        _msgs[idx] = (role: 'ai', text: finalText);

        final id = actionBookId;
        if (id != null && id.isNotEmpty) {
          _actionBookIdByMsgIndex[idx] = id;
        } else {
          _actionBookIdByMsgIndex.remove(idx);
        }
      } else {
        _msgs.add((role: 'ai', text: finalText));
      }

      _sending = false;
      _saveCache();
    });

    _scrollToBottom();

    if (afterShown != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        afterShown!();
      });
    }
  }

  // =========================
  // UI
  // =========================

  Widget _bubble({required bool isUser, required String text}) {
    final bg = isUser ? _blue1 : Colors.white;
    final fg = isUser ? Colors.white : Colors.black87;
    final align = isUser ? Alignment.centerRight : Alignment.centerLeft;
    final isThinking = !isUser && text.trim() == 'Đang nghĩ…';

    final radius = BorderRadius.only(
      topLeft: const Radius.circular(18),
      topRight: const Radius.circular(18),
      bottomLeft: isUser ? const Radius.circular(18) : const Radius.circular(6),
      bottomRight: isUser ? const Radius.circular(6) : const Radius.circular(18),
    );

    return Align(
      alignment: align,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        constraints: const BoxConstraints(maxWidth: 330),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: radius,
          border: isUser ? null : Border.all(color: _stroke),
          boxShadow: [
            BoxShadow(
              blurRadius: 16,
              offset: const Offset(0, 10),
              color: Colors.black.withOpacity(0.06),
            ),
          ],
        ),
        child: isThinking
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 10),
                  Text('Đang nghĩ…',
                      style: TextStyle(color: fg, fontWeight: FontWeight.w700)),
                ],
              )
            : Text(text,
                style: TextStyle(
                    color: fg, height: 1.25, fontWeight: FontWeight.w600)),
      ),
    );
  }

  Widget _actionCardForMessage(
    int msgIndex,
    List<Book> books,
    List<Category> cats,
    Set<String> purchased,
  ) {
    final id = _actionBookIdByMsgIndex[msgIndex];
    if (id == null || id.isEmpty) return const SizedBox.shrink();

    final b = books.where((x) => x.id == id).firstOrNull;
    if (b == null) return const SizedBox.shrink();

    final isPurchased = purchased.contains(b.id);
    final price = b.isPaid ? '${b.price}đ' : 'Free';
    final author = b.author.trim();
    final catName = _catNameOf(b, cats).trim();

    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 8),
      child: Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _stroke),
          boxShadow: [
            BoxShadow(
              blurRadius: 14,
              offset: const Offset(0, 10),
              color: Colors.black.withOpacity(0.05),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              b.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5),
            ),
            const SizedBox(height: 6),

            // ✅ Author clickable: bấm tác giả -> list tác phẩm + thể loại
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                InkWell(
                  onTap: author.isEmpty ? null : () => _openAuthorSheet(author, books, cats, purchased),
                  child: Text(
                    author.isEmpty ? 'N/A' : author,
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      color: author.isEmpty ? Colors.black54 : _blue1,
                      decoration: author.isEmpty ? null : TextDecoration.underline,
                    ),
                  ),
                ),
                Text('• $price',
                    style: TextStyle(
                        color: Colors.black.withOpacity(0.68),
                        fontWeight: FontWeight.w700)),
                if (catName.isNotEmpty)
                  Text('• $catName',
                      style: TextStyle(
                          color: Colors.black.withOpacity(0.68),
                          fontWeight: FontWeight.w700)),
              ],
            ),

            const SizedBox(height: 10),
            Row(
              children: [
                _statusChip(purchased: isPurchased),
                const Spacer(),
              ],
            ),
            const SizedBox(height: 10),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _openBookSheet(
                      b,
                      cats,
                      purchased: isPurchased,
                      books: books,
                      purchasedSet: purchased,
                    ),
                    icon: const Icon(Icons.open_in_new, size: 18),
                    label: const Text('Xem chi tiết'),
                  ),
                ),
                const SizedBox(width: 10),
                if (!isPurchased)
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: _blue1),
                      onPressed: () async {
                        final uid = _uid;
                        if (uid == null || uid.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Bạn chưa đăng nhập.')),
                          );
                          return;
                        }

                        final messenger = ScaffoldMessenger.of(context);

                        if (b.isPaid) {
                          await _addToCart(uid, b);
                          if (!mounted) return;
                          messenger.showSnackBar(
                            SnackBar(content: Text('Đã thêm “${b.title}” vào giỏ 🛒')),
                          );
                        } else {
                          await _saveToLibrary(uid, b);
                          if (!mounted) return;
                          messenger.showSnackBar(
                            SnackBar(content: Text('Đã nhận miễn phí “${b.title}” ✅')),
                          );
                        }
                      },
                      icon: Icon(b.isPaid ? Icons.add_shopping_cart : Icons.download_done, size: 18),
                      label: Text(b.isPaid ? 'Thêm giỏ' : 'Nhận free'),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _composer(List<Book> books, List<Category> cats, Set<String> purchased) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: _bg,
        border: Border(top: BorderSide(color: _stroke)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _stroke),
              ),
              child: TextField(
                controller: _input,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(books, cats, purchased),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.chat_bubble_outline),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  hintText: '…',
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            height: 48,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _blue1,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: _sending ? null : () => _send(books, cats, purchased),
              child: const Icon(Icons.send_rounded),
            ),
          ),
        ],
      ),
    );
  }

  void _clearChat() {
    setState(() {
      _msgs.clear();
      _actionBookIdByMsgIndex.clear();
      _saveCache();
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (currentUid.isEmpty) {
      return const Scaffold(
        body: SafeArea(child: Center(child: Text('Bạn chưa đăng nhập.'))),
      );
    }

    if (_uid != currentUid) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() => _switchUser(currentUid));
      });
    }

    return StreamBuilder<List<Book>>(
      stream: _repo.watchBooks(),
      builder: (context, snapBooks) {
        final books = snapBooks.data ?? const <Book>[];
        return StreamBuilder<List<Category>>(
          stream: _catRepo.watchCategories(),
          builder: (context, snapCats) {
            final cats = snapCats.data ?? const <Category>[];

            return StreamBuilder<Set<String>>(
              stream: _repo.watchPurchases(currentUid),
              builder: (context, snapPur) {
                final purchased = snapPur.data ?? <String>{};

                return Scaffold(
                  backgroundColor: _bg,
                  appBar: AppBar(
                    elevation: 0,
                    foregroundColor: Colors.white,
                    title: const Text('Chat bot', style: TextStyle(fontWeight: FontWeight.w900)),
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
                        tooltip: 'Xoá chat',
                        onPressed: _msgs.isEmpty ? null : _clearChat,
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                  body: Column(
                    children: [
                      Expanded(
                        child: ListView.builder(
                          controller: _scroll,
                          padding: const EdgeInsets.all(16),
                          itemCount: _msgs.length,
                          itemBuilder: (_, i) {
                            final m = _msgs[i];
                            final isUser = m.role == 'user';
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _bubble(isUser: isUser, text: m.text),
                                if (!isUser) _actionCardForMessage(i, books, cats, purchased),
                              ],
                            );
                          },
                        ),
                      ),
                      _composer(books, cats, purchased),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

extension _FirstOrNullExt<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
