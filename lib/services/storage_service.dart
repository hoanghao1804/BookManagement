// lib/services/storage_service.dart
import 'dart:typed_data';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:uuid/uuid.dart';

class StorageService {
  final _storage = FirebaseStorage.instance;
  final _uuid = const Uuid();

  // ✅ GỐC (để admin_book_form_screen.dart không đỏ)
  Future<String> uploadBookCover({
    required Uint8List bytes,
    String? ext,
  }) async {
    final id = _uuid.v4();
    final safeExt = (ext == null || ext.isEmpty) ? "jpg" : ext.toLowerCase();
    final ref = _storage.ref().child("book_covers/$id.$safeExt");

    final meta = SettableMetadata(
      contentType: "image/$safeExt",
      cacheControl: "public,max-age=86400",
    );

    await ref.putData(bytes, meta);
    return await ref.getDownloadURL();
  }

  // ✅ FIX: upload avatar user (ghi đè 1 file cố định, khỏi sinh rác + giảm lỗi lặt vặt)
  // ✅ upload avatar user (ổn định, không object-not-found vớ vẩn)
  Future<String> uploadUserAvatar({
    required String uid,
    required Uint8List bytes,
    String? ext,
  }) async {
    final safeExt = "jpg";
    final ref = _storage.ref().child("avatars/$uid/avatar.$safeExt");

    final meta = SettableMetadata(contentType: "image/$safeExt");

    final snap = await ref.putData(bytes, meta); // ✅ đợi upload xong
    final url = await snap.ref.getDownloadURL(); // ✅ lấy URL từ đúng ref vừa upload

    return url;
  }
}
