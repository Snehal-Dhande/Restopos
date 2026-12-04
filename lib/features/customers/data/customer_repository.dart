import 'package:sqflite/sqflite.dart';

import '../../../data/database/app_database.dart';
import '../domain/customer_model.dart';

class CustomerRepository {
  CustomerRepository._();

  static final CustomerRepository instance = CustomerRepository._();

  Future<int> addCustomer(CustomerModel customer) async {
    final db = await AppDatabase.instance.database;

    return db.insert(
      'customers',
      customer.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<List<CustomerModel>> getAllCustomers() async {
    final db = await AppDatabase.instance.database;

    final rows = await db.query('customers', orderBy: 'id DESC');

    return rows.map(CustomerModel.fromMap).toList();
  }

  Future<List<CustomerModel>> searchCustomers(String query) async {
    final db = await AppDatabase.instance.database;

    final rows = await db.query(
      'customers',
      where: 'name LIKE ? OR phone LIKE ?',
      whereArgs: ['%$query%', '%$query%'],
      orderBy: 'name ASC',
    );

    return rows.map(CustomerModel.fromMap).toList();
  }

  Future<int> updateCustomer(CustomerModel customer) async {
    if (customer.id == null) {
      throw ArgumentError('Customer ID is required');
    }

    final db = await AppDatabase.instance.database;

    return db.update(
      'customers',
      customer.toMap(),
      where: 'id = ?',
      whereArgs: [customer.id],
    );
  }

  Future<int> deleteCustomer(int id) async {
    final db = await AppDatabase.instance.database;

    return db.delete('customers', where: 'id = ?', whereArgs: [id]);
  }
}
