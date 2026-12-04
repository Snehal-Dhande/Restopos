import 'package:flutter/material.dart';

import '../../data/inventory_repository.dart';
import '../../data/recipe_repository.dart';
import '../../domain/ingredient_model.dart';
import '../../domain/recipe_model.dart';

class AddRecipeScreen extends StatefulWidget {
  final int? recipeId;

  const AddRecipeScreen({super.key, this.recipeId});

  @override
  State<AddRecipeScreen> createState() => _AddRecipeScreenState();
}

class _AddRecipeScreenState extends State<AddRecipeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _instructionsController = TextEditingController();

  final Map<int, bool> _selected = {};
  final Map<int, TextEditingController> _quantityControllers = {};

  List<IngredientModel> _ingredients = [];
  bool _loading = true;
  bool _saving = false;

  bool get _isEditing => widget.recipeId != null;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final ingredients = await InventoryRepository.instance
          .getAllIngredients();

      RecipeModel? recipe;
      if (_isEditing) {
        recipe = await RecipeRepository.instance.getRecipeById(
          widget.recipeId!,
        );
      }

      if (!mounted) return;

      setState(() {
        _ingredients = ingredients;

        if (recipe != null) {
          _nameController.text = recipe.menuItemName;
          _instructionsController.text = recipe.instructions;

          for (final item in recipe.ingredients) {
            _selected[item.ingredientId] = true;
            _quantityControllers[item.ingredientId] = TextEditingController(
              text: item.quantityPerServing.toString(),
            );
          }
        }

        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showMessage('Could not load recipe data: $e');
    }
  }

  void _toggleIngredient(int id, bool selected) {
    setState(() {
      _selected[id] = selected;

      if (selected) {
        _quantityControllers.putIfAbsent(id, () => TextEditingController());
      } else {
        _quantityControllers.remove(id)?.dispose();
      }
    });
  }

  double get _estimatedCost {
    double total = 0;

    for (final ingredient in _ingredients) {
      if (_selected[ingredient.id] != true) continue;

      final quantity =
          double.tryParse(
            _quantityControllers[ingredient.id]?.text.trim() ?? '',
          ) ??
          0;

      total += quantity * ingredient.unitCost;
    }

    return total;
  }

  Future<void> _saveRecipe() async {
    if (!_formKey.currentState!.validate()) return;

    final selectedIngredients = <RecipeIngredientModel>[];

    for (final ingredient in _ingredients) {
      final id = ingredient.id;
      if (id == null || _selected[id] != true) continue;

      final quantity = double.tryParse(
        _quantityControllers[id]?.text.trim() ?? '',
      );

      if (quantity == null || quantity <= 0) {
        _showMessage('Enter a valid quantity for ${ingredient.name}.');
        return;
      }

      selectedIngredients.add(
        RecipeIngredientModel(
          ingredientId: id,
          ingredientName: ingredient.name,
          unit: ingredient.unit,
          quantityPerServing: quantity,
          unitCost: ingredient.unitCost,
        ),
      );
    }

    if (selectedIngredients.isEmpty) {
      _showMessage('Please select at least one ingredient.');
      return;
    }

    setState(() => _saving = true);

    try {
      final recipe = RecipeModel(
        id: widget.recipeId,
        menuItemName: _nameController.text.trim(),
        instructions: _instructionsController.text.trim(),
        ingredients: selectedIngredients,
      );

      await RecipeRepository.instance.saveRecipe(recipe);

      if (!mounted) return;

      _showMessage(
        _isEditing
            ? 'Recipe updated successfully!'
            : 'Recipe added successfully!',
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      _showMessage('Could not save recipe: $e');
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _instructionsController.dispose();

    for (final controller in _quantityControllers.values) {
      controller.dispose();
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Edit Recipe' : 'Add Recipe')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _ingredients.isEmpty
          ? _emptyInventory()
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _sectionTitle('Dish Details'),
                  const SizedBox(height: 12),

                  TextFormField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Menu item name',
                      hintText: 'Example: Veg Pizza',
                      prefixIcon: Icon(Icons.restaurant_menu),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Enter menu item name';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 14),

                  TextFormField(
                    controller: _instructionsController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Preparation instructions',
                      hintText: 'Optional recipe instructions',
                      prefixIcon: Icon(Icons.notes),
                      border: OutlineInputBorder(),
                    ),
                  ),

                  const SizedBox(height: 24),
                  _sectionTitle('Select Ingredients'),
                  const SizedBox(height: 6),

                  Text(
                    'Select ingredients and enter quantity required for one serving.',
                    style: theme.textTheme.bodySmall,
                  ),

                  const SizedBox(height: 12),

                  ..._ingredients.map(_ingredientTile),

                  const SizedBox(height: 16),

                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          const Icon(Icons.calculate_outlined, size: 30),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Estimated recipe cost',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  'Cost for one serving',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '₹${_estimatedCost.toStringAsFixed(2)}',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 22),

                  SizedBox(
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _saveRecipe,
                      icon: _saving
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save),
                      label: Text(
                        _saving
                            ? 'Saving...'
                            : _isEditing
                            ? 'Update Recipe'
                            : 'Save Recipe',
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.bold),
    );
  }

  Widget _ingredientTile(IngredientModel ingredient) {
    final id = ingredient.id!;
    final selected = _selected[id] == true;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          children: [
            CheckboxListTile(
              value: selected,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                ingredient.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                'Available: ${ingredient.currentQuantity} ${ingredient.unit}  •  '
                'Cost: ₹${ingredient.unitCost.toStringAsFixed(2)}/${ingredient.unit}',
              ),
              onChanged: (value) {
                _toggleIngredient(id, value ?? false);
              },
            ),
            if (selected)
              Padding(
                padding: const EdgeInsets.only(left: 48, bottom: 8),
                child: TextField(
                  controller: _quantityControllers[id],
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Quantity per serving',
                    suffixText: ingredient.unit,
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _emptyInventory() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.inventory_2_outlined, size: 56),
            const SizedBox(height: 12),
            const Text(
              'No ingredients available',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Add ingredients in Inventory before creating a recipe.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Back to Inventory'),
            ),
          ],
        ),
      ),
    );
  }
}
