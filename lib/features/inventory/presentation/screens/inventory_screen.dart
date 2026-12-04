import 'package:flutter/material.dart';

import '../../data/inventory_repository.dart';
import '../../domain/ingredient_model.dart';
import '../widgets/inventory_card.dart';
import 'add_ingredient_screen.dart';
import 'recipe_list_screen.dart';
import 'stock_history_screen.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  static const Color green = Color(0xFF176B4D);
  static const Color cream = Color(0xFFFFF9F0);

  final TextEditingController _searchController = TextEditingController();

  List<IngredientModel> _ingredients = [];

  Map<String, int> _counts = {'total': 0, 'low': 0, 'out': 0};

  bool _isLoading = true;
  String _selectedFilter = 'All';

  @override
  void initState() {
    super.initState();
    _loadInventory();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // LOAD INVENTORY
  Future<void> _loadInventory() async {
    try {
      final ingredients = await InventoryRepository.instance.getAllIngredients(
        search: _searchController.text.trim(),
      );

      final counts = await InventoryRepository.instance.getInventoryCounts();

      if (!mounted) return;

      setState(() {
        _ingredients = ingredients;
        _counts = counts;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() => _isLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to load inventory: $error')),
      );
    }
  }

  // FILTER INGREDIENTS
  List<IngredientModel> get _filteredIngredients {
    if (_selectedFilter == 'Low Stock') {
      return _ingredients.where((item) => item.isLowStock).toList();
    }

    if (_selectedFilter == 'Out of Stock') {
      return _ingredients.where((item) => item.isOutOfStock).toList();
    }

    return _ingredients;
  }

  // OPEN ADD / EDIT INGREDIENT SCREEN
  Future<void> _openIngredientForm([IngredientModel? ingredient]) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AddIngredientScreen(ingredient: ingredient),
      ),
    );

    if (result == true) {
      await _loadInventory();
    }
  }

  // OPEN RECIPE MANAGEMENT
  Future<void> _openRecipeManagement() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const RecipeListScreen()),
    );

    if (mounted) {
      await _loadInventory();
    }
  }

  // STOCK IN / STOCK OUT DIALOG
  Future<void> _openStockDialog(
    IngredientModel ingredient, {
    required bool isStockIn,
  }) async {
    final quantityController = TextEditingController();
    final noteController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          '${isStockIn ? 'Stock In' : 'Stock Out'} - ${ingredient.name}',
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: quantityController,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Quantity (${ingredient.unit})',
                  border: const OutlineInputBorder(),
                ),
                validator: (value) {
                  final quantity = double.tryParse(value?.trim() ?? '');

                  if (quantity == null || !quantity.isFinite || quantity <= 0) {
                    return 'Enter a quantity greater than zero';
                  }

                  if (!isStockIn && quantity > ingredient.currentQuantity) {
                    return 'Available stock: ${ingredient.currentQuantity}';
                  }

                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteController,
                decoration: const InputDecoration(
                  labelText: 'Note (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, false);
            },
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await InventoryRepository.instance.adjustStock(
          ingredientId: ingredient.id!,
          quantity: double.parse(quantityController.text.trim()),
          add: isStockIn,
          note: noteController.text.trim(),
        );

        await _loadInventory();

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isStockIn
                  ? 'Stock added successfully'
                  : 'Stock removed successfully',
            ),
            backgroundColor: green,
          ),
        );
      } catch (error) {
        if (!mounted) return;

        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Stock update failed: $error')));
      }
    }

    quantityController.dispose();
    noteController.dispose();
  }

  // DELETE INGREDIENT
  Future<void> _deleteIngredient(IngredientModel ingredient) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete ingredient?'),
        content: Text(
          'Delete ${ingredient.name} and its stock history? '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, false);
            },
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, true);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await InventoryRepository.instance.deleteIngredient(ingredient.id!);

      await _loadInventory();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ingredient deleted successfully'),
          backgroundColor: green,
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Cannot delete this ingredient. It may be used in a recipe. '
            'Remove it from the recipe first.',
          ),
        ),
      );
    }
  }

  // SUMMARY CARD
  Widget _summaryCard({
    required String title,
    required int count,
    required Color color,
    required IconData icon,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 5,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color),
            const SizedBox(height: 8),
            Text(
              '$count',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            Text(
              title,
              style: const TextStyle(color: Colors.grey, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  // STOCK HISTORY
  Future<void> _openStockHistory() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const StockHistoryScreen()),
    );

    if (mounted) {
      await _loadInventory();
    }
  }

  @override
  Widget build(BuildContext context) {
    final visibleIngredients = _filteredIngredients;

    return Scaffold(
      backgroundColor: cream,

      // APP BAR
      appBar: AppBar(
        title: const Text(
          'Inventory Management',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: cream,
        actions: [
          IconButton(
            tooltip: 'Recipe Management',
            onPressed: _openRecipeManagement,
            icon: const Icon(Icons.menu_book_outlined),
          ),
          IconButton(
            tooltip: 'Stock History',
            onPressed: _openStockHistory,
            icon: const Icon(Icons.history),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loadInventory,
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 6),
        ],
      ),

      // ADD INGREDIENT BUTTON
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openIngredientForm(),
        backgroundColor: green,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add Ingredient'),
      ),

      // BODY
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadInventory,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                children: [
                  const Text(
                    'Track ingredients and stock levels',
                    style: TextStyle(color: Colors.grey),
                  ),

                  const SizedBox(height: 16),

                  // INVENTORY SUMMARY
                  Row(
                    children: [
                      _summaryCard(
                        title: 'Total Items',
                        count: _counts['total'] ?? 0,
                        color: green,
                        icon: Icons.inventory_2_outlined,
                      ),
                      const SizedBox(width: 9),
                      _summaryCard(
                        title: 'Low Stock',
                        count: _counts['low'] ?? 0,
                        color: Colors.orange,
                        icon: Icons.warning_amber_rounded,
                      ),
                      const SizedBox(width: 9),
                      _summaryCard(
                        title: 'Out of Stock',
                        count: _counts['out'] ?? 0,
                        color: Colors.red,
                        icon: Icons.remove_shopping_cart_outlined,
                      ),
                    ],
                  ),

                  const SizedBox(height: 18),

                  // RECIPE MANAGEMENT BUTTON
                  Container(
                    decoration: BoxDecoration(
                      color: green,
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: [
                        BoxShadow(
                          color: green.withValues(alpha: 0.18),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(15),
                        onTap: _openRecipeManagement,
                        child: const Padding(
                          padding: EdgeInsets.all(16),
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: Colors.white24,
                                child: Icon(
                                  Icons.menu_book,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(width: 13),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Recipe Management',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    SizedBox(height: 4),
                                    Text(
                                      'Manage dish recipes and ingredients',
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.arrow_forward_ios,
                                color: Colors.white,
                                size: 18,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 18),

                  // SEARCH
                  TextField(
                    controller: _searchController,
                    onChanged: (_) => _loadInventory(),
                    decoration: InputDecoration(
                      hintText: 'Search ingredient or category',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: IconButton(
                        onPressed: () {
                          _searchController.clear();
                          _loadInventory();
                        },
                        icon: const Icon(Icons.close),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(13),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // FILTER CHIPS
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: ['All', 'Low Stock', 'Out of Stock'].map((
                        filter,
                      ) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(filter),
                            selected: _selectedFilter == filter,
                            selectedColor: green,
                            labelStyle: TextStyle(
                              color: _selectedFilter == filter
                                  ? Colors.white
                                  : Colors.black87,
                            ),
                            onSelected: (_) {
                              setState(() {
                                _selectedFilter = filter;
                              });
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // INGREDIENT LIST
                  if (visibleIngredients.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 55),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.inventory_2_outlined,
                            size: 55,
                            color: Colors.grey,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _ingredients.isEmpty
                                ? 'No ingredients added yet'
                                : 'No ingredients match this filter',
                          ),
                          const SizedBox(height: 5),
                          const Text(
                            'Add an ingredient to start tracking stock.',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    )
                  else
                    ...visibleIngredients.map(
                      (ingredient) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Stack(
                          children: [
                            InventoryCard(
                              ingredient: ingredient,
                              onTap: () {
                                _openIngredientForm(ingredient);
                              },
                              onStockIn: () {
                                _openStockDialog(ingredient, isStockIn: true);
                              },
                              onStockOut: () {
                                _openStockDialog(ingredient, isStockIn: false);
                              },
                            ),

                            // EDIT / DELETE MENU
                            Positioned(
                              right: 12,
                              top: 8,
                              child: PopupMenuButton<String>(
                                tooltip: 'Ingredient actions',
                                onSelected: (value) {
                                  if (value == 'edit') {
                                    _openIngredientForm(ingredient);
                                  } else if (value == 'delete') {
                                    _deleteIngredient(ingredient);
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Row(
                                      children: [
                                        Icon(Icons.edit_outlined),
                                        SizedBox(width: 8),
                                        Text('Edit'),
                                      ],
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.delete_outline,
                                          color: Colors.red,
                                        ),
                                        SizedBox(width: 8),
                                        Text(
                                          'Delete',
                                          style: TextStyle(color: Colors.red),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}
