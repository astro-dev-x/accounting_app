import 'package:flutter/material.dart';

/// Whether a transaction brings money in (sale) or takes money out (expense).
enum TransactionType {
  sale('sale', 'Sale'),
  expense('expense', 'Expense');

  const TransactionType(this.dbValue, this.label);

  /// Value persisted in SQLite. Never change existing values.
  final String dbValue;
  final String label;

  static TransactionType fromDb(String value) => values.firstWhere(
    (t) => t.dbValue == value,
    orElse: () => throw FormatException('Unknown transaction type: $value'),
  );
}

/// Every category belongs to exactly one [TransactionType], so a transaction's
/// type is always derived from its category and can never be inconsistent.
///
/// Expense categories are listed in the order they appear in the app.
enum TxCategory {
  sales(
    'sales',
    'Sales',
    TransactionType.sale,
    Icons.point_of_sale,
    Color(0xFF2E7D32),
  ),
  workerSalaries(
    'worker_salaries',
    'Worker Salaries',
    TransactionType.expense,
    Icons.groups_outlined,
    Color(0xFF6D4C41),
  ),
  salary(
    'salary',
    'Salary',
    TransactionType.expense,
    Icons.badge_outlined,
    Color(0xFF8E24AA),
  ),
  electricity(
    'electricity',
    'Electricity',
    TransactionType.expense,
    Icons.bolt,
    Color(0xFFF9A825),
  ),
  internet(
    'internet',
    'Internet',
    TransactionType.expense,
    Icons.wifi,
    Color(0xFF00897B),
  ),
  generalExpenses(
    'general_expenses',
    'General Expenses',
    TransactionType.expense,
    Icons.receipt_long_outlined,
    Color(0xFF546E7A),
  ),
  charity(
    'charity',
    'Charity',
    TransactionType.expense,
    Icons.volunteer_activism_outlined,
    Color(0xFFD81B60),
  ),
  purchases(
    'purchases',
    'Purchases',
    TransactionType.expense,
    Icons.shopping_bag_outlined,
    Color(0xFF1E88E5),
  ),
  shopRent(
    'shop_rent',
    'Shop Rent',
    TransactionType.expense,
    Icons.storefront_outlined,
    Color(0xFF5C6BC0),
  ),
  fuel(
    'fuel',
    'Fuel / Gasoline',
    TransactionType.expense,
    Icons.local_gas_station_outlined,
    Color(0xFFF4511E),
  ),
  other(
    'other',
    'Other',
    TransactionType.expense,
    Icons.more_horiz,
    Color(0xFF757575),
  );

  const TxCategory(this.dbValue, this.label, this.type, this.icon, this.color);

  /// Value persisted in SQLite. Never change existing values.
  final String dbValue;
  final String label;
  final TransactionType type;
  final IconData icon;

  /// Used in charts and category badges.
  final Color color;

  /// Categories from older app versions and what they became. Used by the
  /// database migration and when restoring old backup files.
  static const Map<String, TxCategory> legacy = {
    'rent': TxCategory.shopRent,
    'goods': TxCategory.purchases,
    'food': TxCategory.generalExpenses,
  };

  static List<TxCategory> forType(TransactionType type) =>
      values.where((c) => c.type == type).toList();

  /// Never throws: old values are mapped via [legacy], and anything unknown
  /// becomes [other], so unexpected data can't crash the app.
  static TxCategory fromDb(String value) {
    for (final c in values) {
      if (c.dbValue == value) return c;
    }
    return legacy[value] ?? TxCategory.other;
  }
}
