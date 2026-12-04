import 'package:sqflite/sqflite.dart';

import '../../../data/database/app_database.dart';
import '../domain/recipe_model.dart';

class RecipeRepository {
  RecipeRepository._();

  static final RecipeRepository instance = RecipeRepository._();

  Future<Database> get _db async => AppDatabase.instance.database;

  Future<List<RecipeModel>> getAllRecipes() async {
    final db = await _db;
    final rows = await db.query(
      'recipes',
      orderBy: 'menu_item_name COLLATE NOCASE ASC',
    );

    final recipes = <RecipeModel>[];
    for (final row in rows) {
      final recipe = await getRecipeById(row['id'] as int);
      if (recipe != null) recipes.add(recipe);
    }
    return recipes;
  }

  Future<RecipeModel?> getRecipeById(int id) async {
    final db = await _db;
    final rows = await db.query(
      'recipes',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;

    final row = rows.first;
    final ingredientRows = await db.rawQuery(
      '''
      SELECT
        ri.ingredient_id,
        ri.quantity_per_serving,
        i.name AS ingredient_name,
        i.unit,
        i.unit_cost
      FROM recipe_ingredients ri
      INNER JOIN inventory_items i ON i.id = ri.ingredient_id
      WHERE ri.recipe_id = ?
      ORDER BY i.name COLLATE NOCASE ASC
      ''',
      [id],
    );

    return RecipeModel(
      id: id,
      menuItemName: row['menu_item_name']?.toString() ?? '',
      instructions: row['instructions']?.toString() ?? '',
      ingredients: ingredientRows
          .map((item) => RecipeIngredientModel.fromMap(item))
          .toList(),
      createdAt: row['created_at']?.toString(),
      updatedAt: row['updated_at']?.toString(),
    );
  }

  Future<RecipeModel?> getRecipeByMenuItemName(String name) async {
    final db = await _db;
    final rows = await db.query(
      'recipes',
      columns: ['id'],
      where: 'LOWER(TRIM(menu_item_name)) = LOWER(TRIM(?))',
      whereArgs: [name.trim()],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return getRecipeById(rows.first['id'] as int);
  }

  /// Returns the maximum number of servings currently possible for each
  /// menu item that has a saved recipe. Menu items without recipes are omitted
  /// so the POS can continue treating them as untracked items.
  Future<Map<String, int>> getAvailableServingsForMenuItems(
    Iterable<String> menuItemNames,
  ) async {
    final result = <String, int>{};
    for (final name in menuItemNames) {
      final recipe = await getRecipeByMenuItemName(name);
      if (recipe == null) continue;

      if (recipe.ingredients.isEmpty) {
        result[recipe.menuItemName] = 0;
        continue;
      }

      final db = await _db;
      var availableServings = double.infinity;
      for (final recipeIngredient in recipe.ingredients) {
        if (recipeIngredient.quantityPerServing <= 0) {
          availableServings = 0;
          break;
        }

        final rows = await db.query(
          'inventory_items',
          columns: ['current_quantity'],
          where: 'id = ?',
          whereArgs: [recipeIngredient.ingredientId],
          limit: 1,
        );

        if (rows.isEmpty) {
          availableServings = 0;
          break;
        }

        final currentQuantity =
            (rows.first['current_quantity'] as num?)?.toDouble() ?? 0;
        final possible = currentQuantity / recipeIngredient.quantityPerServing;
        if (possible < availableServings) availableServings = possible;
      }

      result[recipe.menuItemName] = availableServings.isFinite
          ? availableServings.floor().clamp(0, 1 << 30).toInt()
          : 0;
    }
    return result;
  }

  Future<int> saveRecipe(RecipeModel recipe) async {
    final db = await _db;
    final name = recipe.menuItemName.trim();

    if (name.isEmpty) throw ArgumentError('Menu item name is required.');
    if (recipe.ingredients.isEmpty) {
      throw ArgumentError('Add at least one ingredient to the recipe.');
    }

    final seenIngredientIds = <int>{};
    for (final ingredient in recipe.ingredients) {
      if (!ingredient.quantityPerServing.isFinite ||
          ingredient.quantityPerServing <= 0) {
        throw ArgumentError('Ingredient quantities must be greater than zero.');
      }
      if (!seenIngredientIds.add(ingredient.ingredientId)) {
        throw ArgumentError('An ingredient is added more than once.');
      }
    }

    final now = DateTime.now().toIso8601String();
    return db.transaction((txn) async {
      int recipeId;
      final existing = await txn.query(
        'recipes',
        columns: ['id'],
        where: 'LOWER(TRIM(menu_item_name)) = LOWER(TRIM(?))',
        whereArgs: [name],
        limit: 1,
      );

      if (recipe.id != null) {
        final byId = await txn.query(
          'recipes',
          columns: ['id'],
          where: 'id = ?',
          whereArgs: [recipe.id],
          limit: 1,
        );
        if (byId.isEmpty) throw StateError('Recipe not found.');
        if (existing.isNotEmpty && existing.first['id'] != recipe.id) {
          throw StateError('A recipe with this menu item name already exists.');
        }

        recipeId = recipe.id!;
        await txn.update(
          'recipes',
          {
            'menu_item_name': name,
            'instructions': recipe.instructions.trim(),
            'updated_at': now,
          },
          where: 'id = ?',
          whereArgs: [recipeId],
        );
        await txn.delete(
          'recipe_ingredients',
          where: 'recipe_id = ?',
          whereArgs: [recipeId],
        );
      } else if (existing.isNotEmpty) {
        recipeId = existing.first['id'] as int;
        await txn.update(
          'recipes',
          {'instructions': recipe.instructions.trim(), 'updated_at': now},
          where: 'id = ?',
          whereArgs: [recipeId],
        );
        await txn.delete(
          'recipe_ingredients',
          where: 'recipe_id = ?',
          whereArgs: [recipeId],
        );
      } else {
        recipeId = await txn.insert('recipes', {
          'menu_item_name': name,
          'instructions': recipe.instructions.trim(),
          'created_at': now,
          'updated_at': now,
        });
      }

      for (final ingredient in recipe.ingredients) {
        await txn.insert('recipe_ingredients', {
          'recipe_id': recipeId,
          'ingredient_id': ingredient.ingredientId,
          'quantity_per_serving': ingredient.quantityPerServing,
        });
      }
      return recipeId;
    });
  }

  Future<void> deleteRecipe(int recipeId) async {
    final db = await _db;
    await db.delete('recipes', where: 'id = ?', whereArgs: [recipeId]);
  }

  Future<double> calculateRecipeCost(int recipeId) async {
    final recipe = await getRecipeById(recipeId);
    if (recipe == null) throw StateError('Recipe not found.');
    return recipe.totalCost;
  }
}
