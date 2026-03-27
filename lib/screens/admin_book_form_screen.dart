// lib/screens/admin_book_form_screen.dart
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:uuid/uuid.dart';

import '../models/book.dart';
import '../models/category.dart';
import '../services/book_repository.dart';
import '../services/category_repository.dart';
import '../services/storage_service.dart';

class AdminBookFormScreen extends StatefulWidget {
  final Book? editing;
  const AdminBookFormScreen({super.key, this.editing});

  @override
  State<AdminBookFormScreen> createState() => _AdminBookFormScreenState();
}

class _AdminBookFormScreenState extends State<AdminBookFormScreen> {
  final _bookRepo = BookRepository();
  final _catRepo = CategoryRepository();
  final _storage = StorageService();

  final _title = TextEditingController();
  final _author = TextEditingController();
  final _publisher = TextEditingController();
  final _desc = TextEditingController();
  final _pdf = TextEditingController();
  final _imageUrl = TextEditingController();
  final _price = TextEditingController();

  String? _categoryId;
  bool _isPaid = false;
  bool _saving = false;

  Uint8List? _pickedImageBytes;
  String _pickedExt = "jpg";

  // ===== Pastel xanh nhạt đồng bộ =====
  static const _bg = Color(0xFFF6F8FF);
  static const _stroke = Color(0xFFE6EAF2);
  static const _blue1 = Color(0xFF6EA8FF);
  static const _blue2 = Color(0xFFBFD9FF);
  static const _danger = Color(0xFFE74C3C);

  @override
  void initState() {
    super.initState();
    final b = widget.editing;
    if (b != null) {
      _categoryId = b.categoryId;
      _title.text = b.title;
      _author.text = b.author;
      _publisher.text = b.publisher;
      _desc.text = b.description;
      _pdf.text = b.pdfUrl;
      _imageUrl.text = b.imageUrl;
      _isPaid = b.isPaid;
      _price.text = b.price.toString();
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _author.dispose();
    _publisher.dispose();
    _desc.dispose();
    _pdf.dispose();
    _imageUrl.dispose();
    _price.dispose();
    super.dispose();
  }

  InputDecoration _dec({
    required String label,
    String? hint,
    IconData? icon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: icon == null ? null : Icon(icon),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _stroke),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: _blue1.withOpacity(.85), width: 1.2),
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: _stroke),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: child,
      ),
    );
  }

  Future<void> _pickImage() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: false,
      withData: true,
    );
    if (res == null || res.files.isEmpty) return;

    final f = res.files.first;
    final bytes = f.bytes;
    if (bytes == null) return;

    setState(() {
      _pickedImageBytes = bytes;
      _pickedExt = (f.extension ?? "jpg").toLowerCase();
      if (_pickedExt.isEmpty) _pickedExt = "jpg";
    });
  }

  Future<void> _save(List<Category> cats) async {
    if (_saving) return;

    final catId = _categoryId ?? (cats.isNotEmpty ? cats.first.id : "");
    if (catId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Chưa có thể loại.")),
      );
      return;
    }

    final title = _title.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Thiếu tên sách.")),
      );
      return;
    }

    final pdfUrl = _pdf.text.trim();
    if (pdfUrl.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Thiếu link PDF.")),
      );
      return;
    }

    final price = int.tryParse(_price.text.trim()) ?? 0;
    if (_isPaid && price <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Sách tốn phí phải có giá > 0.")),
      );
      return;
    }

    setState(() => _saving = true);

    try {
      // 1) imageUrl: ưu tiên ảnh chọn -> upload, không thì lấy url nhập
      String imageUrl = widget.editing?.imageUrl ?? "";

      if (_pickedImageBytes != null) {
        imageUrl = await _storage.uploadBookCover(bytes: _pickedImageBytes!, ext: _pickedExt);
      } else if (_imageUrl.text.trim().isNotEmpty) {
        imageUrl = _imageUrl.text.trim();
      }

      final now = DateTime.now().toIso8601String();
      final id = widget.editing?.id ?? const Uuid().v4();

      // ⚠️ Book model của em có thể khác field.
      // Mình giữ cấu trúc phổ biến như trước em dùng.
      final book = Book(
        id: id,
        categoryId: catId,
        title: title,
        author: _author.text.trim(),
        publisher: _publisher.text.trim(),
        description: _desc.text.trim(),
        imageUrl: imageUrl,
        pdfUrl: pdfUrl,
        isPaid: _isPaid,
        price: _isPaid ? price : 0,
        createdAt: widget.editing?.createdAt ?? now,
        updatedAt: now,
      );

      if (widget.editing == null) {
        await _bookRepo.addBook(book);
      } else {
        await _bookRepo.updateBook(book);
      }

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Đã lưu sách.")),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Lỗi lưu: $e")),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ✅ preview bìa: THON + không crop (contain)
  Widget _coverPreview() {
    const ratio = 2 / 3;

    final typed = _imageUrl.text.trim();
    final existing = widget.editing?.imageUrl ?? "";
    final url = typed.isNotEmpty ? typed : existing;

    Widget img;
    if (_pickedImageBytes != null) {
      img = Image.memory(_pickedImageBytes!, fit: BoxFit.contain, filterQuality: FilterQuality.high);
    } else if (url.isNotEmpty) {
      img = Image.network(
        url,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, __, ___) => Container(
          color: _blue1.withOpacity(.08),
          child: const Center(
            child: Icon(Icons.broken_image_outlined, size: 48, color: Colors.black38),
          ),
        ),
      );
    } else {
      img = Container(
        color: _blue1.withOpacity(.08),
        child: const Center(
          child: Icon(Icons.image_outlined, size: 48, color: Colors.black38),
        ),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: _stroke),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.all(8),
              child: AspectRatio(aspectRatio: ratio, child: img),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.editing != null;

    return StreamBuilder<List<Category>>(
      stream: _catRepo.watchCategories(),
      builder: (context, snap) {
        final cats = snap.data ?? const <Category>[];
        _categoryId ??= (cats.isNotEmpty ? cats.first.id : null);

        return Scaffold(
          backgroundColor: _bg,

          // ✅ AppBar gradient + nút Lưu đẹp
          appBar: AppBar(
            elevation: 0,
            foregroundColor: Colors.white,
            title: Text(
              isEdit ? "Sửa sách" : "Thêm sách",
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
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: _blue1,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: _saving ? null : () => _save(cats),
                  icon: _saving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check_rounded),
                  label: Text(
                    _saving ? "Đang lưu" : "Lưu",
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ],
          ),

          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // ===== Ảnh bìa (giữ nguyên logic, chỉ thêm màu) =====
              _card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Ảnh bìa", style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                    const SizedBox(height: 10),
                    _coverPreview(),
                    const SizedBox(height: 10),

                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: _blue1,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onPressed: _pickImage,
                            icon: const Icon(Icons.photo_library_outlined),
                            label: const Text("Chọn ảnh", style: TextStyle(fontWeight: FontWeight.w900)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        IconButton.filledTonal(
                          tooltip: "Xoá ảnh đã chọn",
                          style: IconButton.styleFrom(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          ),
                          onPressed: (_pickedImageBytes == null && _imageUrl.text.trim().isEmpty)
                              ? null
                              : () => setState(() {
                                    _pickedImageBytes = null;
                                    _imageUrl.clear();
                                  }),
                          icon: const Icon(Icons.delete_outline_rounded),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),
                    TextField(
                      controller: _imageUrl,
                      onChanged: (_) => setState(() {}),
                      decoration: _dec(
                        label: "Hoặc nhập link ảnh",
                        hint: "https://example.com/cover.jpg",
                        icon: Icons.link_rounded,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // ===== Thông tin =====
              _card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Thông tin", style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                    const SizedBox(height: 12),

                    DropdownButtonFormField<String>(
                      value: _categoryId,
                      items: cats
                          .map((c) => DropdownMenuItem<String>(
                                value: c.id,
                                child: Text(c.name),
                              ))
                          .toList(),
                      onChanged: (v) => setState(() => _categoryId = v),
                      decoration: _dec(label: "Thể loại", icon: Icons.category_outlined),
                    ),

                    const SizedBox(height: 12),
                    TextField(controller: _title, decoration: _dec(label: "Tên sách", icon: Icons.book_outlined)),
                    const SizedBox(height: 12),
                    TextField(controller: _author, decoration: _dec(label: "Tác giả", icon: Icons.edit_outlined)),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _publisher,
                      decoration: _dec(label: "Nhà xuất bản", icon: Icons.apartment_outlined),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _desc,
                      minLines: 3,
                      maxLines: 7,
                      decoration: _dec(label: "Mô tả", icon: Icons.notes_outlined),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // ===== Nội dung + Giá =====
              _card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Nội dung", style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                    const SizedBox(height: 12),

                    TextField(
                      controller: _pdf,
                      decoration: _dec(
                        label: "Link PDF / link đọc",
                        hint: "https://...",
                        icon: Icons.picture_as_pdf_outlined,
                      ),
                    ),

                    const SizedBox(height: 12),

                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: _stroke),
                      ),
                      child: SwitchListTile(
                        value: _isPaid,
                        onChanged: (v) => setState(() => _isPaid = v),
                        title: const Text("Tốn phí", style: TextStyle(fontWeight: FontWeight.w900)),
                        subtitle: Text(
                          _isPaid ? "User phải mua mới đọc" : "Miễn phí, đọc luôn",
                          style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w600),
                        ),
                        secondary: Icon(_isPaid ? Icons.sell_outlined : Icons.verified_outlined, color: _blue1),
                      ),
                    ),

                    if (_isPaid) ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: _price,
                        keyboardType: TextInputType.number,
                        decoration: _dec(label: "Giá (VND)", icon: Icons.payments_outlined),
                      ),
                      const SizedBox(height: 8),
                      const Row(
                        children: [
                          Icon(Icons.info_outline, size: 16, color: _danger),
                          SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              "Giá phải > 0 khi bật tốn phí.",
                              style: TextStyle(color: _danger, fontWeight: FontWeight.w700, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // ✅ Nút lưu dưới cùng (đẹp + đồng bộ)
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _blue1,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: _saving ? null : () => _save(cats),
                  icon: _saving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.save_rounded),
                  label: Text(
                    _saving ? "Đang lưu..." : (isEdit ? "Lưu thay đổi" : "Thêm sách"),
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ),
        );
      },
    );
  }
}
