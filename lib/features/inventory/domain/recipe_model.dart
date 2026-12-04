class RecipeIngredientModel {
  final int ingredientId;
  final String ingredientName;
  final String unit;
  final double quantityPerServing;
  final double unitCost;

  const RecipeIngredientModel({
    required this.ingredientId,
    required this.ingredientName,
    required this.unit,
    required this.quantityPerServing,
    required this.unitCost,
  });

  double get costPerServing => quantityPerServing * unitCost;

  Map<String, Object?> toMap() => {
    'ingredient_id': ingredientId,
    'quantity_per_serving': quantityPerServing,
  };

  factory RecipeIngredientModel.fromMap(Map<String, Object?> map) {
    return RecipeIngredientModel(
      ingredientId: map['ingredient_id'] as int,
      ingredientName: map['ingredient_name']?.toString() ?? '',
      unit: map['unit']?.toString() ?? '',
      quantityPerServing: (map['quantity_per_serving'] as num).toDouble(),
      unitCost: (map['unit_cost'] as num?)?.toDouble() ?? 0,
    );
  }
}

class RecipeModel {
  final int? id;
  final String menuItemName;
  final String instructions;
  final List<RecipeIngredientModel> ingredients;
  final String? createdAt;
  final String? updatedAt;

  const RecipeModel({
    this.id,
    required this.menuItemName,
    this.instructions = '',
    this.ingredients = const [],
    this.createdAt,
    this.updatedAt,
  });

  double get totalCost => ingredients.fold(
    0,
    (total, ingredient) => total + ingredient.costPerServing,
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'menu_item_name': menuItemName,
    'instructions': instructions,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };
}
