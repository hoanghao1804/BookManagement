// lib/models/order.dart
class OrderLine {
  final String bookId;
  final String title;
  final int price;
  final int qty;

  const OrderLine({
    required this.bookId,
    required this.title,
    required this.price,
    required this.qty,
  });

  factory OrderLine.fromMap(Map map) => OrderLine(
        bookId: (map['bookId'] ?? '').toString(),
        title: (map['title'] ?? '').toString(),
        price: (map['price'] ?? 0) as int,
        qty: (map['qty'] ?? 1) as int,
      );

  Map<String, dynamic> toMap() => {
        'bookId': bookId,
        'title': title,
        'price': price,
        'qty': qty,
      };
}

class Order {
  final String id;
  final String userId;
  final String userEmail;
  final String phone;
  final String address;

  /// total = tổng cuối (sau giảm)
  final int total;

  final String status;
  final String paymentMethod;
  final String createdAt;
  final List<OrderLine> lines;

  // ✅ NEW (optional)
  final int subTotal;        // trước giảm
  final int discountAmount;  // số tiền giảm
  final String? voucherCode; // mã voucher hoặc RANK_GOLD/RANK_DIAMOND

  const Order({
    required this.id,
    required this.userId,
    required this.userEmail,
    required this.phone,
    required this.address,
    required this.total,
    required this.status,
    required this.paymentMethod,
    required this.createdAt,
    required this.lines,
    this.subTotal = 0,
    this.discountAmount = 0,
    this.voucherCode,
  });

  factory Order.fromMap(String id, Map map) {
    final rawLines = map['lines'];
    final lines = <OrderLine>[];
    if (rawLines is List) {
      for (final e in rawLines) {
        if (e is Map) lines.add(OrderLine.fromMap(e));
      }
    }

    return Order(
      id: id,
      userId: (map['userId'] ?? '').toString(),
      userEmail: (map['userEmail'] ?? '').toString(),
      phone: (map['phone'] ?? '').toString(),
      address: (map['address'] ?? '').toString(),
      total: (map['total'] ?? 0) as int,
      status: (map['status'] ?? 'pending').toString(),
      paymentMethod: (map['paymentMethod'] ?? '').toString(),
      createdAt: (map['createdAt'] ?? '').toString(),
      lines: lines,
      subTotal: (map['subTotal'] ?? map['total'] ?? 0) as int,
      discountAmount: (map['discountAmount'] ?? 0) as int,
      voucherCode: map['voucherCode']?.toString(),
    );
  }

  Map<String, dynamic> toMap() => {
        'userId': userId,
        'userEmail': userEmail,
        'phone': phone,
        'address': address,
        'total': total,
        'status': status,
        'paymentMethod': paymentMethod,
        'createdAt': createdAt,
        'lines': lines.map((e) => e.toMap()).toList(),
        'subTotal': subTotal,
        'discountAmount': discountAmount,
        if (voucherCode != null) 'voucherCode': voucherCode,
      };
}
