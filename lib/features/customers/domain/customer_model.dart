class CustomerModel {
  final int? id;
  final String name;
  final String phone;
  final String? email;
  final int loyaltyPoints;
  final double totalSpent;
  final String createdAt;

  const CustomerModel({
    this.id,
    required this.name,
    required this.phone,
    this.email,
    this.loyaltyPoints = 0,
    this.totalSpent = 0,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'phone': phone,
      'email': email,
      'loyalty_points': loyaltyPoints,
      'total_spent': totalSpent,
      'created_at': createdAt,
    };
  }

  factory CustomerModel.fromMap(Map<String, dynamic> map) {
    return CustomerModel(
      id: map['id'] as int?,
      name: map['name'] as String,
      phone: map['phone'] as String,
      email: map['email'] as String?,
      loyaltyPoints: (map['loyalty_points'] as num).toInt(),
      totalSpent: (map['total_spent'] as num).toDouble(),
      createdAt: map['created_at'] as String,
    );
  }
}
