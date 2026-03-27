// lib/models/voucher.dart
class Voucher {
  final String code; // uppercase
  final String type; // fixed | percent
  final int value;   // fixed = tiền, percent = 0..100
  final bool active;
  final int minOrder;
  final int maxUses;   // 0 = unlimited
  final int usedCount;

  const Voucher({
    required this.code,
    required this.type,
    required this.value,
    required this.active,
    required this.minOrder,
    required this.maxUses,
    required this.usedCount,
  });

  factory Voucher.fromMap(Map<dynamic, dynamic> m) {
    return Voucher(
      code: (m['code'] ?? '').toString(),
      type: (m['type'] ?? 'fixed').toString(),
      value: (m['value'] ?? 0) as int,
      active: (m['active'] ?? true) == true,
      minOrder: (m['minOrder'] ?? 0) as int,
      maxUses: (m['maxUses'] ?? 0) as int,
      usedCount: (m['usedCount'] ?? 0) as int,
    );
  }

  Map<String, dynamic> toMap() => {
        'code': code,
        'type': type,
        'value': value,
        'active': active,
        'minOrder': minOrder,
        'maxUses': maxUses,
        'usedCount': usedCount,
      };
}
