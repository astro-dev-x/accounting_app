import 'package:flutter/widgets.dart';

import '../models/account_transaction.dart';
import '../models/category.dart';
import '../models/financial_summary.dart';
import 'database_helper.dart';

/// App state backed by [DatabaseHelper]. Every mutation is written to SQLite
/// first; the in-memory view is then reloaded from the database, so the UI
/// always reflects exactly what is persisted.
class AccountingStore extends ChangeNotifier {
  AccountingStore(this._db);

  final DatabaseHelper _db;

  List<AccountTransaction> _transactions = const [];
  FinancialSummary _summary = FinancialSummary.empty;
  Map<TxCategory, int> _expenseBreakdown = const {};
  bool _loading = true;
  Object? _error;

  List<AccountTransaction> get transactions => _transactions;
  FinancialSummary get summary => _summary;
  Map<TxCategory, int> get expenseBreakdown => _expenseBreakdown;
  bool get isLoading => _loading;
  Object? get error => _error;

  List<AccountTransaction> byType(TransactionType type) =>
      _transactions.where((t) => t.type == type).toList();

  /// Initial load / pull-to-refresh. Errors are captured in [error].
  Future<void> load() async {
    try {
      await _fetch();
      _error = null;
    } catch (e) {
      _error = e;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> addTransaction(AccountTransaction tx) async {
    await _db.insertTransaction(tx);
    await _reload();
  }

  Future<void> updateTransaction(AccountTransaction tx) async {
    await _db.updateTransaction(tx);
    await _reload();
  }

  Future<void> deleteTransaction(int id) async {
    await _db.deleteTransaction(id);
    await _reload();
  }

  /// Puts back a transaction removed by [deleteTransaction] (Undo).
  Future<void> restoreTransaction(AccountTransaction tx) async {
    await _db.restoreTransaction(tx);
    await _reload();
  }

  /// Replaces everything with the contents of a backup.
  Future<void> replaceAllData({
    required int baseBalanceCents,
    required List<AccountTransaction> transactions,
  }) async {
    await _db.replaceAllData(
      baseBalanceCents: baseBalanceCents,
      transactions: transactions,
    );
    await _reload();
  }

  Future<void> setBaseBalance(int cents) async {
    await _db.setBaseBalance(cents);
    await _reload();
  }

  Future<void> resetAll() async {
    await _db.resetAll();
    await _reload();
  }

  Future<void> _reload() async {
    await _fetch();
    _error = null;
    notifyListeners();
  }

  Future<void> _fetch() async {
    final results = await Future.wait([
      _db.getTransactions(),
      _db.getSummary(),
      _db.getExpenseBreakdown(),
    ]);
    _transactions = results[0] as List<AccountTransaction>;
    _summary = results[1] as FinancialSummary;
    _expenseBreakdown = results[2] as Map<TxCategory, int>;
  }
}

/// Exposes the [AccountingStore] to the widget tree and rebuilds dependents
/// when it changes.
class StoreScope extends InheritedNotifier<AccountingStore> {
  const StoreScope({
    super.key,
    required AccountingStore store,
    required super.child,
  }) : super(notifier: store);

  /// Use in `build` — rebuilds when the store changes.
  static AccountingStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;

  /// Use in callbacks — does not subscribe to changes.
  static AccountingStore read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
