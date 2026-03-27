// lib/services/voucher_repository.dart
import 'package:firebase_database/firebase_database.dart';
import '../models/voucher.dart';

class VoucherApplyResult {
  final bool ok;
  final String message;
  final String? code;
  final int discount;

  const VoucherApplyResult({
    required this.ok,
    required this.message,
    required this.code,
    required this.discount,
  });
}

class VoucherRepository {
  DatabaseReference _r(String path) => FirebaseDatabase.instance.ref(path);

  // ========= Rank voucher =========
  // Code để user "lưu" trong kho voucher và chọn khi thanh toán
  static const String rankGoldCode = 'RANK_GOLD';
  static const String rankDiamondCode = 'RANK_DIAMOND';

  // theo yêu cầu: Vàng 150k, Kim cương 300k (dùng 1 lần)
  static const int goldDiscount = 150000;
  static const int diamondDiscount = 300000;

  bool _isRankCode(String codeRaw) {
    final c = codeRaw.trim().toUpperCase();
    return c == rankGoldCode || c == rankDiamondCode;
  }

  String? _rankKeyFromCode(String codeRaw) {
    final c = codeRaw.trim().toUpperCase();
    if (c == rankGoldCode) return 'gold';
    if (c == rankDiamondCode) return 'diamond';
    return null;
  }

  bool _rankEligible({required String rankKey, required String? userRank}) {
    // userRank expected: "Bạc" | "Vàng" | "Kim cương"
    final r = (userRank ?? '').trim();

    if (rankKey == 'gold') {
      return r == 'Vàng' || r == 'Kim cương';
    }
    if (rankKey == 'diamond') {
      return r == 'Kim cương';
    }
    return false;
  }

  int rankDiscountOf(String rankKey) {
    if (rankKey == 'gold') return goldDiscount;
    if (rankKey == 'diamond') return diamondDiscount;
    return 0;
  }

  // ========= Admin =========
  Stream<List<Voucher>> watchAll() {
    return _r('vouchers').onValue.map((e) {
      final v = e.snapshot.value;
      if (v is! Map) return <Voucher>[];

      final items = <Voucher>[];

      for (final en in v.entries) {
        final codeKey = en.key.toString().toUpperCase();

        if (en.value is Map) {
          final map = Map<dynamic, dynamic>.from(en.value as Map);

          // ✅ FIX: nếu DB không lưu field 'code' thì tự gán từ key
          map.putIfAbsent('code', () => codeKey);

          items.add(Voucher.fromMap(map));
        }
      }

      items.sort((a, b) => a.code.compareTo(b.code));
      return items;
    }).asBroadcastStream();
  }

  Future<void> upsert(Voucher v) async {
    final code = v.code.trim().toUpperCase();
    await _r('vouchers/$code').set(v.toMap());
  }

  Future<void> delete(String code) async {
    await _r('vouchers/${code.trim().toUpperCase()}').remove();
  }

  // ========= User =========
  Future<Voucher?> getByCode(String codeRaw) async {
    final code = codeRaw.trim().toUpperCase();
    if (code.isEmpty) return null;

    final snap = await _r('vouchers/$code').get();
    if (!snap.exists) return null;

    final v = snap.value;
    if (v is! Map) return null;

    final map = Map<dynamic, dynamic>.from(v);
    map.putIfAbsent('code', () => code); // ✅ FIX giống watchAll
    return Voucher.fromMap(map);
  }

  Future<int> getRankUsedCount({required String uid, required String rankKey}) async {
    final snap = await _r('rank_voucher_uses/$uid/$rankKey').get();
    if (!snap.exists) return 0;
    final v = snap.value;
    if (v is int) return v;
    return int.tryParse(v.toString()) ?? 0;
  }

  Future<bool> canUseRankVoucher({required String uid, required String rankKey}) async {
    final used = await getRankUsedCount(uid: uid, rankKey: rankKey);
    return used < 1;
  }

  Future<void> consumeRankVoucher({required String uid, required String rankKey}) async {
    final ref = _r('rank_voucher_uses/$uid/$rankKey');
    await ref.runTransaction((value) {
      final cur = (value as int?) ?? 0;
      return Transaction.success(cur + 1);
    });
  }

  // ✅ Dùng chung: admin voucher -> voucher_uses, rank voucher -> rank_voucher_uses
  Future<bool> hasUserUsedVoucher({required String uid, required String code}) async {
    final c = code.trim().toUpperCase();

    // Rank voucher: check usedCount >= 1
    if (_isRankCode(c)) {
      final key = _rankKeyFromCode(c);
      if (key == null) return false;
      final used = await getRankUsedCount(uid: uid, rankKey: key);
      return used >= 1;
    }

    // Admin voucher
    final snap = await _r('voucher_uses/$uid/$c').get();
    return snap.exists;
  }

  int _computeDiscount(Voucher v, int subTotal) {
    if (!v.active) return 0;
    if (subTotal < v.minOrder) return 0;
    if (v.maxUses > 0 && v.usedCount >= v.maxUses) return 0;

    int discount = 0;
    if (v.type == 'percent') {
      discount = (subTotal * v.value / 100).floor();
    } else {
      discount = v.value;
    }

    if (discount < 0) discount = 0;
    if (discount > subTotal) discount = subTotal;
    return discount;
  }

  /// ✅ UPDATED (nhưng vẫn tương thích code cũ):
  /// - code cũ vẫn gọi được vì userRank là optional
  /// - Rank voucher dùng code: RANK_GOLD / RANK_DIAMOND
  Future<VoucherApplyResult> validateForUser({
    required String uid,
    required String codeRaw,
    required int subTotal,
    String? userRank, // ✅ NEW optional
  }) async {
    final code = codeRaw.trim().toUpperCase();

    if (code.isEmpty) {
      return const VoucherApplyResult(ok: false, message: "Nhập mã trước đã.", code: null, discount: 0);
    }

    // ===== 1) Rank voucher =====
    if (_isRankCode(code)) {
      final rankKey = _rankKeyFromCode(code);
      if (rankKey == null) {
        return const VoucherApplyResult(ok: false, message: "Voucher rank không hợp lệ.", code: null, discount: 0);
      }

      // bắt buộc check rank
      if (!_rankEligible(rankKey: rankKey, userRank: userRank)) {
        return VoucherApplyResult(
          ok: false,
          message: rankKey == 'gold'
              ? "Voucher này chỉ dành cho rank Vàng/Kim cương."
              : "Voucher này chỉ dành cho rank Kim cương.",
          code: null,
          discount: 0,
        );
      }

      final canUse = await canUseRankVoucher(uid: uid, rankKey: rankKey);
      if (!canUse) {
        return const VoucherApplyResult(ok: false, message: "Voucher rank này đã dùng rồi.", code: null, discount: 0);
      }

      int d = rankDiscountOf(rankKey);
      if (d > subTotal) d = subTotal;

      if (d <= 0) {
        return const VoucherApplyResult(ok: false, message: "Voucher rank không đủ điều kiện.", code: null, discount: 0);
      }

      return VoucherApplyResult(ok: true, message: "Áp dụng voucher rank thành công ✅", code: code, discount: d);
    }

    // ===== 2) Admin voucher (giữ nguyên y chang logic của em) =====
    final v = await getByCode(code);
    if (v == null) {
      return const VoucherApplyResult(ok: false, message: "Mã không tồn tại.", code: null, discount: 0);
    }

    final used = await hasUserUsedVoucher(uid: uid, code: code);
    if (used) {
      return const VoucherApplyResult(ok: false, message: "Bạn đã dùng mã này rồi.", code: null, discount: 0);
    }

    final d = _computeDiscount(v, subTotal);
    if (d <= 0) {
      return const VoucherApplyResult(ok: false, message: "Mã không đủ điều kiện / đã hết lượt.", code: null, discount: 0);
    }

    return VoucherApplyResult(ok: true, message: "Áp dụng thành công ✅", code: code, discount: d);
  }

  /// ✅ UPDATED:
  /// - Rank voucher: consumeRankVoucher (1 lần)
  /// - Admin voucher: giữ nguyên voucher_uses + usedCount
  Future<void> consumeVoucher({
    required String uid,
    required String codeRaw,
  }) async {
    final code = codeRaw.trim().toUpperCase();
    if (code.isEmpty) return;

    // Rank voucher
    if (_isRankCode(code)) {
      final rankKey = _rankKeyFromCode(code);
      if (rankKey == null) return;
      await consumeRankVoucher(uid: uid, rankKey: rankKey);
      return;
    }

    // Admin voucher
    await _r('voucher_uses/$uid/$code').set(true);

    final ref = _r('vouchers/$code/usedCount');
    await ref.runTransaction((value) {
      final cur = (value as int?) ?? 0;
      return Transaction.success(cur + 1);
    });
  }
}
