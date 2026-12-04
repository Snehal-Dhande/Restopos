import 'package:flutter/material.dart';

import '../data/restaurant_settings_repository.dart';

class RestaurantSettingsScreen extends StatefulWidget {
  const RestaurantSettingsScreen({super.key});
  @override
  State<RestaurantSettingsScreen> createState() =>
      _RestaurantSettingsScreenState();
}

class _RestaurantSettingsScreenState extends State<RestaurantSettingsScreen> {
  static const green = Color(0xFF176B4D);
  static const cream = Color(0xFFFFF9F0);
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _gstin = TextEditingController();
  final _tax = TextEditingController();
  String _gstStatus = 'Not Confirmed';
  bool _loading = true, _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await RestaurantSettingsRepository.instance.getSettings();
      if (!mounted) return;
      _name.text = s.restaurantName;
      _address.text = s.address;
      _phone.text = s.phone;
      _gstin.text = s.gstin;
      _tax.text = s.taxRate.toString();
      setState(() {
        _gstStatus = s.gstStatus;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _toast('Load failed: $e', true);
      }
    }
  }

  void _toast(String message, [bool error = false]) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? Colors.red : green,
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final rate = double.tryParse(_tax.text.trim());
    if (rate == null || rate < 0 || rate > 100) {
      _toast('Tax rate must be between 0 and 100.', true);
      return;
    }
    setState(() => _saving = true);
    try {
      await RestaurantSettingsRepository.instance.saveSettings(
        RestaurantSettings(
          restaurantName: _name.text,
          address: _address.text,
          phone: _phone.text,
          gstStatus: _gstStatus,
          gstin: _gstin.text,
          taxRate: rate,
        ),
      );
      if (mounted) _toast('Restaurant settings saved.');
    } catch (e) {
      if (mounted) _toast('Save failed: $e', true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  InputDecoration _dec(String label) => InputDecoration(
    labelText: label,
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
  );

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _phone.dispose();
    _gstin.dispose();
    _tax.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: cream,
    appBar: AppBar(
      title: const Text('Restaurant Settings'),
      backgroundColor: cream,
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator(color: green))
        : SafeArea(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: green,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Text(
                      'GARAVA Restaurant Profile',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Restaurant Information',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _name,
                    decoration: _dec('Restaurant name'),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Enter restaurant name'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _address,
                    maxLines: 2,
                    decoration: _dec('Address'),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Enter address' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: _dec('Contact number (optional)'),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'GST & Tax Configuration',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'GST status is not confirmed. Do not treat the demo tax value as an official GST rate or tax invoice.',
                    style: TextStyle(color: Colors.deepOrange, height: 1.4),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _gstStatus,
                    decoration: _dec('GST registration status'),
                    items: const [
                      DropdownMenuItem(
                        value: 'Not Confirmed',
                        child: Text('Not Confirmed'),
                      ),
                      DropdownMenuItem(
                        value: 'Registered',
                        child: Text('Registered'),
                      ),
                      DropdownMenuItem(
                        value: 'Unregistered',
                        child: Text('Unregistered'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _gstStatus = v);
                    },
                  ),
                  if (_gstStatus == 'Registered') ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _gstin,
                      textCapitalization: TextCapitalization.characters,
                      decoration: _dec('Verified GSTIN'),
                      validator: (v) =>
                          _gstStatus == 'Registered' &&
                              (v == null || v.trim().isEmpty)
                          ? 'Enter verified GSTIN'
                          : null,
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _tax,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: _dec('Provisional demo tax rate (%)'),
                    validator: (v) {
                      final n = double.tryParse(v ?? '');
                      return n == null || n < 0 || n > 100
                          ? 'Enter 0 to 100'
                          : null;
                    },
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'This setting is stored for configuration. Checkout totals currently use the existing 5% demo calculation until the checkout integration is updated. Existing orders are never recalculated.',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: _saving ? null : _save,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: green,
                        foregroundColor: Colors.white,
                      ),
                      icon: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.save),
                      label: Text(_saving ? 'Saving...' : 'Save Settings'),
                    ),
                  ),
                ],
              ),
            ),
          ),
  );
}
