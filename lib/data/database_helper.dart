import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../models/account_transaction.dart';
import '../models/category.dart';
import '../models/financial_summary.dart';

/// Owns the SQLite database and every read/write against it.
///
/// sqflite commits each statement to disk immediately (and multi-statement
/// work below runs inside SQL transactions), so nothing is lost if the app is
/// closed or killed.
class DatabaseHelper {
  /// [dbFactory] and [dbPath] are injectable for tests (e.g. an in-memory FFI DB).
  DatabaseHelper({this.dbFactory, this.dbPath});

  static final DatabaseHelper instance = DatabaseHelper();

  static const String _dbFileName = 'accounting.db';
  static const int _dbVersion = 2;

  static const String tTransactions = 'transactions';
  static const String tSettings = 'settings';
  static const String kBaseBalance = 'base_balance_cents';

  final DatabaseFactory? dbFactory;
  final String? dbPath;
  Future<Database>? _opening;

  /// Lazily opens the database once; concurrent callers share the same future.
  Future<Database> get database => _opening ??= _openOrReset();

  Future<Database> _openOrReset() async {
    try {
      return await _open();
    } catch (_) {
      _opening = null; // allow a retry on the next call
      rethrow;
    }
  }

  Future<Database> _open() async {
    final path = dbPath ?? await _defaultPath();
    return (dbFactory ?? databaseFactory).openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: _dbVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
  }

  Future<String> _defaultPath() async {
    // Application support dir is private to the app on every platform and,
    // unlike sqflite's default on desktop FFI, does not depend on the CWD.
    final dir = await getApplicationSupportDirectory();
    await Directory(dir.path).create(recursive: true);
    return p.join(dir.path, _dbFileName);
  }

  Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch();
    batch.execute('''
      CREATE TABLE $tTransactions (
        id           INTEGER PRIMARY KEY AUTOINCREMENT,
        type         TEXT    NOT NULL CHECK (type IN ('sale', 'expense')),
        category     TEXT    NOT NULL,
        amount_cents INTEGER NOT NULL CHECK (amount_cents > 0),
        date         INTEGER NOT NULL,
        notes        TEXT,
        created_at   INTEGER NOT NULL,
        updated_at   INTEGER NOT NULL
      )
    ''');
    batch.execute('CREATE INDEX idx_tx_date ON $tTransactions (date)');
    batch.execute(
      'CREATE INDEX idx_tx_type_category ON $tTransactions (type, category)',
    );
    batch.execute('''
      CREATE TABLE $tSettings (
        key   TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
    batch.insert(tSettings, {'key': kBaseBalance, 'value': '0'});
    await batch.commit(noResult: true);
  }

  /// Add schema migrations here when bumping [_dbVersion], e.g.
  /// `if (oldVersion < 2) await db.execute('ALTER TABLE ...');`
  ///
  /// sqflite runs this inside a transaction: if any step fails, nothing
  /// changes and the old data stays intact.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // v2: new list of 10 expense categories.
      for (final entry in TxCategory.legacy.entries) {
        await db.update(
          tTransactions,
          {'category': entry.value.dbValue},
          where: 'category = ?',
          whereArgs: [entry.key],
        );
      }
      // Safety net: anything still unknown becomes "Other" / "Sales".
      final expenseValues = [
        for (final c in TxCategory.forType(TransactionType.expense)) c.dbValue,
      ];
      final marks = List.filled(expenseValues.length, '?').join(', ');
      await db.rawUpdate(
        'UPDATE $tTransactions SET category = ? '
        "WHERE type = 'expense' AND category NOT IN ($marks)",
        [TxCategory.other.dbValue, ...expenseValues],
      );
      await db.rawUpdate(
        'UPDATE $tTransactions SET category = ? '
        "WHERE type = 'sale' AND category <> ?",
        [TxCategory.sales.dbValue, TxCategory.sales.dbValue],
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Transactions CRUD
  // ---------------------------------------------------------------------------

  /// Inserts [tx] and returns it with its new id and timestamps.
  Future<AccountTransaction> insertTransaction(AccountTransaction tx) async {
    final db = await database;
    // Truncate to milliseconds: that is what SQLite stores.
    final now = DateTime.fromMillisecondsSinceEpoch(
      DateTime.now().millisecondsSinceEpoch,
    );
    final row = tx.copyWith(createdAt: now, updatedAt: now).toMap()
      ..remove('id');
    final id = await db.insert(
      tTransactions,
      row,
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
    return tx.copyWith(id: id, createdAt: now, updatedAt: now);
  }

  /// Updates an existing transaction. Throws [StateError] if it no longer
  /// exists.
  Future<void> updateTransaction(AccountTransaction tx) async {
    final id = tx.id;
    if (id == null) {
      throw ArgumentError('Cannot update a transaction without id');
    }
    final db = await database;
    final row = tx.toMap()
      ..remove('id')
      ..remove('created_at')
      ..['updated_at'] = DateTime.now().millisecondsSinceEpoch;
    final count = await db.update(
      tTransactions,
      row,
      where: 'id = ?',
      whereArgs: [id],
    );
    if (count == 0) throw StateError('Transaction $id not found');
  }

  Future<void> deleteTransaction(int id) async {
    final db = await database;
    await db.delete(tTransactions, where: 'id = ?', whereArgs: [id]);
  }

  Future<AccountTransaction?> getTransaction(int id) async {
    final db = await database;
    final rows = await db.query(
      tTransactions,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : AccountTransaction.fromMap(rows.first);
  }

  /// Returns transactions newest first, optionally filtered.
  Future<List<AccountTransaction>> getTransactions({
    TransactionType? type,
    TxCategory? category,
    DateTime? from,
    DateTime? to,
    int? limit,
  }) async {
    final db = await database;
    final where = <String>[];
    final args = <Object>[];
    if (type != null) {
      where.add('type = ?');
      args.add(type.dbValue);
    }
    if (category != null) {
      where.add('category = ?');
      args.add(category.dbValue);
    }
    if (from != null) {
      where.add('date >= ?');
      args.add(AccountTransaction.dateOnly(from).millisecondsSinceEpoch);
    }
    if (to != null) {
      where.add('date <= ?');
      args.add(AccountTransaction.dateOnly(to).millisecondsSinceEpoch);
    }
    final rows = await db.query(
      tTransactions,
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'date DESC, id DESC',
      limit: limit,
    );
    return rows.map(AccountTransaction.fromMap).toList();
  }

  // ---------------------------------------------------------------------------
  // Balances & aggregates
  // ---------------------------------------------------------------------------

  Future<int> getBaseBalance() async {
    final db = await database;
    return _readBaseBalance(db);
  }

  Future<void> setBaseBalance(int cents) async {
    final db = await database;
    await db.insert(tSettings, {
      'key': kBaseBalance,
      'value': cents.toString(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Base balance plus sales/expense totals, read in one consistent snapshot.
  Future<FinancialSummary> getSummary() async {
    final db = await database;
    return db.transaction((txn) async {
      final base = await _readBaseBalance(txn);
      final rows = await txn.rawQuery(
        'SELECT type, COALESCE(SUM(amount_cents), 0) AS total '
        'FROM $tTransactions GROUP BY type',
      );
      var sales = 0;
      var expenses = 0;
      for (final r in rows) {
        final total = (r['total'] as num).toInt();
        switch (TransactionType.fromDb(r['type'] as String)) {
          case TransactionType.sale:
            sales = total;
          case TransactionType.expense:
            expenses = total;
        }
      }
      return FinancialSummary(
        baseBalanceCents: base,
        totalSalesCents: sales,
        totalExpensesCents: expenses,
      );
    });
  }

  /// Total spent per expense category, largest first.
  Future<Map<TxCategory, int>> getExpenseBreakdown() async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT category, SUM(amount_cents) AS total FROM $tTransactions '
      'WHERE type = ? GROUP BY category ORDER BY total DESC',
      [TransactionType.expense.dbValue],
    );
    return {
      for (final r in rows)
        TxCategory.fromDb(r['category'] as String): (r['total'] as num).toInt(),
    };
  }

  Future<int> _readBaseBalance(DatabaseExecutor db) async {
    final rows = await db.query(
      tSettings,
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [kBaseBalance],
    );
    if (rows.isEmpty) return 0;
    return int.tryParse(rows.first['value'] as String) ?? 0;
  }

  // ---------------------------------------------------------------------------
  // Undo, backup restore & app preferences
  // ---------------------------------------------------------------------------

  /// Re-inserts a previously deleted transaction with its original id and
  /// timestamps (used by "Undo").
  Future<void> restoreTransaction(AccountTransaction tx) async {
    if (tx.id == null || tx.createdAt == null || tx.updatedAt == null) {
      throw ArgumentError('Only saved transactions can be restored');
    }
    final db = await database;
    await db.insert(
      tTransactions,
      tx.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  /// Atomically replaces every transaction and the base balance. If anything
  /// fails, the database is left exactly as it was.
  Future<void> replaceAllData({
    required int baseBalanceCents,
    required List<AccountTransaction> transactions,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(tTransactions);
      final batch = txn.batch();
      final now = DateTime.now();
      for (final tx in transactions) {
        final row =
            tx
                .copyWith(
                  createdAt: tx.createdAt ?? now,
                  updatedAt: tx.updatedAt ?? now,
                )
                .toMap()
              ..remove('id');
        batch.insert(
          tTransactions,
          row,
          conflictAlgorithm: ConflictAlgorithm.abort,
        );
      }
      batch.insert(tSettings, {
        'key': kBaseBalance,
        'value': baseBalanceCents.toString(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await batch.commit(noResult: true);
    });
  }

  static const String _prefPrefix = 'pref_';

  /// App preferences (theme, language, …), stored next to the data.
  Future<Map<String, String>> getPreferences() async {
    final db = await database;
    final rows = await db.query(
      tSettings,
      where: 'key LIKE ?',
      whereArgs: ['$_prefPrefix%'],
    );
    return {
      for (final r in rows)
        (r['key'] as String).substring(_prefPrefix.length):
            r['value'] as String,
    };
  }

  Future<void> setPreference(String key, String value) async {
    final db = await database;
    await db.insert(tSettings, {
      'key': '$_prefPrefix$key',
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ---------------------------------------------------------------------------

  /// Permanently removes all transactions and resets the base balance.
  Future<void> resetAll() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(tTransactions);
      await txn.insert(tSettings, {
        'key': kBaseBalance,
        'value': '0',
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<void> close() async {
    final opening = _opening;
    _opening = null;
    if (opening != null) await (await opening).close();
  }
}
