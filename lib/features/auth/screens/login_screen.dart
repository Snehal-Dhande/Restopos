import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/custom_button.dart';
import '../../dashboard/screens/dashboard_screen.dart';
import '../data/auth_repository.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final nameController = TextEditingController();

  bool isPasswordVisible = false;
  bool isLoading = false;
  bool isSetupMode = false;
  bool checkingSetup = true;

  @override
  void initState() {
    super.initState();
    _checkSetup();
  }

  Future<void> _checkSetup() async {
    try {
      final hasAccount = await AuthRepository.instance.hasAnyAccount();

      if (!mounted) {
        return;
      }

      setState(() {
        isSetupMode = !hasAccount;
        checkingSetup = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        checkingSetup = false;
      });

      _message('Unable to open local database: $e', error: true);
    }
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    nameController.dispose();
    super.dispose();
  }

  Future<void> login() async {
    if (!_formKey.currentState!.validate() || isLoading) {
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      if (isSetupMode) {
        await AuthRepository.instance.createInitialAdmin(
          fullName: nameController.text.trim(),
          email: emailController.text.trim(),
          password: passwordController.text,
        );

        if (!mounted) {
          return;
        }

        setState(() {
          isSetupMode = false;
        });

        passwordController.clear();
        _message('Admin account created. Please log in.');
      } else {
        final user = await AuthRepository.instance.login(
          emailController.text,
          passwordController.text,
        );

        if (!mounted) {
          return;
        }

        if (user == null) {
          _message('Incorrect email or password.', error: true);
        } else {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const DashboardScreen()),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        _message('Authentication failed: $e', error: true);
      }
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  void _message(String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? Colors.red : AppColors.primary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (checkingSetup) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.restaurant_menu,
                    size: 75,
                    color: AppColors.primary,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'RestoPOS',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Smart Restaurant Management System',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 40),
                  Text(
                    isSetupMode ? 'Create Admin Account' : 'Welcome Back!',
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isSetupMode
                        ? 'Set up the first administrator for GARAVA.'
                        : 'Login to continue to your restaurant dashboard.',
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 28),

                  if (isSetupMode) ...[
                    TextFormField(
                      controller: nameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Admin Full Name',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Please enter admin name'
                          : null,
                    ),
                    const SizedBox(height: 18),
                  ],

                  TextFormField(
                    controller: emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email Address',
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter your email';
                      }

                      if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                          .hasMatch(value.trim())) {
                        return 'Please enter a valid email';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 18),

                  TextFormField(
                    controller: passwordController,
                    obscureText: !isPasswordVisible,
                    decoration: InputDecoration(
                      labelText: isSetupMode ? 'Create Password' : 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(
                          isPasswordVisible
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                        onPressed: () {
                          setState(() {
                            isPasswordVisible = !isPasswordVisible;
                          });
                        },
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter your password';
                      }

                      if (value.length < 8) {
                        return 'Password must be at least 8 characters';
                      }

                      return null;
                    },
                  ),

                  if (isSetupMode) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Use at least 8 characters. Keep your admin credentials safe.',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],

                  const SizedBox(height: 28),

                  CustomButton(
                    text: isLoading
                        ? 'PLEASE WAIT...'
                        : isSetupMode
                        ? 'CREATE ADMIN'
                        : 'LOGIN',
                    icon: isSetupMode
                        ? Icons.admin_panel_settings
                        : Icons.login,
                    onPressed: () {
                      if (!isLoading) {
                        login();
                      }
                    },
                  ),

                  const SizedBox(height: 24),

                  const Text(
                    '© 2026 RestoPOS | All Rights Reserved',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
