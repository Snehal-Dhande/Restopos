import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/staff_repository.dart';
import '../../auth/data/auth_repository.dart';

class StaffManagementScreen extends StatefulWidget {
  const StaffManagementScreen({super.key});

  @override
  State<StaffManagementScreen> createState() => _StaffManagementScreenState();
}

class _StaffManagementScreenState extends State<StaffManagementScreen> {
  static const green = Color(0xFF176B4D);
  static const cream = Color(0xFFFFF9F0);

  static const roles = [
    'Admin',
    'Manager',
    'Cashier',
    'Waiter',
    'Chef',
    'Kitchen Staff',
    'Delivery Staff',
    'Accountant',
    'Cleaner',
  ];

  List<StaffMember> _staff = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await StaffRepository.instance.getAllStaff();
      if (!mounted) return;
      setState(() {
        _staff = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _toast('Unable to load staff: $e', error: true);
    }
  }

  void _toast(String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? Colors.red : green,
      ),
    );
  }

  Future<void> _openStaffForm({StaffMember? staff}) async {
    final formKey = GlobalKey<FormState>();
    final name = TextEditingController(text: staff?.name ?? '');
    final phone = TextEditingController(text: staff?.phone ?? '');
    final email = TextEditingController();
    final password = TextEditingController();
    final existingAccount = staff?.id == null
        ? null
        : await AuthRepository.instance.getStaffAccount(staff!.id!);

    // The account lookup above is asynchronous. Do not use this State's
    // BuildContext if the screen was removed while it was running.
    if (!mounted) {
      name.dispose();
      phone.dispose();
      email.dispose();
      password.dispose();
      return;
    }

    final hasAccount = existingAccount != null;
    if (existingAccount != null) {
      email.text = existingAccount['email'] as String? ?? '';
    }
    String role = roles.contains(staff?.role) ? staff!.role : 'Cashier';
    bool active = staff?.isActive ?? true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(staff == null ? 'Add Staff Member' : 'Edit Staff Member'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Full name *',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Enter staff name';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: phone,
                    keyboardType: TextInputType.number,
                    maxLength: 10,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(10),
                    ],
                    decoration: const InputDecoration(
                      labelText: '10-digit phone number *',
                      hintText: 'Enter 10 digits',
                      counterText: '',
                      prefixText: '+91 ',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final number = value?.trim() ?? '';
                      if (number.isEmpty) {
                        return 'Phone number is required';
                      }
                      if (!RegExp(r'^[0-9]{10}$').hasMatch(number)) {
                        return 'Invalid phone number. Enter exactly 10 digits.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Login email *',
                      prefixIcon: Icon(Icons.email_outlined),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final v = value?.trim() ?? '';
                      if (v.isEmpty) return 'Login email is required';
                      if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v)) {
                        return 'Enter a valid email address';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: password,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: hasAccount
                          ? 'New password (leave blank to keep current)'
                          : 'Login password *',
                      prefixIcon: const Icon(Icons.lock_outline),
                      border: const OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final v = value ?? '';
                      if (!hasAccount && v.isEmpty) {
                        return 'Login password is required';
                      }
                      if (v.isNotEmpty && v.length < 8) {
                        return 'Password must be at least 8 characters';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: role,
                    decoration: const InputDecoration(
                      labelText: 'Staff role *',
                      border: OutlineInputBorder(),
                    ),
                    items: roles
                        .map(
                          (item) => DropdownMenuItem<String>(
                            value: item,
                            child: Text(item),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => role = value);
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active staff'),
                    value: active,
                    activeThumbColor: green,
                    onChanged: (value) {
                      setDialogState(() => active = value);
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: green,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      final now = DateTime.now().toIso8601String();
      try {
        final staffId = await StaffRepository.instance.saveStaff(
          StaffMember(
            id: staff?.id,
            name: name.text.trim(),
            phone: phone.text.trim(),
            role: role,
            isActive: active,
            createdAt: staff?.createdAt ?? now,
            updatedAt: now,
          ),
        );
        if (hasAccount) {
          await AuthRepository.instance.updateStaffAccount(
            staffId: staffId,
            fullName: name.text.trim(),
            email: email.text.trim(),
            role: role,
            active: active,
            newPassword: password.text.isEmpty ? null : password.text,
          );
        } else {
          await AuthRepository.instance.createStaffAccount(
            staffId: staffId,
            fullName: name.text.trim(),
            email: email.text.trim(),
            password: password.text,
            role: role,
            active: active,
          );
        }
        await _load();
        if (mounted) {
          _toast(
            staff == null ? 'Staff member added.' : 'Staff details updated.',
          );
        }
      } catch (e) {
        if (mounted) _toast('Could not save staff: $e', error: true);
      }
    }

    name.dispose();
    phone.dispose();
    email.dispose();
    password.dispose();
  }

  Future<void> _delete(StaffMember member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete staff member?'),
        content: Text('Delete ${member.name} from staff records?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed != true || member.id == null) return;
    await StaffRepository.instance.deleteStaff(member.id!);
    await _load();
    if (mounted) _toast('Staff member deleted.');
  }

  Future<void> _toggle(StaffMember member, bool value) async {
    if (member.id == null) return;
    await StaffRepository.instance.setActive(member.id!, value);
    await _load();
  }

  IconData _roleIcon(String role) {
    switch (role) {
      case 'Admin':
        return Icons.admin_panel_settings;
      case 'Manager':
        return Icons.manage_accounts;
      case 'Chef':
      case 'Kitchen Staff':
        return Icons.soup_kitchen;
      case 'Waiter':
        return Icons.room_service;
      case 'Delivery Staff':
        return Icons.delivery_dining;
      case 'Accountant':
        return Icons.account_balance;
      case 'Cleaner':
        return Icons.cleaning_services;
      default:
        return Icons.point_of_sale;
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeCount = _staff.where((member) => member.isActive).length;

    return Scaffold(
      backgroundColor: cream,
      appBar: AppBar(
        title: const Text(
          'Staff Management',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: cream,
        actions: [
          IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openStaffForm(),
        backgroundColor: green,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add Staff'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: green))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: green,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.groups, color: Colors.white, size: 34),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'GARAVA Team',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '${_staff.length} total • $activeCount active',
                                style: const TextStyle(color: Colors.white70),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_staff.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 55),
                      child: Column(
                        children: [
                          Icon(
                            Icons.people_outline,
                            size: 58,
                            color: Colors.grey,
                          ),
                          SizedBox(height: 10),
                          Text(
                            'No staff members added yet',
                            style: TextStyle(color: Colors.grey),
                          ),
                          Text(
                            'Tap Add Staff to create the first record.',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    )
                  else
                    ..._staff.map(
                      (member) => Card(
                        color: Colors.white,
                        margin: const EdgeInsets.only(bottom: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: const Color(0xFFE4F1E9),
                            child: Icon(_roleIcon(member.role), color: green),
                          ),
                          title: Text(
                            member.name,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            '${member.role} • ${member.phone}\n'
                            '${member.isActive ? 'Active' : 'Inactive'}',
                          ),
                          isThreeLine: true,
                          trailing: PopupMenuButton<String>(
                            onSelected: (value) {
                              if (value == 'edit') {
                                _openStaffForm(staff: member);
                              } else if (value == 'delete') {
                                _delete(member);
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'edit', child: Text('Edit')),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text('Delete'),
                              ),
                            ],
                          ),
                          onTap: () => _toggle(member, !member.isActive),
                        ),
                      ),
                    ),
                  if (_staff.isNotEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text(
                        'Tip: Tap a staff card to switch Active / Inactive.',
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}
