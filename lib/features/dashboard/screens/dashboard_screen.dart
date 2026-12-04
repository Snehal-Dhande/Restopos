import 'dart:async';

import 'package:flutter/material.dart';

import '../../customers/screens/customer_screen.dart';
import '../../customers/domain/customer_model.dart';
import '../../customers/data/customer_repository.dart';
import '../../kitchen/screens/kot_screen.dart';
import '../../../data/models/order_model.dart';
import '../../../data/repositories/order_repository.dart';
import '../../billing/screens/payment_screen.dart';
import '../../billing/screens/invoice_history_screen.dart';
import '../../orders/screens/order_history_screen.dart';
import '../../inventory/presentation/screens/inventory_screen.dart';
import '../../inventory/data/recipe_repository.dart';
import '../../reports/presentation/reports_screen.dart';
import '../../settings/presentation/restaurant_settings_screen.dart';
import '../../settings/data/restaurant_settings_repository.dart';
import '../../staff/presentation/staff_management_screen.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/screens/login_screen.dart';

class FoodItem {
  final String name;
  final String category;
  final double price;
  final String image;
  int quantity;

  FoodItem({
    required this.name,
    required this.category,
    required this.price,
    required this.image,
    this.quantity = 0,
  });
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  static const green = Color(0xFF176B4D);
  static const cream = Color(0xFFFFF9F0);
  static const dark = Color(0xFF202923);
  static const orange = Color(0xFFEBA34A);

  String selectedCategory = 'All';
  String orderType = 'Dine In';
  String searchQuery = '';
  CustomerModel? _selectedCustomer;
  bool _isCheckingOut = false;
  double _configuredTaxRate = 5.0;
  OrderModel? _pendingCheckoutOrder;

  // Menu availability is calculated from saved recipes and live ingredient stock.
  // Items without a recipe remain available as untracked menu items.
  final Map<String, int> _availableServings = {};
  final Set<String> _trackedMenuItems = {};
  bool _isRefreshingMenuStock = false;

  // Orders marked READY by the kitchen.
  Timer? _readyOrdersTimer;
  List<OrderModel> _readyOrders = [];

  String get _role => AuthSession.instance.currentUser?.role ?? '';

  String get _timeBasedGreeting {
    final hour = DateTime.now().hour;

    if (hour >= 5 && hour < 12) return 'Good Morning! ☀️';
    if (hour >= 12 && hour < 17) return 'Good Afternoon! 🌤️';
    if (hour >= 17 && hour < 21) return 'Good Evening! 🌆';
    return 'Good Night! 🌙';
  }

  bool _allowed(String module) {
    if (_role == 'Admin') return true;
    if (_role == 'Manager') return true;
    switch (module) {
      case 'orders':
        return ['Cashier', 'Waiter'].contains(_role);
      case 'customers':
        return ['Cashier', 'Waiter'].contains(_role);
      case 'kitchen':
        return ['Chef', 'Kitchen Staff', 'Manager'].contains(_role);
      case 'inventory':
        return false;
      case 'reports':
        return _role == 'Accountant';
      case 'invoices':
        return ['Cashier', 'Accountant'].contains(_role);
      case 'staff':
      case 'settings':
        return false;
      default:
        return false;
    }
  }

  bool _requireAccess(String module) {
    if (_allowed(module)) return true;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('You do not have permission to access this module.'),
      ),
    );
    return false;
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Logout?'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    AuthSession.instance.clear();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  void initState() {
    super.initState();
    _refreshReadyOrders();
    _refreshMenuAvailability();
    _loadConfiguredTaxRate();

    // Keep the cashier dashboard updated while it is open.
    _readyOrdersTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _refreshReadyOrders(),
    );
  }

  @override
  void dispose() {
    _readyOrdersTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadConfiguredTaxRate() async {
    try {
      final settings = await RestaurantSettingsRepository.instance
          .getSettings();
      if (!mounted) return;
      setState(() {
        _configuredTaxRate = settings.taxRate;
      });
    } catch (error) {
      debugPrint('RESTAURANT TAX SETTINGS LOAD ERROR: $error');
    }
  }

  Future<void> _refreshMenuAvailability() async {
    if (_isRefreshingMenuStock) return;
    _isRefreshingMenuStock = true;
    try {
      final availability = await RecipeRepository.instance
          .getAvailableServingsForMenuItems(foods.map((food) => food.name));
      if (!mounted) return;
      setState(() {
        _trackedMenuItems
          ..clear()
          ..addAll(availability.keys.map((name) => name.toLowerCase()));
        _availableServings
          ..clear()
          ..addAll({
            for (final entry in availability.entries)
              entry.key.toLowerCase(): entry.value,
          });
      });
    } catch (error) {
      debugPrint('MENU STOCK REFRESH ERROR: $error');
    } finally {
      _isRefreshingMenuStock = false;
    }
  }

  int? _availableFor(FoodItem food) {
    final key = food.name.toLowerCase();
    if (!_trackedMenuItems.contains(key)) return null;
    return _availableServings[key] ?? 0;
  }

  bool _canAddFood(FoodItem food) {
    final available = _availableFor(food);
    return available == null || food.quantity < available;
  }

  Future<bool> _validateCartStock({required bool showMessage}) async {
    await _refreshMenuAvailability();
    for (final food in cartItems) {
      final available = _availableFor(food);
      if (available != null && food.quantity > available) {
        if (showMessage && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '${food.name}: only $available serving(s) can be prepared '
                'with current stock. Please adjust the cart.',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
        return false;
      }
    }
    return true;
  }

  Future<void> _refreshReadyOrders() async {
    try {
      final allOrders = await OrderRepository.instance.getAllOrders();
      final ready = allOrders
          .where((order) => order.orderStatus.toLowerCase() == 'ready')
          .toList();

      if (!mounted) return;
      setState(() {
        _readyOrders = ready;
      });
    } catch (error) {
      debugPrint('READY ORDERS REFRESH ERROR: $error');
    }
  }

  Future<void> _openReadyOrders() async {
    await _refreshReadyOrders();
    if (!mounted) return;

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Row(
            children: [
              const Expanded(child: Text('Ready Orders')),
              if (_readyOrders.isNotEmpty)
                CircleAvatar(
                  radius: 13,
                  backgroundColor: green,
                  child: Text(
                    '${_readyOrders.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
          content: SizedBox(
            width: 420,
            child: _readyOrders.isEmpty
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Text('No orders are ready for pickup yet.'),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: _readyOrders.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (context, index) {
                      final order = _readyOrders[index];
                      final itemNames = order.items
                          .map((item) {
                            final name = item['name']?.toString() ?? 'Item';
                            final quantity =
                                (item['quantity'] as num?)?.toInt() ?? 0;
                            return '$name × $quantity';
                          })
                          .join(', ');

                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFFE4F1E9),
                          child: Icon(Icons.check, color: green),
                        ),
                        title: Text(
                          order.orderNumber,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text('$itemNames\n${order.orderType}'),
                        isThreeLine: true,
                        trailing: Text(
                          '₹${order.total.toStringAsFixed(2)}',
                          style: const TextStyle(
                            color: green,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Widget readyOrdersButton() {
    return IconButton(
      tooltip: 'Ready orders',
      onPressed: _openReadyOrders,
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(Icons.notifications_outlined),
          if (_readyOrders.isNotEmpty)
            Positioned(
              right: -7,
              top: -6,
              child: Container(
                padding: const EdgeInsets.all(4),
                constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
                decoration: const BoxDecoration(
                  color: Colors.red,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '${_readyOrders.length}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  final categories = [
    'All',
    'Starters',
    'Main Course',
    'Pizza',
    'Chinese',
    'Rice & Biryani',
    'Sandwiches',
    'Desserts',
    'Drinks',
  ];

  // Sample GARAVA menu and sample prices. Admin can later edit these values
  // after menu management is connected to the database.
  final List<FoodItem> foods = [
    FoodItem(
      name: 'Sushi Roll',
      category: 'Starters',
      price: 249,
      image:
          'https://images.unsplash.com/photo-1579871494447-9811cf80d66a?w=500',
    ),
    FoodItem(
      name: 'Paneer Tikka',
      category: 'Starters',
      price: 229,
      image:
          'https://images.unsplash.com/photo-1567188040759-fb8a883dc6d8?w=500',
    ),
    FoodItem(
      name: 'Veg Manchurian',
      category: 'Starters',
      price: 189,
      image:
          'https://images.unsplash.com/photo-1601050690597-df0568f70950?w=500',
    ),
    FoodItem(
      name: 'Hara Bhara Kebab',
      category: 'Starters',
      price: 179,
      image:
          'https://images.unsplash.com/photo-1606491956689-2ea866880c84?w=500',
    ),
    FoodItem(
      name: 'French Fries',
      category: 'Starters',
      price: 119,
      image:
          'https://images.unsplash.com/photo-1573080496219-bb080dd4f877?w=500',
    ),
    FoodItem(
      name: 'Spring Rolls',
      category: 'Starters',
      price: 169,
      image: 'https://images.unsplash.com/photo-1548507200-fc6a9f8c8b9c?w=500',
    ),
    FoodItem(
      name: 'Fresh Salad',
      category: 'Starters',
      price: 149,
      image:
          'https://images.unsplash.com/photo-1512621776951-a57141f2eefd?w=500',
    ),
    FoodItem(
      name: 'Grilled Chicken',
      category: 'Main Course',
      price: 299,
      image:
          'https://images.unsplash.com/photo-1532550907401-a500c9a57435?w=500',
    ),
    FoodItem(
      name: 'Paneer Butter Masala',
      category: 'Main Course',
      price: 259,
      image:
          'https://images.unsplash.com/photo-1631452180519-c014fe946bc7?w=500',
    ),
    FoodItem(
      name: 'Dal Makhani',
      category: 'Main Course',
      price: 219,
      image: 'https://images.unsplash.com/photo-1546833999-b9f581a1996d?w=500',
    ),
    FoodItem(
      name: 'Kadai Paneer',
      category: 'Main Course',
      price: 249,
      image:
          'https://images.unsplash.com/photo-1565557623262-b51c2513a641?w=500',
    ),
    FoodItem(
      name: 'Veg Kolhapuri',
      category: 'Main Course',
      price: 229,
      image:
          'https://images.unsplash.com/photo-1604908176997-125f25cc6f3d?w=500',
    ),
    FoodItem(
      name: 'Chicken Curry',
      category: 'Main Course',
      price: 289,
      image:
          'https://images.unsplash.com/photo-1588167056547-c183313da47c?w=500',
    ),
    FoodItem(
      name: 'Butter Chicken',
      category: 'Main Course',
      price: 319,
      image:
          'https://images.unsplash.com/photo-1603894584373-5ac82b2ae398?w=500',
    ),
    FoodItem(
      name: 'Veg Pizza',
      category: 'Pizza',
      price: 229,
      image:
          'https://images.unsplash.com/photo-1513104890138-7c749659a591?w=500',
    ),
    FoodItem(
      name: 'Margherita Pizza',
      category: 'Pizza',
      price: 199,
      image:
          'https://images.unsplash.com/photo-1571407970349-bc81e7e96d47?w=500',
    ),
    FoodItem(
      name: 'Farmhouse Pizza',
      category: 'Pizza',
      price: 279,
      image:
          'https://images.unsplash.com/photo-1593560708920-61dd98c46a4e?w=500',
    ),
    FoodItem(
      name: 'Paneer Pizza',
      category: 'Pizza',
      price: 269,
      image:
          'https://images.unsplash.com/photo-1579751626657-72bc17010498?w=500',
    ),
    FoodItem(
      name: 'Veg Hakka Noodles',
      category: 'Chinese',
      price: 189,
      image:
          'https://images.unsplash.com/photo-1569718212165-3a8278d5f624?w=500',
    ),
    FoodItem(
      name: 'Schezwan Noodles',
      category: 'Chinese',
      price: 209,
      image:
          'https://images.unsplash.com/photo-1585032226651-759b368d7246?w=500',
    ),
    FoodItem(
      name: 'Veg Fried Rice',
      category: 'Chinese',
      price: 179,
      image:
          'https://images.unsplash.com/photo-1603133872878-684f208fb84b?w=500',
    ),
    FoodItem(
      name: 'Chicken Fried Rice',
      category: 'Chinese',
      price: 229,
      image:
          'https://images.unsplash.com/photo-1512058564366-18510be2db19?w=500',
    ),
    FoodItem(
      name: 'Veg Biryani',
      category: 'Rice & Biryani',
      price: 219,
      image:
          'https://images.unsplash.com/photo-1563379091339-03246963d96c?w=500',
    ),
    FoodItem(
      name: 'Chicken Biryani',
      category: 'Rice & Biryani',
      price: 279,
      image:
          'https://images.unsplash.com/photo-1589302168068-964664d93dc0?w=500',
    ),
    FoodItem(
      name: 'Paneer Sandwich',
      category: 'Sandwiches',
      price: 159,
      image:
          'https://images.unsplash.com/photo-1528735602780-2552fd46c7af?w=500',
    ),
    FoodItem(
      name: 'Club Sandwich',
      category: 'Sandwiches',
      price: 189,
      image: 'https://images.unsplash.com/photo-1553909489-cd47e0ef937f?w=500',
    ),
    FoodItem(
      name: 'Pasta',
      category: 'Main Course',
      price: 199,
      image:
          'https://images.unsplash.com/photo-1473093295043-cdd812d0e601?w=500',
    ),
    FoodItem(
      name: 'White Sauce Pasta',
      category: 'Main Course',
      price: 219,
      image: 'https://images.unsplash.com/photo-1551183053-bf91a1d81141?w=500',
    ),
    FoodItem(
      name: 'Red Sauce Pasta',
      category: 'Main Course',
      price: 209,
      image: 'https://images.unsplash.com/photo-1555949258-eb67b1ef0ceb?w=500',
    ),
    FoodItem(
      name: 'Chocolate Pancake',
      category: 'Desserts',
      price: 179,
      image:
          'https://images.unsplash.com/photo-1528207776546-365bb710ee93?w=500',
    ),
    FoodItem(
      name: 'Gulab Jamun',
      category: 'Desserts',
      price: 89,
      image:
          'https://images.unsplash.com/photo-1666190092159-1f8e3b7c2a0f?w=500',
    ),
    FoodItem(
      name: 'Brownie',
      category: 'Desserts',
      price: 149,
      image:
          'https://images.unsplash.com/photo-1606313564200-e75d5e30476c?w=500',
    ),
    FoodItem(
      name: 'Ice Cream',
      category: 'Desserts',
      price: 99,
      image:
          'https://images.unsplash.com/photo-1501446529957-6226bd447c46?w=500',
    ),
    FoodItem(
      name: 'Cold Coffee',
      category: 'Drinks',
      price: 119,
      image:
          'https://images.unsplash.com/photo-1461023058943-07fcbe16d735?w=500',
    ),
    FoodItem(
      name: 'Masala Chai',
      category: 'Drinks',
      price: 49,
      image:
          'https://images.unsplash.com/photo-1571934811356-5cc061b6821f?w=500',
    ),
    FoodItem(
      name: 'Fresh Lime Soda',
      category: 'Drinks',
      price: 79,
      image:
          'https://images.unsplash.com/photo-1513558161293-cdaf765edfd4?w=500',
    ),
    FoodItem(
      name: 'Mango Shake',
      category: 'Drinks',
      price: 129,
      image:
          'https://images.unsplash.com/photo-1570696516188-ade861b84a49?w=500',
    ),
  ];

  List<FoodItem> get cartItems =>
      foods.where((food) => food.quantity > 0).toList();

  int get totalQuantity =>
      cartItems.fold(0, (sum, food) => sum + food.quantity);

  double get subtotal =>
      cartItems.fold(0, (sum, food) => sum + food.price * food.quantity);

  // Uses the saved provisional percentage for new orders.
  // Confirm the restaurant's actual GST status/rate before using it as GST.
  double get tax => subtotal * (_configuredTaxRate / 100);

  double get total => subtotal + tax;

  void changeQuantity(FoodItem food, int change) {
    if (change > 0 && !_canAddFood(food)) {
      final available = _availableFor(food) ?? 0;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            available <= 0
                ? '${food.name} is currently out of stock.'
                : 'Only $available serving(s) of ${food.name} are available.',
          ),
        ),
      );
      return;
    }
    setState(() {
      food.quantity = (food.quantity + change).clamp(0, 99);
    });
  }

  Future<void> _selectCustomer() async {
    try {
      final customers = await CustomerRepository.instance.getAllCustomers();
      if (!mounted) return;
      final selected = await showModalBottomSheet<CustomerModel?>(
        context: context,
        backgroundColor: Colors.white,
        isScrollControlled: true,
        builder: (sheetContext) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * 0.65,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Select Customer',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(sheetContext, null),
                        child: const Text('Walk-in'),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: customers.isEmpty
                      ? const Center(
                          child: Text(
                            'No customers found. Add a customer first.',
                          ),
                        )
                      : ListView.separated(
                          itemCount: customers.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final customer = customers[index];
                            return ListTile(
                              leading: const CircleAvatar(
                                backgroundColor: Color(0xFFE4F1E9),
                                child: Icon(Icons.person, color: green),
                              ),
                              title: Text(
                                customer.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Text(
                                '${customer.phone} • ${customer.loyaltyPoints} points',
                              ),
                              onTap: () =>
                                  Navigator.pop(sheetContext, customer),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      );
      if (!mounted) return;
      setState(() {
        _selectedCustomer = selected;
        if (_pendingCheckoutOrder?.customerId != selected?.id) {
          _pendingCheckoutOrder = null;
        }
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to load customers: $error')),
      );
    }
  }

  // Save the order before opening payment so the kitchen can see it.
  // Reuse the same pending order when retrying payment for an unchanged cart.
  Future<void> checkout() async {
    if (!_requireAccess('orders')) return;
    if (_isCheckingOut) return;
    if (cartItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add items to your order')),
      );
      return;
    }

    final stockIsValid = await _validateCartStock(showMessage: true);
    if (!stockIsValid || !mounted) return;

    setState(() => _isCheckingOut = true);
    try {
      final now = DateTime.now();
      final currentItems = cartItems
          .map(
            (food) => <String, dynamic>{
              'name': food.name,
              'category': food.category,
              'price': food.price,
              'quantity': food.quantity,
            },
          )
          .toList();

      final pending = _pendingCheckoutOrder;
      final canReuse =
          pending != null &&
          pending.orderType == orderType &&
          pending.customerId == _selectedCustomer?.id &&
          pending.items.length == currentItems.length &&
          pending.items.asMap().entries.every((entry) {
            final oldItem = entry.value;
            final newItem = currentItems[entry.key];
            return oldItem['name'] == newItem['name'] &&
                oldItem['quantity'] == newItem['quantity'] &&
                (oldItem['price'] as num).toDouble() ==
                    (newItem['price'] as num).toDouble();
          });

      OrderModel order;
      if (canReuse) {
        order = pending;
      } else {
        final draft = OrderModel(
          orderNumber: 'ORD-${now.microsecondsSinceEpoch}',
          orderType: orderType,
          customerId: _selectedCustomer?.id,
          items: currentItems,
          subtotal: subtotal,
          tax: tax,
          total: total,
          paymentMethod: null,
          paymentStatus: 'pending',
          orderStatus: 'placed',
          createdAt: now.toIso8601String(),
        );
        final savedId = await OrderRepository.instance.saveOrder(draft);
        order = OrderModel(
          id: savedId,
          orderNumber: draft.orderNumber,
          orderType: draft.orderType,
          customerId: draft.customerId,
          items: draft.items,
          subtotal: draft.subtotal,
          tax: draft.tax,
          total: draft.total,
          paymentMethod: draft.paymentMethod,
          paymentStatus: draft.paymentStatus,
          orderStatus: draft.orderStatus,
          createdAt: draft.createdAt,
        );
        _pendingCheckoutOrder = order;
      }

      if (!mounted) return;
      final paymentCompleted = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => PaymentScreen(order: order)),
      );
      if (!mounted) return;

      if (paymentCompleted == true) {
        setState(() {
          for (final food in foods) {
            food.quantity = 0;
          }
          _pendingCheckoutOrder = null;
        });
        // Read context-dependent values before the next async gap.
        final isMobile = MediaQuery.of(context).size.width < 1000;
        final navigator = Navigator.of(context);

        // On mobile, close the cart bottom sheet after successful payment.
        if (isMobile && navigator.canPop()) {
          navigator.pop();
        }

        await _refreshMenuAvailability();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Order and payment saved successfully'),
            backgroundColor: green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Order saved. Payment is still pending.'),
          ),
        );
      }
    } catch (error, stackTrace) {
      debugPrint('CHECKOUT ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Checkout failed: $error'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 6),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isCheckingOut = false);
    }
  }

  // Open saved order history.
  void openOrderHistory() {
    if (!_requireAccess('invoices')) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const OrderHistoryScreen()),
    );
  }

  // Open paid invoice history.
  void openInvoiceHistory() {
    if (!_requireAccess('invoices')) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const InvoiceHistoryScreen()),
    );
  }

  // Open the kitchen order display.
  void openKitchenDisplay() {
    if (!_requireAccess('kitchen')) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const KotScreen()),
    );
  }

  // Open customer management.
  void openCustomerManagement() {
    if (!_requireAccess('customers')) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CustomerScreen()),
    );
  }

  // Open Sales & Analytics reports.
  void openReports() {
    if (!_requireAccess('reports')) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ReportsScreen()),
    );
  }

  void openStaffManagement() {
    if (!_requireAccess('staff')) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const StaffManagementScreen()),
    );
  }

  void openRestaurantSettings() {
    if (!_requireAccess('settings')) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const RestaurantSettingsScreen()),
    );
  }

  // Open Inventory Management.
  void openInventory() {
    if (!_requireAccess('inventory')) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const InventoryScreen()),
    ).then((_) async {
      if (mounted) {
        await _refreshMenuAvailability();
        if (mounted) setState(() {});
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_role == 'Chef' || _role == 'Kitchen Staff') {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Kitchen Display'),
          actions: [
            IconButton(
              tooltip: 'Logout',
              onPressed: _logout,
              icon: const Icon(Icons.logout),
            ),
          ],
        ),
        body: const KotScreen(),
      );
    }
    return Scaffold(
      backgroundColor: cream,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 1000) {
              return buildDesktopLayout();
            }

            return buildMobileLayout();
          },
        ),
      ),
    );
  }

  // Desktop and tablet layout.
  Widget buildDesktopLayout() {
    return Row(
      children: [
        buildSidebar(),
        Expanded(flex: 7, child: buildMenuSection()),
        SizedBox(width: 340, child: buildOrderPanel()),
      ],
    );
  }

  // Mobile layout. Keep the header and cart within the available screen.
  Widget buildMobileLayout() {
    return Column(
      children: [
        buildMobileHeader(),
        Expanded(child: buildMenuSection()),
        buildMobileCartBar(),
      ],
    );
  }

  // Desktop sidebar with visible labels and role-aware navigation.
  Widget buildSidebar() {
    return Container(
      width: 190,
      color: dark,
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 18),
            const Icon(Icons.restaurant, color: Colors.white, size: 32),
            const SizedBox(height: 8),
            const Text(
              'GARAVA POS',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 18),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                children: [
                  _sidebarItem(
                    Icons.dashboard_outlined,
                    'Dashboard',
                    () {},
                    active: true,
                  ),
                  if (_allowed('orders'))
                    _sidebarItem(
                      Icons.receipt_long,
                      'Order History',
                      openOrderHistory,
                    ),
                  if (_allowed('kitchen'))
                    _sidebarItem(
                      Icons.soup_kitchen_outlined,
                      'Kitchen Display',
                      openKitchenDisplay,
                    ),
                  _sidebarItem(
                    Icons.notifications_outlined,
                    'Ready Orders (${_readyOrders.length})',
                    _openReadyOrders,
                  ),
                  if (_allowed('inventory'))
                    _sidebarItem(
                      Icons.inventory_2_outlined,
                      'Inventory',
                      openInventory,
                    ),
                  if (_allowed('customers'))
                    _sidebarItem(
                      Icons.people_alt_outlined,
                      'Customers',
                      openCustomerManagement,
                    ),
                  if (_allowed('reports'))
                    _sidebarItem(
                      Icons.bar_chart,
                      'Sales & Reports',
                      openReports,
                    ),
                  if (_allowed('invoices'))
                    _sidebarItem(
                      Icons.receipt,
                      'Invoice History',
                      openInvoiceHistory,
                    ),
                  if (_allowed('staff'))
                    _sidebarItem(
                      Icons.badge_outlined,
                      'Staff Management',
                      openStaffManagement,
                    ),
                  if (_allowed('settings'))
                    _sidebarItem(
                      Icons.settings_outlined,
                      'Restaurant Settings',
                      openRestaurantSettings,
                    ),
                ],
              ),
            ),
            const Divider(color: Colors.white24, indent: 12, endIndent: 12),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 16),
              child: _sidebarItem(Icons.logout, 'Logout', _logout),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sidebarItem(
    IconData icon,
    String label,
    VoidCallback onTap, {
    bool active = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Material(
        color: active ? green : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                Icon(icon, color: Colors.white, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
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

  // Mobile header. Branding and navigation use separate rows so the title
  // never gets squeezed by the navigation icons on narrow screens.
  Widget buildMobileHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 21,
                backgroundColor: green,
                child: Icon(Icons.restaurant, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 11),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'RestoPOS',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                        color: dark,
                      ),
                    ),
                    Text(
                      'Restaurant POS',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          SizedBox(
            height: 68,
            width: double.infinity,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _mobileNavButton(
                    'Ready orders',
                    Icons.notifications_outlined,
                    _openReadyOrders,
                    showBadge: _readyOrders.isNotEmpty,
                  ),
                  _mobileNavButton(
                    'Order History',
                    Icons.history,
                    openOrderHistory,
                  ),
                  _mobileNavButton(
                    'Kitchen Display',
                    Icons.soup_kitchen,
                    openKitchenDisplay,
                  ),
                  _mobileNavButton(
                    'Customers',
                    Icons.people_alt_outlined,
                    openCustomerManagement,
                  ),
                  _mobileNavButton(
                    'Inventory',
                    Icons.inventory_2_outlined,
                    openInventory,
                  ),
                  _mobileNavButton(
                    'Sales & Reports',
                    Icons.bar_chart,
                    openReports,
                  ),
                  _mobileNavButton(
                    'Invoices',
                    Icons.receipt_long,
                    openInvoiceHistory,
                  ),
                  _mobileNavButton(
                    'Staff',
                    Icons.badge_outlined,
                    openStaffManagement,
                  ),
                  _mobileNavButton('Logout', Icons.logout, _logout),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _mobileNavButton(
    String tooltip,
    IconData icon,
    VoidCallback onPressed, {
    bool showBadge = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 7),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onPressed,
          child: SizedBox(
            width: 88,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(icon, color: green, size: 20),
                      if (showBadge)
                        Positioned(
                          right: -8,
                          top: -6,
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            constraints: const BoxConstraints(
                              minWidth: 15,
                              minHeight: 15,
                            ),
                            decoration: const BoxDecoration(
                              color: Colors.red,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '${_readyOrders.length}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    tooltip,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 10,
                      color: dark,
                      fontWeight: FontWeight.w600,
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

  // Menu section.
  Widget buildMenuSection() {
    final filteredFoods = foods.where((food) {
      final matchesCategory =
          selectedCategory == 'All' || food.category == selectedCategory;

      final matchesSearch = food.name.toLowerCase().contains(
        searchQuery.toLowerCase(),
      );

      return matchesCategory && matchesSearch;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _timeBasedGreeting,
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                  color: dark,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'What would you like to order today?',
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 12),
              TextField(
                decoration: InputDecoration(
                  hintText: 'Search food items...',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.all(12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (value) {
                  setState(() {
                    searchQuery = value;
                  });
                },
              ),
              const SizedBox(height: 12),
              const Text(
                'Menu Categories',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 46,
                width: double.infinity,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: categories.map((category) {
                      final selected = selectedCategory == category;

                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(category),
                          selected: selected,
                          selectedColor: green,
                          labelStyle: TextStyle(
                            color: selected ? Colors.white : dark,
                          ),
                          onSelected: (_) {
                            setState(() {
                              selectedCategory = category;
                            });
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Menu Items (${filteredFoods.length})',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                tooltip: 'Refresh menu stock',
                onPressed: _refreshMenuAvailability,
                icon: _isRefreshingMenuStock
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sync),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: filteredFoods.isEmpty
              ? const Center(
                  child: Text(
                    'No food items found',
                    style: TextStyle(color: Colors.grey),
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: MediaQuery.of(context).size.width >= 650
                        ? 3
                        : 2,
                    childAspectRatio: MediaQuery.of(context).size.width < 380
                        ? 0.92
                        : 0.86,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: filteredFoods.length,
                  itemBuilder: (context, index) {
                    return buildFoodCard(filteredFoods[index]);
                  },
                ),
        ),
      ],
    );
  }

  // Food card.
  Widget buildFoodCard(FoodItem food) {
    final available = _availableFor(food);
    final isOutOfStock = available != null && available <= 0;
    final cartLimitReached = available != null && food.quantity >= available;
    final canAdd = !isOutOfStock && !cartLimitReached;

    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 1,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.network(
                  food.image,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      color: Colors.grey.shade200,
                      child: const Icon(Icons.restaurant, size: 40),
                    );
                  },
                ),
                if (available != null)
                  Positioned(
                    left: 8,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: isOutOfStock ? Colors.red : Colors.black87,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        isOutOfStock ? 'Out of stock' : '$available available',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                if (food.quantity > 0)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: CircleAvatar(
                      radius: 15,
                      backgroundColor: green,
                      child: Text(
                        '${food.quantity}',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  food.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '₹${food.price.toStringAsFixed(0)}',
                        style: const TextStyle(
                          color: green,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: canAdd ? () => changeQuantity(food, 1) : null,
                      style: FilledButton.styleFrom(
                        foregroundColor: Colors.white,
                        backgroundColor: canAdd ? green : Colors.grey,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 7,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(Icons.add_shopping_cart, size: 15),
                      label: const Text('Add', style: TextStyle(fontSize: 11)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Mobile cart summary.
  Widget buildMobileCartBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 9, 14, 9),
      color: Colors.white,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$totalQuantity items in cart'),
                Text(
                  '₹${total.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 19,
                    color: green,
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: showMobileCart,
            style: ElevatedButton.styleFrom(
              backgroundColor: green,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            ),
            child: const Text('View Order'),
          ),
        ],
      ),
    );
  }

  // Open cart in bottom sheet.
  void showMobileCart() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      useSafeArea: true,
      builder: (sheetContext) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.82,
          minChildSize: 0.60,
          maxChildSize: 0.96,
          builder: (context, scrollController) {
            return StatefulBuilder(
              builder: (context, setSheetState) {
                return SafeArea(
                  top: false,
                  child: SizedBox.expand(
                    child: buildOrderPanel(
                      scrollController: scrollController,
                      onCartChanged: () => setSheetState(() {}),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  // Current order panel.
  Widget buildOrderPanel({
    ScrollController? scrollController,
    VoidCallback? onCartChanged,
  }) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Current Order',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 14),
          Row(
            children: ['Dine In', 'Takeaway', 'Delivery'].map((type) {
              final active = orderType == type;

              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 5),
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        orderType = type;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: active ? green : cream,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        type,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          color: active ? Colors.white : dark,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          InkWell(
            onTap: _selectCustomer,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cream,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: green.withValues(alpha: 0.25)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.person_outline, color: green),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _selectedCustomer?.name ?? 'Walk-in Customer',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          _selectedCustomer?.phone ??
                              'Tap to select a customer (optional)',
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.keyboard_arrow_down, color: green),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Expanded(
            child: cartItems.isEmpty
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.shopping_bag_outlined,
                          size: 55,
                          color: Colors.grey,
                        ),
                        SizedBox(height: 10),
                        Text('Your cart is empty'),
                        Text(
                          'Add food items to get started',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    controller: scrollController,
                    itemCount: cartItems.length,
                    itemBuilder: (context, index) {
                      final food = cartItems[index];

                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    food.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    '₹${food.price.toStringAsFixed(0)}',
                                    style: const TextStyle(color: Colors.grey),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Remove one ${food.name}',
                              onPressed: () {
                                changeQuantity(food, -1);
                                onCartChanged?.call();
                              },
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                            Text('${food.quantity}'),
                            IconButton(
                              tooltip: 'Add one ${food.name}',
                              onPressed: _canAddFood(food)
                                  ? () {
                                      changeQuantity(food, 1);
                                      onCartChanged?.call();
                                    }
                                  : null,
                              icon: Icon(
                                Icons.add_circle_outline,
                                color: _canAddFood(food) ? green : Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          const Divider(),
          priceRow('Subtotal', subtotal),
          priceRow('Tax (${_configuredTaxRate.toStringAsFixed(2)}%)', tax),
          const Divider(),
          priceRow('Total Amount', total, bold: true),
          const SizedBox(height: 15),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _isCheckingOut ? null : checkout,
              style: ElevatedButton.styleFrom(
                backgroundColor: orange,
                foregroundColor: Colors.white,
              ),
              child: _isCheckingOut
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Proceed to Payment',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  // Amount summary row.
  Widget priceRow(String label, double amount, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              fontSize: bold ? 17 : 14,
            ),
          ),
          Text(
            '₹${amount.toStringAsFixed(2)}',
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              fontSize: bold ? 18 : 14,
              color: bold ? green : dark,
            ),
          ),
        ],
      ),
    );
  }
}
