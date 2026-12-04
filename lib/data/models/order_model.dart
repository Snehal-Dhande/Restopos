import 'dart:convert';

class OrderModel {
  final int? id;
  final int? customerId;
  final String orderNumber;
  final String orderType;
  final List<Map<String, dynamic>> items;
  final double subtotal;
  final double tax;
  final double total;
  final String? paymentMethod;
  final String paymentStatus;
  final String orderStatus;
  final String createdAt;

  const OrderModel({
    this.id,
    this.customerId,
    required this.orderNumber,
    required this.orderType,
    required this.items,
    required this.subtotal,
    required this.tax,
    required this.total,
    this.paymentMethod,
    this.paymentStatus = 'pending',
    this.orderStatus = 'placed',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
    'customer_id': customerId,
    'order_number': orderNumber,
    'order_type': orderType,
    'items': jsonEncode(items),
    'subtotal': subtotal,
    'tax': tax,
    'total': total,
    'payment_method': paymentMethod,
    'payment_status': paymentStatus,
    'order_status': orderStatus,
    'created_at': createdAt,
  };

  factory OrderModel.fromMap(Map<String, dynamic> map) {
    final decodedItems = jsonDecode(map['items'] as String) as List;
    return OrderModel(
      id: map['id'] as int?,
      customerId: map['customer_id'] as int?,
      orderNumber: map['order_number'] as String,
      orderType: map['order_type'] as String,
      items: decodedItems
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList(),
      subtotal: (map['subtotal'] as num).toDouble(),
      tax: (map['tax'] as num).toDouble(),
      total: (map['total'] as num).toDouble(),
      paymentMethod: map['payment_method'] as String?,
      paymentStatus: map['payment_status'] as String? ?? 'pending',
      orderStatus: map['order_status'] as String? ?? 'placed',
      createdAt: map['created_at'] as String,
    );
  }
}
