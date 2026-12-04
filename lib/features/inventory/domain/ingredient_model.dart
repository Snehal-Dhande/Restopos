class IngredientModel {
  final int? id;
  final String name;
  final String category;
  final String unit;
  final double currentQuantity;
  final double minimumQuantity;
  final double unitCost;
  final String? createdAt;
  final String? updatedAt;

  const IngredientModel({
    this.id,
    required this.name,
    required this.category,
    required this.unit,
    required this.currentQuantity,
    required this.minimumQuantity,
    required this.unitCost,
    this.createdAt,
    this.updatedAt,
  });

  bool get isOutOfStock => currentQuantity <= 0;
  bool get isLowStock => !isOutOfStock && currentQuantity <= minimumQuantity;

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name.trim(),
    'category': category,
    'unit': unit,
    'current_quantity': currentQuantity,
    'minimum_quantity': minimumQuantity,
    'unit_cost': unitCost,
    'created_at': createdAt ?? DateTime.now().toIso8601String(),
    'updated_at': updatedAt ?? DateTime.now().toIso8601String(),
  };

  factory IngredientModel.fromMap(Map<String, Object?> map) {
    return IngredientModel(
      id: map['id'] as int?,
      name: map['name']?.toString() ?? '',
      category: map['category']?.toString() ?? 'Other',
      unit: map['unit']?.toString() ?? 'pieces',
      currentQuantity: (map['current_quantity'] as num?)?.toDouble() ?? 0,
      minimumQuantity: (map['minimum_quantity'] as num?)?.toDouble() ?? 0,
      unitCost: (map['unit_cost'] as num?)?.toDouble() ?? 0,
      createdAt: map['created_at']?.toString(),
      updatedAt: map['updated_at']?.toString(),
    );
  }

  IngredientModel copyWith({
    int? id,
    String? name,
    String? category,
    String? unit,
    double? currentQuantity,
    double? minimumQuantity,
    double? unitCost,
    String? createdAt,
    String? updatedAt,
  }) => IngredientModel(
    id: id ?? this.id,
    name: name ?? this.name,
    category: category ?? this.category,
    unit: unit ?? this.unit,
    currentQuantity: currentQuantity ?? this.currentQuantity,
    minimumQuantity: minimumQuantity ?? this.minimumQuantity,
    unitCost: unitCost ?? this.unitCost,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}
