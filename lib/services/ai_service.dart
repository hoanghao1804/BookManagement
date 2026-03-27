import 'dart:async';
import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

import '../models/book.dart';
import '../models/category.dart';

class AiService {
  // ===== ENV =====
  String _provider() => (dotenv.env['AI_PROVIDER'] ?? 'gemini').trim().toLowerCase();

  // Gemini
  String _geminiKey() => (dotenv.env['GEMINI_API_KEY'] ?? '').trim();
  String _geminiModel() => (dotenv.env['GEMINI_MODEL'] ?? 'gemini-2.5-flash').trim();
  String _geminiBaseUrl() =>
      (dotenv.env['GEMINI_API_URL'] ?? 'https://generativelanguage.googleapis.com/v1beta/models').trim();

  // OpenAI-compatible (nếu bạn muốn dùng endpoint kiểu OpenAI)
  String _openaiKey() => (dotenv.env['OPENAI_API_KEY'] ?? dotenv.env['AI_API_KEY'] ?? '').trim();
  String _openaiUrl() =>
      (dotenv.env['OPENAI_API_URL'] ?? dotenv.env['AI_API_URL'] ?? 'https://api.openai.com/v1/chat/completions').trim();
  String _openaiModel() => (dotenv.env['OPENAI_MODEL'] ?? dotenv.env['AI_MODEL'] ?? 'gpt-4o-mini').trim();

  bool _configuredGemini() => _geminiKey().isNotEmpty;
  bool _configuredOpenAI() => _openaiKey().isNotEmpty && _openaiUrl().isNotEmpty;

  // ====== MAIN ======
  Future<String> answer({
    required String question,
    required List<Book> books,
    required List<Category> categories,
    List<Map<String, String>> history = const [],
  }) async {
    final raw = question;
    final q = raw.trim();
    if (q.isEmpty) return "Bạn hỏi gì đi 🙂";

    // ✅ FIX LỖI “thể loại” bị quay: gõ đúng keyword -> trả danh sách ngay, không gọi AI
    if (_askListCategories(q)) {
      return _sanitize(_listAllCategories(categories));
    }

    // 1) Các intent “chắc chắn” thì trả từ DB luôn (đỡ AI bịa)
    if (_askAuthor(q)) {
      final b = _findBookInText(q, books) ?? _findBookFromHistory(history, books);
      if (b == null) return "Bạn hỏi tác giả của cuốn nào? Gõ tên sách nhé.";
      return "Tác giả của ${b.title} là ${b.author}.";
    }

    if (_askPrice(q)) {
      final b = _findBookInText(q, books) ?? _findBookFromHistory(history, books);
      if (b == null) return "Bạn hỏi giá của cuốn nào? Gõ tên sách nhé.";
      final price = b.isPaid ? "${b.price}đ" : "Free";
      return "Giá ${b.title}: $price.";
    }

    if (_askDesc(q)) {
      final b = _findBookInText(q, books) ?? _findBookFromHistory(history, books);
      if (b == null) return "Bạn muốn mô tả cuốn nào? Gõ tên sách cụ thể giúp mình.";
      final desc = b.description.trim().isEmpty ? "Chưa có mô tả." : b.description.trim();
      return "${b.title}:\n$desc";
    }

    if (_askGoodOrNot(q)) {
      final b = _findBookInText(q, books) ?? _findBookFromHistory(history, books);
      if (b != null) {
        return "Mình không có “gu” để chấm hay dở 😭 Nhưng mình có thể gửi mô tả, tác giả, giá của ${b.title}.";
      }
      return "Bạn đang hỏi cuốn nào hay? Gõ tên sách cụ thể giúp mình.";
    }

    // ====== NEW: danh sách FREE / TRẢ PHÍ ======
    if (_askListFreeBooks(q)) {
      return _sanitize(_listBooks(books.where((b) => !b.isPaid).toList(), title: "Sách Free"));
    }
    if (_askListPaidBooks(q)) {
      return _sanitize(_listBooks(books.where((b) => b.isPaid).toList(), title: "Sách Trả phí"));
    }

    // ====== NEW: tìm sách theo keyword ======
    if (_askSearchBooks(q)) {
      final kw = _extractKeyword(q);
      final found = _searchBooksByKeyword(kw, books);
      if (found.isEmpty) return "Mình không tìm thấy sách khớp \"$kw\" trong hệ thống.";
      return _sanitize(_listBooks(found, title: "Kết quả tìm kiếm: $kw"));
    }

    // ====== NEW: list sách theo tác giả ======
    final authorAsked = _extractAuthorQuery(q);
    if (authorAsked != null && authorAsked.trim().isNotEmpty) {
      final found = _booksByAuthor(authorAsked, books);
      if (found.isEmpty) {
        return "Không thấy sách của tác giả \"$authorAsked\" trong hệ thống.";
      }
      return _sanitize(_listBooks(found, title: "Sách của $authorAsked"));
    }

    // 2) Hỏi theo thể loại (tồn tại) -> list thẳng
    final matchedCat = _matchCategory(q, categories);
    if (matchedCat != null) {
      final inCat = books.where((b) => b.categoryId == matchedCat.id).toList();
      if (inCat.isEmpty) return "Thể loại ${matchedCat.name} hiện chưa có sách.";
      return _sanitize(_listBooks(inCat, title: "Thể loại ${matchedCat.name}"));
    }

    // 3) Nếu user hỏi “thể loại X” mà X KHÔNG có -> đề xuất thể loại đang có (không gọi AI)
    if (_isLikelyCategoryQuery(q)) {
      final asked = _extractAskedCategory(q);
      return _sanitize(_suggestExistingCategories(categories, asked: asked));
    }

    // ====== NEW: thống kê thể loại nhiều sách ======
    if (_askTopCategories(q)) {
      return _sanitize(_topCategoriesByBooks(books, categories));
    }

    // ====== NEW: gợi ý sách ======
    if (_askRecommend(q)) {
      final byCat = _matchCategory(q, categories);
      final fromBook = _findBookInText(q, books) ?? _findBookFromHistory(history, books);

      if (fromBook != null) {
        final rec = _recommendFromBook(fromBook, books, limit: 6);
        if (rec.isEmpty) return "Mình chưa có gợi ý phù hợp trong hệ thống.";
        return _sanitize(_listBooks(rec, title: "Gợi ý giống ${fromBook.title}"));
      }

      if (byCat != null) {
        final rec = books.where((b) => b.categoryId == byCat.id).toList();
        if (rec.isEmpty) return "Thể loại ${byCat.name} hiện chưa có sách.";
        return _sanitize(_listBooks(rec.take(10).toList(), title: "Gợi ý trong ${byCat.name}"));
      }

      // nếu không rõ, gợi ý top free + top paid rẻ nhất
      final free = books.where((b) => !b.isPaid).take(6).toList();
      final paid = books.where((b) => b.isPaid).toList()..sort((a, b) => a.price.compareTo(b.price));
      final cheapPaid = paid.take(6).toList();

      final out = StringBuffer();
      out.writeln("Mình gợi ý nhanh trong app:");
      if (free.isNotEmpty) out.writeln("\nSách Free:\n${_listBooksLines(free)}");
      if (cheapPaid.isNotEmpty) out.writeln("\nSách Trả phí rẻ:\n${_listBooksLines(cheapPaid)}");
      return _sanitize(out.toString().trim());
    }

    // ====== NEW: so sánh 2 cuốn ======
    if (_askCompare(q)) {
      final pair = _findTwoBooksInText(q, books);
      if (pair == null) return "Bạn muốn so sánh 2 cuốn nào? Gõ 2 tên sách giúp mình.";
      return _sanitize(_compareBooks(pair.$1, pair.$2, categories));
    }

    // 4) Nếu user chỉ gõ tên sách -> trả info nhanh
    final justBook = _findBookInText(q, books);
    if (justBook != null && _norm(q).split(' ').length <= 6) {
      final price = justBook.isPaid ? "${justBook.price}đ" : "Free";
      return "Mình thấy ${justBook.title} (tác giả: ${justBook.author}, giá: $price). Bạn muốn xem mô tả, tác giả hay giá?";
    }

    // 5) Off-topic -> từ chối gọn
    if (!_looksLikeBookTopic(q, books, categories)) {
      return "Mình chỉ trả lời về sách/truyện trong app thôi. Hỏi lại theo hướng sách nhé.";
    }

    // 6) AI thật sự (khi cần)
    final rel = _pickRelevantBooks(q, books, limit: 10);
    final catList = categories.map((c) => c.name.trim()).where((s) => s.isNotEmpty).take(60).join(", ");

    final relText = rel.map((b) {
      final price = b.isPaid ? "${b.price}đ" : "Free";
      final desc = b.description.trim().isEmpty ? "(không có mô tả)" : b.description.trim();
      final safeDesc = desc.length > 900 ? "${desc.substring(0, 900)}..." : desc;
      return "- ${b.title} | ${b.author} | $price | $safeDesc";
    }).join("\n");

    final system = """
Bạn là trợ lý cho ứng dụng quản lý sách/truyện.
Chỉ trả lời trong phạm vi: sách/truyện, tác giả, thể loại, giá, gợi ý đọc, so sánh, tóm tắt dựa trên mô tả có sẵn.
Không bịa nội dung nếu dữ liệu không có. Nếu thiếu dữ liệu, nói rõ: "không có trong hệ thống".

Ràng buộc định dạng:
- Trả lời tiếng Việt.
- Không dùng markdown.
- Tuyệt đối không dùng ký tự dấu sao: *, **, ***.
- Trả lời ngắn gọn, rõ ràng, có thể dùng gạch đầu dòng bằng dấu "-".

Danh sách thể loại hiện có: $catList

Dữ liệu sách liên quan trong hệ thống:
$relText
""";

    final provider = _provider();
    if (provider == 'gemini') {
      final ans = await _callGemini(
        system: system,
        q: q,
        history: history,
        books: books,
        categories: categories,
      );
      return _sanitize(ans);
    }

    final ans = await _callOpenAICompatible(
      system: system,
      q: q,
      history: history,
      books: books,
      categories: categories,
    );
    return _sanitize(ans);
  }

  // ===== Gemini =====
  Future<String> _callGemini({
    required String system,
    required String q,
    required List<Map<String, String>> history,
    required List<Book> books,
    required List<Category> categories,
  }) async {
    if (!_configuredGemini()) {
      return _ruleBasedFallback(q, books, categories, history);
    }

    final url = "${_geminiBaseUrl()}/${_geminiModel()}:generateContent";

    // keep last turns
    final trimmed = history.length > 12 ? history.sublist(history.length - 12) : history;

    final contents = <Map<String, dynamic>>[];

    // nhét system như “context” đầu vào cho Gemini (đỡ lạc đề hơn)
    contents.add({
      "role": "user",
      "parts": [
        {"text": system}
      ],
    });

    for (final m in trimmed) {
      final role = (m['role'] ?? '').toLowerCase().trim();
      final content = (m['content'] ?? '').toString().trim();
      if (content.isEmpty) continue;

      contents.add({
        "role": role == 'user' ? "user" : "model",
        "parts": [
          {"text": content}
        ],
      });
    }

    contents.add({
      "role": "user",
      "parts": [
        {"text": q}
      ],
    });

    final body = {
      "contents": contents,
      "generationConfig": {
        "temperature": 0.6,
        "maxOutputTokens": 1024,
      }
    };

    try {
      final res = await http
          .post(
            Uri.parse(url),
            headers: {
              "Content-Type": "application/json",
              "x-goog-api-key": _geminiKey(),
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 18));

      if (res.statusCode < 200 || res.statusCode >= 300) {
        return _ruleBasedFallback(q, books, categories, history);
      }

      final data = jsonDecode(res.body);
      final text = (data['candidates']?[0]?['content']?['parts']?[0]?['text'] ?? '').toString().trim();

      if (text.isEmpty) return _ruleBasedFallback(q, books, categories, history);

      if (!_looksLikeBookTopic(text, books, categories)) {
        return "Mình chỉ trả lời về sách/truyện trong app thôi. Hỏi lại theo hướng sách nhé.";
      }

      return text;
    } on TimeoutException {
      return "AI bị timeout. Thử lại sau hoặc kiểm tra mạng/API key nhé.";
    } catch (_) {
      return _ruleBasedFallback(q, books, categories, history);
    }
  }

  // ===== OpenAI-compatible =====
  Future<String> _callOpenAICompatible({
    required String system,
    required String q,
    required List<Map<String, String>> history,
    required List<Book> books,
    required List<Category> categories,
  }) async {
    if (!_configuredOpenAI()) {
      return _ruleBasedFallback(q, books, categories, history);
    }

    final trimmed = history.length > 12 ? history.sublist(history.length - 12) : history;

    final msgs = <Map<String, String>>[
      {"role": "system", "content": system},
      ...trimmed
          .map((m) => {
                "role": ((m['role'] ?? 'assistant').toLowerCase() == 'user') ? "user" : "assistant",
                "content": (m['content'] ?? '').toString(),
              })
          .where((m) => (m["content"] ?? "").trim().isNotEmpty),
      {"role": "user", "content": q},
    ];

    try {
      final res = await http
          .post(
            Uri.parse(_openaiUrl()),
            headers: {
              "Content-Type": "application/json",
              "Authorization": "Bearer ${_openaiKey()}",
            },
            body: jsonEncode({
              "model": _openaiModel(),
              "temperature": 0.6,
              "max_tokens": 1024,
              "messages": msgs,
            }),
          )
          .timeout(const Duration(seconds: 18));

      if (res.statusCode < 200 || res.statusCode >= 300) {
        return _ruleBasedFallback(q, books, categories, history);
      }

      final data = jsonDecode(res.body);
      final content = (data['choices']?[0]?['message']?['content'] ?? '').toString().trim();
      if (content.isEmpty) return _ruleBasedFallback(q, books, categories, history);

      if (!_looksLikeBookTopic(content, books, categories)) {
        return "Mình chỉ trả lời về sách/truyện trong app thôi. Hỏi lại theo hướng sách nhé.";
      }

      return content;
    } on TimeoutException {
      return "AI bị timeout. Thử lại sau hoặc kiểm tra mạng/API key nhé.";
    } catch (_) {
      return _ruleBasedFallback(q, books, categories, history);
    }
  }

  // ===== RULE-BASED FALLBACK =====
  String _ruleBasedFallback(String q, List<Book> books, List<Category> categories, List<Map<String, String>> history) {
    if (_askListCategories(q)) {
      return _listAllCategories(categories);
    }

    if (_askAuthor(q)) {
      final b = _findBookInText(q, books) ?? _findBookFromHistory(history, books);
      if (b == null) return "Bạn hỏi tác giả của cuốn nào? Gõ tên sách nhé.";
      return "Tác giả của ${b.title} là ${b.author}.";
    }

    if (_askPrice(q)) {
      final b = _findBookInText(q, books) ?? _findBookFromHistory(history, books);
      if (b == null) return "Bạn hỏi giá của cuốn nào? Gõ tên sách nhé.";
      final price = b.isPaid ? "${b.price}đ" : "Free";
      return "Giá ${b.title}: $price.";
    }

    if (_askDesc(q)) {
      final b = _findBookInText(q, books) ?? _findBookFromHistory(history, books);
      if (b == null) return "Bạn muốn mô tả cuốn nào? Gõ tên sách cụ thể giúp mình.";
      final desc = b.description.trim().isEmpty ? "Chưa có mô tả." : b.description.trim();
      return "${b.title}:\n$desc";
    }

    final cat = _matchCategory(q, categories);
    if (cat != null) {
      final inCat = books.where((b) => b.categoryId == cat.id).toList();
      if (inCat.isEmpty) return "Thể loại ${cat.name} hiện chưa có sách.";
      return _listBooks(inCat, title: "Thể loại ${cat.name}");
    }

    if (_isLikelyCategoryQuery(q)) {
      return _suggestExistingCategories(categories, asked: _extractAskedCategory(q));
    }

    final b = _findBookInText(q, books);
    if (b != null) {
      final price = b.isPaid ? "${b.price}đ" : "Free";
      return "Mình thấy ${b.title} (tác giả: ${b.author}, giá: $price). Bạn muốn xem mô tả, tác giả hay giá?";
    }

    return "Mình chỉ trả lời về sách/truyện trong app thôi. Hỏi kiểu: thể loại, tác giả, giá, mô tả, gợi ý.";
  }

  // ===== NEW helpers: output formatting =====
  String _listBooks(List<Book> list, {required String title}) {
    if (list.isEmpty) return "$title: hiện chưa có sách.";
    final lines = _listBooksLines(list.take(20).toList());
    return "$title:\n$lines";
  }

  String _listBooksLines(List<Book> list) {
    return list.map((b) {
      final price = b.isPaid ? "${b.price}đ" : "Free";
      return "- ${b.title} | ${b.author} | $price";
    }).join("\n");
  }

  String _listAllCategories(List<Category> categories) {
    final cats = categories.map((c) => c.name.trim()).where((s) => s.isNotEmpty).toList();
    if (cats.isEmpty) return "Hiện hệ thống chưa có thể loại nào.";
    final lines = cats.map((c) => "- $c").join("\n");
    return "Các thể loại hiện có:\n$lines";
  }

  // ===== NEW: detect intents =====
  bool _askListCategories(String q) {
    final x = _norm(q);
    return x == 'the loai' ||
        x == 'cac the loai' ||
        x == 'danh sach the loai' ||
        x == 'the loai co gi' ||
        x == 'the loai co trong app' ||
        x == 'the loai trong app';
  }

  bool _askListFreeBooks(String q) {
    final x = _norm(q);
    return x.contains('sach free') || x.contains('mien phi') || x == 'free' || x.contains('doc mien phi');
  }

  bool _askListPaidBooks(String q) {
    final x = _norm(q);
    return x.contains('sach tra phi') || x.contains('sach tinh phi') || x.contains('tra phi');
  }

  bool _askSearchBooks(String q) {
    final x = _norm(q);
    return x.startsWith('tim sach') || x.startsWith('search sach') || x.startsWith('tim ') || x.startsWith('search ');
  }

  bool _askRecommend(String q) {
    final x = _norm(q);
    return x.contains('goi y') || x.contains('recommend') || x.contains('de xuat');
  }

  bool _askCompare(String q) {
    final x = _norm(q);
    return x.contains('so sanh') || x.contains('compare');
  }

  bool _askTopCategories(String q) {
    final x = _norm(q);
    return (x.contains('the loai') && (x.contains('nhieu sach') || x.contains('pho bien') || x.contains('nhieu nhat')));
  }

  String _extractKeyword(String q) {
    final x = _norm(q);
    var s = x;
    s = s.replaceFirst(RegExp(r'^(tim sach|search sach)\s*'), '');
    s = s.replaceFirst(RegExp(r'^(tim|search)\s*'), '');
    return s.trim();
  }

  List<Book> _searchBooksByKeyword(String kw, List<Book> books) {
    final k = _norm(kw);
    if (k.isEmpty) return const [];
    final out = <Book>[];
    for (final b in books) {
      final t = _norm(b.title);
      final a = _norm(b.author);
      final d = _norm(b.description);
      if (t.contains(k) || a.contains(k) || d.contains(k)) out.add(b);
    }
    out.sort((a, b) => a.title.compareTo(b.title));
    return out.take(20).toList();
  }

  String? _extractAuthorQuery(String q) {
    final x = _norm(q);

    // "sach cua nguyen nhat anh"
    final m1 = RegExp(r'sach cua (.+)$').firstMatch(x);
    if (m1 != null) return m1.group(1)?.trim();

    // "tac gia nguyen nhat anh co sach nao"
    if (x.contains('tac gia')) {
      var s = x;
      s = s.replaceAll(RegExp(r'(?i)tac gia'), '').trim();
      s = s.replaceAll(RegExp(r'(?i)co sach nao'), '').trim();
      if (s.isNotEmpty && s.length >= 3) return s;
    }

    return null;
  }

  List<Book> _booksByAuthor(String authorQuery, List<Book> books) {
    final k = _norm(authorQuery);
    final out = books.where((b) => _norm(b.author).contains(k)).toList();
    out.sort((a, b) => a.title.compareTo(b.title));
    return out.take(20).toList();
  }

  String _topCategoriesByBooks(List<Book> books, List<Category> categories) {
    if (categories.isEmpty) return "Hiện chưa có thể loại nào.";
    final countById = <String, int>{};
    for (final b in books) {
      final id = b.categoryId;
      if (id.trim().isEmpty) continue;
      countById[id] = (countById[id] ?? 0) + 1;
    }

    final items = categories
        .map((c) => (id: c.id, name: c.name.trim(), count: countById[c.id] ?? 0))
        .where((e) => e.name.isNotEmpty)
        .toList()
      ..sort((a, b) => b.count.compareTo(a.count));

    final lines = items.take(10).map((e) => "- ${e.name}: ${e.count} sách").join("\n");
    return "Top thể loại theo số lượng sách:\n$lines";
  }

  List<Book> _recommendFromBook(Book base, List<Book> books, {int limit = 6}) {
    final sameCat = books.where((b) => b.categoryId == base.categoryId && b.id != base.id).toList();
    final sameAuthor = books.where((b) => _norm(b.author) == _norm(base.author) && b.id != base.id).toList();

    final merged = <Book>[];
    for (final b in sameCat) {
      if (merged.length >= limit) break;
      merged.add(b);
    }
    for (final b in sameAuthor) {
      if (merged.length >= limit) break;
      if (!merged.any((x) => x.id == b.id)) merged.add(b);
    }
    return merged.take(limit).toList();
  }

  (Book, Book)? _findTwoBooksInText(String text, List<Book> books) {
    final x = _norm(text);
    final hits = <Book>[];
    for (final b in books) {
      final t = _norm(b.title);
      if (t.isEmpty) continue;
      if (x.contains(t)) hits.add(b);
      if (hits.length >= 2) break;
    }
    if (hits.length >= 2) return (hits[0], hits[1]);
    return null;
  }

  String _compareBooks(Book a, Book b, List<Category> cats) {
    String catName(String catId) {
      for (final c in cats) {
        if (c.id == catId) return c.name.trim();
      }
      return "Không rõ";
    }

    final priceA = a.isPaid ? "${a.price}đ" : "Free";
    final priceB = b.isPaid ? "${b.price}đ" : "Free";

    return [
      "So sánh 2 cuốn:",
      "- A: ${a.title}",
      "  Tác giả: ${a.author}",
      "  Thể loại: ${catName(a.categoryId)}",
      "  Giá: $priceA",
      "",
      "- B: ${b.title}",
      "  Tác giả: ${b.author}",
      "  Thể loại: ${catName(b.categoryId)}",
      "  Giá: $priceB",
    ].join("\n");
  }

  // ===== Helpers: intent detect (cũ) =====
  bool _askAuthor(String q) {
    final x = _norm(q);
    return x.contains('tac gia') || x.contains('author') || x.contains('ai viet') || x.contains('viet boi');
  }

  bool _askPrice(String q) {
    final x = _norm(q);
    return x.contains('gia') || x.contains('bao nhieu') || x.contains('cost') || x.contains('price');
  }

  bool _askDesc(String q) {
    final x = _norm(q);
    return x.contains('mo ta') ||
        x.contains('noi dung') ||
        x.contains('gioi thieu') ||
        x.contains('tom tat') ||
        x.contains('summary');
  }

  bool _askGoodOrNot(String q) {
    final x = _norm(q);
    return x.contains('co hay khong') || x.contains('hay khong') || x.contains('co hay') || x.contains('danh gia');
  }

  bool _isLikelyCategoryQuery(String q) {
    final x = _norm(q);
    return x.contains('the loai') || x.contains('genre') || x.contains('category') || x.contains('loai sach');
  }

  String _extractAskedCategory(String q) {
    final x = _norm(q);
    var s = x;
    s = s.replaceAll(RegExp(r'(?i)the\s*loai'), '');
    s = s.replaceAll(RegExp(r'(?i)genre'), '');
    s = s.replaceAll(RegExp(r'(?i)category'), '');
    s = s.replaceAll(RegExp(r'(?i)loai\s*sach'), '');
    s = s.trim();
    return s;
  }

  String _suggestExistingCategories(List<Category> categories, {String asked = ''}) {
    final cats = categories.map((c) => c.name.trim()).where((s) => s.isNotEmpty).toList();
    if (cats.isEmpty) return "Hiện hệ thống chưa có thể loại nào.";
    final lines = cats.map((c) => "- $c").join("\n");
    if (asked.isEmpty) {
      return "Trong hệ thống hiện có các thể loại:\n$lines";
    }
    return "Trong hệ thống chưa có thể loại \"$asked\". Hiện có:\n$lines";
  }

  Category? _matchCategory(String q, List<Category> categories) {
    final x = _norm(q);
    for (final c in categories) {
      final name = _norm(c.name);
      if (name.isEmpty) continue;

      if (x == name) return c;
      if (x.contains('the loai') && x.contains(name)) return c;
      if (x.contains(name) && x.contains('the loai')) return c;
    }
    return null;
  }

  Book? _findBookInText(String text, List<Book> books) {
    final x = _norm(text);
    if (x.isEmpty) return null;

    Book? best;
    var bestScore = 0;

    for (final b in books) {
      final t = _norm(b.title);
      if (t.isEmpty) continue;

      int score = 0;
      if (x.contains(t)) score += 30;
      if (t.contains(x) && x.length >= 4) score += 10;

      final words = x.split(' ').where((w) => w.length >= 3);
      for (final w in words) {
        if (t.contains(w)) score += 2;
      }

      if (score > bestScore) {
        bestScore = score;
        best = b;
      }
    }

    return bestScore >= 8 ? best : null;
  }

  Book? _findBookFromHistory(List<Map<String, String>> history, List<Book> books) {
    for (var i = history.length - 1; i >= 0; i--) {
      final content = (history[i]['content'] ?? '').toString();
      final b = _findBookInText(content, books);
      if (b != null) return b;
    }
    return null;
  }

  bool _looksLikeBookTopic(String text, List<Book> books, List<Category> categories) {
    final x = _norm(text);

    const kw = [
      'sach',
      'truyen',
      'tac gia',
      'gia',
      'the loai',
      'mo ta',
      'noi dung',
      'tom tat',
      'danh gia',
      'review',
      'doc',
      'mua',
      'free',
    ];
    if (kw.any(x.contains)) return true;

    for (final b in books) {
      final t = _norm(b.title);
      if (t.isNotEmpty && x.contains(t)) return true;
    }
    for (final c in categories) {
      final n = _norm(c.name);
      if (n.isNotEmpty && x.contains(n)) return true;
    }
    return false;
  }

  List<Book> _pickRelevantBooks(String q, List<Book> books, {int limit = 8}) {
    final x = _norm(q);
    final scored = <({Book b, int s})>[];

    for (final b in books) {
      final t = _norm(b.title);
      final a = _norm(b.author);
      final d = _norm(b.description);

      var s = 0;
      if (x.contains(t) || t.contains(x)) s += 12;
      if (x.contains(a) || a.contains(x)) s += 8;

      for (final w in x.split(' ').where((w) => w.length >= 3)) {
        if (t.contains(w)) s += 3;
        if (a.contains(w)) s += 2;
        if (d.contains(w)) s += 1;
      }

      if (s > 0) scored.add((b: b, s: s));
    }

    scored.sort((p, n) => n.s.compareTo(p.s));
    final picked = scored.take(limit).map((e) => e.b).toList();
    return picked.isEmpty ? books.take(limit).toList() : picked;
  }

  String _norm(String s) {
    var x = s.toLowerCase().trim();

    const from = 'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
    const to = 'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';
    for (var i = 0; i < from.length; i++) {
      x = x.replaceAll(from[i], to[i]);
    }

    x = x.replaceAll(RegExp(r'[^a-z0-9\s]'), ' ');
    x = x.replaceAll(RegExp(r'\s+'), ' ').trim();
    return x;
  }

  // ===== NO MARKDOWN: sanitize =====
  String _sanitize(String s) {
    var x = s.replaceAll('\r', '').trim();

    // remove markdown-ish symbols
    x = x.replaceAll('```', '');
    x = x.replaceAll('`', '');
    x = x.replaceAll('*', ''); // ✅ chặn luôn **/***
    x = x.replaceAll(RegExp(r'_{2,}'), '');
    x = x.replaceAll(RegExp(r'#{1,6}\s*'), '');

    // clean spacing
    x = x.replaceAll(RegExp(r'\n{3,}'), '\n\n');
    x = x.replaceAll(RegExp(r'[ \t]{2,}'), ' ');
    return x.trim();
  }
}
