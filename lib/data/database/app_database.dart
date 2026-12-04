import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase._internal();
  static final AppDatabase instance = AppDatabase._internal();
  static const String _databaseName = 'restopos.db';
  static const int _databaseVersion = 9;
  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _databaseName);
    return openDatabase(
      path,
      version: _databaseVersion,
      onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) async {
        await _createBaseTables(db);
        await _createInventoryTables(db);
        await _createRecipeTables(db);
        await _createRestaurantSettingsTable(db);
        await _createStaffTable(db);
        await _createAuthAccountsTable(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) await _createCustomersTable(db);
        if (oldVersion < 3) await _addCustomerIdToOrders(db);
        if (oldVersion < 5) await _createInventoryTables(db);
        if (oldVersion < 6) await _createRecipeTables(db);
        if (oldVersion < 7) await _createRestaurantSettingsTable(db);
        if (oldVersion < 8) await _createStaffTable(db);
        if (oldVersion < 9) await _createAuthAccountsTable(db);
      },
    );
  }

  Future<void> _createBaseTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS orders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        order_number TEXT NOT NULL, order_type TEXT NOT NULL,
        items TEXT NOT NULL, subtotal REAL NOT NULL DEFAULT 0,
        tax REAL NOT NULL DEFAULT 0, total REAL NOT NULL DEFAULT 0,
        payment_method TEXT,
        payment_status TEXT NOT NULL DEFAULT 'pending',
        order_status TEXT NOT NULL DEFAULT 'placed',
        created_at TEXT NOT NULL, customer_id INTEGER
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS menu_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL, category TEXT NOT NULL,
        price REAL NOT NULL DEFAULT 0, image TEXT,
        is_available INTEGER NOT NULL DEFAULT 1
      )
    ''');
    await _createCustomersTable(db);
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_orders_customer_id ON orders(customer_id)',
    );
  }

  Future<void> _createCustomersTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS customers (
        id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
        phone TEXT NOT NULL UNIQUE, email TEXT,
        loyalty_points INTEGER NOT NULL DEFAULT 0,
        total_spent REAL NOT NULL DEFAULT 0, created_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> _addCustomerIdToOrders(DatabaseExecutor db) async {
    final columns = await db.rawQuery('PRAGMA table_info(orders)');
    if (!columns.any((c) => c['name'] == 'customer_id')) {
      await db.execute('ALTER TABLE orders ADD COLUMN customer_id INTEGER');
    }
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_orders_customer_id ON orders(customer_id)',
    );
  }

  Future<void> _createInventoryTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS inventory_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL COLLATE NOCASE UNIQUE, category TEXT NOT NULL,
        unit TEXT NOT NULL, current_quantity REAL NOT NULL DEFAULT 0,
        minimum_quantity REAL NOT NULL DEFAULT 0,
        unit_cost REAL NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL, updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS stock_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        ingredient_id INTEGER NOT NULL, ingredient_name TEXT NOT NULL,
        transaction_type TEXT NOT NULL, quantity REAL NOT NULL,
        previous_quantity REAL NOT NULL, new_quantity REAL NOT NULL,
        note TEXT, created_at TEXT NOT NULL,
        FOREIGN KEY (ingredient_id) REFERENCES inventory_items(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_inventory_items_name ON inventory_items(name)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_stock_history_ingredient_id ON stock_history(ingredient_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_stock_history_created_at ON stock_history(created_at)',
    );
  }

  Future<void> _createRecipeTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS recipes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        menu_item_name TEXT NOT NULL COLLATE NOCASE UNIQUE,
        instructions TEXT, created_at TEXT NOT NULL, updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS recipe_ingredients (
        id INTEGER PRIMARY KEY AUTOINCREMENT, recipe_id INTEGER NOT NULL,
        ingredient_id INTEGER NOT NULL, quantity_per_serving REAL NOT NULL,
        FOREIGN KEY (recipe_id) REFERENCES recipes(id) ON DELETE CASCADE,
        FOREIGN KEY (ingredient_id) REFERENCES inventory_items(id) ON DELETE RESTRICT,
        UNIQUE(recipe_id, ingredient_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS inventory_deductions (
        id INTEGER PRIMARY KEY AUTOINCREMENT, order_id INTEGER NOT NULL UNIQUE,
        created_at TEXT NOT NULL,
        FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_recipe_ingredients_recipe_id ON recipe_ingredients(recipe_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_recipe_ingredients_ingredient_id ON recipe_ingredients(ingredient_id)',
    );
  }

  Future<void> _createRestaurantSettingsTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS restaurant_settings (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        restaurant_name TEXT NOT NULL DEFAULT 'GARAVA',
        address TEXT NOT NULL DEFAULT 'Shikrapur, Pune, Maharashtra',
        phone TEXT NOT NULL DEFAULT '',
        gst_status TEXT NOT NULL DEFAULT 'Not Confirmed',
        gstin TEXT NOT NULL DEFAULT '',
        tax_rate REAL NOT NULL DEFAULT 5.0
      )
    ''');
    await db.insert('restaurant_settings', {
      'id': 1,
      'restaurant_name': 'GARAVA',
      'address': 'Shikrapur, Pune, Maharashtra',
      'phone': '',
      'gst_status': 'Not Confirmed',
      'gstin': '',
      'tax_rate': 5.0,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<void> _createStaffTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS staff (
        id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
        phone TEXT NOT NULL DEFAULT '', role TEXT NOT NULL DEFAULT 'Cashier',
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL, updated_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_staff_name ON staff(name)',
    );
  }

  Future<void> _createAuthAccountsTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS auth_accounts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        staff_id INTEGER UNIQUE,
        full_name TEXT NOT NULL,
        email TEXT NOT NULL COLLATE NOCASE UNIQUE,
        password_salt TEXT NOT NULL,
        password_hash TEXT NOT NULL,
        role TEXT NOT NULL,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (staff_id) REFERENCES staff(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_auth_accounts_email ON auth_accounts(email)',
    );
  }

  Future<void> close() async {
    final db = _database;
    if (db != null && db.isOpen) await db.close();
    _database = null;
  }
}
