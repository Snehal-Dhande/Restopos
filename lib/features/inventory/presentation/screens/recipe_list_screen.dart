import 'package:flutter/material.dart';

import '../../data/recipe_repository.dart';
import '../../domain/recipe_model.dart';
import '../widgets/recipe_card.dart';
import 'add_recipe_screen.dart';

class RecipeListScreen extends StatefulWidget {
  const RecipeListScreen({super.key});

  @override
  State<RecipeListScreen> createState() => _RecipeListScreenState();
}

class _RecipeListScreenState extends State<RecipeListScreen> {
  List<RecipeModel> _recipes = [];
  bool _loading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadRecipes();
  }

  Future<void> _loadRecipes() async {
    if (mounted) {
      setState(() => _loading = true);
    }

    try {
      final recipes = await RecipeRepository.instance.getAllRecipes();

      if (!mounted) return;

      setState(() {
        _recipes = recipes;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _loading = false);
      _showMessage('Could not load recipes: $e');
    }
  }

  List<RecipeModel> get _filteredRecipes {
    final query = _searchQuery.trim().toLowerCase();

    if (query.isEmpty) return _recipes;

    return _recipes.where((recipe) {
      return recipe.menuItemName.toLowerCase().contains(query) ||
          recipe.ingredients.any(
            (ingredient) =>
                ingredient.ingredientName.toLowerCase().contains(query),
          );
    }).toList();
  }

  Future<void> _openAddRecipe() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const AddRecipeScreen()),
    );

    if (result == true) {
      await _loadRecipes();
    }
  }

  Future<void> _openEditRecipe(RecipeModel recipe) async {
    if (recipe.id == null) return;

    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => AddRecipeScreen(recipeId: recipe.id!)),
    );

    if (result == true) {
      await _loadRecipes();
    }
  }

  Future<void> _deleteRecipe(RecipeModel recipe) async {
    if (recipe.id == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Recipe?'),
        content: Text(
          'Are you sure you want to delete '
          '"${recipe.menuItemName}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await RecipeRepository.instance.deleteRecipe(recipe.id!);

      if (!mounted) return;

      _showMessage('Recipe deleted successfully.');
      await _loadRecipes();
    } catch (e) {
      if (!mounted) return;
      _showMessage('Could not delete recipe: $e');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final recipes = _filteredRecipes;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Recipe Management'),
        actions: [
          IconButton(
            tooltip: 'Refresh recipes',
            onPressed: _loadRecipes,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddRecipe,
        icon: const Icon(Icons.add),
        label: const Text('Add Recipe'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              onChanged: (value) {
                setState(() => _searchQuery = value);
              },
              decoration: InputDecoration(
                hintText: 'Search dishes or ingredients...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchQuery.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          setState(() => _searchQuery = '');
                        },
                        icon: const Icon(Icons.clear),
                      ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Icon(
                  Icons.menu_book_outlined,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  '${_recipes.length} recipes configured',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                if (_recipes.isNotEmpty)
                  Text(
                    'Search: ${recipes.length}',
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : recipes.isEmpty
                ? _emptyState()
                : RefreshIndicator(
                    onRefresh: _loadRecipes,
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                      itemCount: recipes.length,
                      itemBuilder: (context, index) {
                        final recipe = recipes[index];

                        return RecipeCard(
                          recipe: recipe,
                          onEdit: () => _openEditRecipe(recipe),
                          onDelete: () => _deleteRecipe(recipe),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    final hasSearch = _searchQuery.trim().isNotEmpty;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              hasSearch ? Icons.search_off : Icons.menu_book_outlined,
              size: 64,
              color: Colors.grey,
            ),
            const SizedBox(height: 16),
            Text(
              hasSearch ? 'No matching recipes' : 'No recipes added yet',
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              hasSearch
                  ? 'Try another dish or ingredient name.'
                  : 'Add your first recipe to connect menu dishes '
                        'with inventory ingredients.',
              textAlign: TextAlign.center,
            ),
            if (!hasSearch) ...[
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _openAddRecipe,
                icon: const Icon(Icons.add),
                label: const Text('Create First Recipe'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
