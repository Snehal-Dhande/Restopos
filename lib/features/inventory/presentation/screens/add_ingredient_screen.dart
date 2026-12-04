import 'package:flutter/material.dart';

import '../../data/inventory_repository.dart';
import '../../domain/ingredient_model.dart';

class AddIngredientScreen extends StatefulWidget {
  final IngredientModel? ingredient;
  const AddIngredientScreen({super.key, this.ingredient});

  @override
  State<AddIngredientScreen> createState() => _AddIngredientScreenState();
}

class _AddIngredientScreenState extends State<AddIngredientScreen> {
  static const green = Color(0xFF176B4D);
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _quantity;
  late final TextEditingController _minimum;
  late final TextEditingController _cost;
  String _category = 'Vegetables';
  String _unit = 'kg';
  bool _saving = false;

  final _categories = const [
    'Vegetables',
    'Fruits',
    'Dairy',
    'Grains',
    'Meat',
    'Spices',
    'Beverages',
    'Other',
  ];
  final _units = const ['kg', 'g', 'litre', 'ml', 'pieces', 'packets'];

  bool get _editing => widget.ingredient != null;

  @override
  void initState() {
    super.initState();
    final item = widget.ingredient;
    _name = TextEditingController(text: item?.name ?? '');
    _quantity = TextEditingController(
      text: item == null ? '' : _fmt(item.currentQuantity),
    );
    _minimum = TextEditingController(
      text: item == null ? '' : _fmt(item.minimumQuantity),
    );
    _cost = TextEditingController(
      text: item == null ? '' : _fmt(item.unitCost),
    );
    if (item != null) {
      _category = _categories.contains(item.category) ? item.category : 'Other';
      _unit = _units.contains(item.unit) ? item.unit : 'pieces';
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    _minimum.dispose();
    _cost.dispose();
    super.dispose();
  }

  String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  String? _validateNumber(String? value, {bool allowZero = true}) {
    final n = double.tryParse((value ?? '').trim());
    if (n == null || !n.isFinite) return 'Enter a valid number';
    if (n < 0 || (!allowZero && n == 0)) {
      return allowZero ? 'Cannot be negative' : 'Must be greater than zero';
    }
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() => _saving = true);
    try {
      final item = IngredientModel(
        id: widget.ingredient?.id,
        name: _name.text.trim(),
        category: _category,
        unit: _unit,
        currentQuantity: _editing
            ? widget.ingredient!.currentQuantity
            : double.parse(_quantity.text),
        minimumQuantity: double.parse(_minimum.text),
        unitCost: double.parse(_cost.text),
        createdAt: widget.ingredient?.createdAt,
      );
      if (_editing) {
        await InventoryRepository.instance.updateIngredient(item);
      } else {
        await InventoryRepository.instance.addIngredient(item);
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Unable to save ingredient: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  InputDecoration _decoration(String label, {String? hint}) => InputDecoration(
    labelText: label,
    hintText: hint,
    filled: true,
    fillColor: const Color(0xFFF7F8F6),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide.none,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF9F0),
      appBar: AppBar(
        title: Text(_editing ? 'Edit Ingredient' : 'Add Ingredient'),
        backgroundColor: const Color(0xFFFFF9F0),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                TextFormField(
                  controller: _name,
                  decoration: _decoration(
                    'Ingredient name',
                    hint: 'e.g. Tomato',
                  ),
                  textCapitalization: TextCapitalization.words,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Ingredient name is required'
                      : null,
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: _category,
                  decoration: _decoration('Category'),
                  items: _categories
                      .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                      .toList(),
                  onChanged: (v) => setState(() => _category = v ?? _category),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: _unit,
                  decoration: _decoration('Unit'),
                  items: _units
                      .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                      .toList(),
                  onChanged: (v) => setState(() => _unit = v ?? _unit),
                ),
                const SizedBox(height: 14),
                if (!_editing) ...[
                  TextFormField(
                    controller: _quantity,
                    decoration: _decoration('Opening quantity'),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (v) => _validateNumber(v),
                  ),
                  const SizedBox(height: 14),
                ] else
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'Current stock is not edited here. Use Stock In / Stock Out to keep stock history accurate.',
                    ),
                  ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _minimum,
                  decoration: _decoration('Minimum stock level'),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (v) => _validateNumber(v),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _cost,
                  decoration: _decoration('Cost per unit (₹)'),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (v) => _validateNumber(v),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _saving ? null : _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: green,
                      foregroundColor: Colors.white,
                    ),
                    child: _saving
                        ? const CircularProgressIndicator(color: Colors.white)
                        : Text(
                            _editing ? 'Update Ingredient' : 'Save Ingredient',
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
