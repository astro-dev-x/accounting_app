import 'dart:io';

import 'package:accounting_app/data/database_helper.dart';
import 'package:accounting_app/models/account_transaction.dart';
import 'package:accounting_app/models/category.dart';
import 'package:accounting_app/utils/money.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory tmp;
  late String dbPath;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('accounting_test');
    dbPath = p.join(tmp.path, 'test.db');
  });

  tearDown(() async => tmp.delete(recursive: true));

  DatabaseHelper open() =>
      DatabaseHelper(dbFactory: databaseFactoryFfi, dbPath: dbPath);

  AccountTransaction tx(TxCategory c, int cents, {String? notes}) =>
      AccountTransaction(
        category: c,
        amountCents: cents,
        date: DateTime(2026, 11, 30),
        notes: notes,
      );

  test('summary: base + sales - expenses', () async {
    final db = open();
    await db.setBaseBalance(100000); // 1,000.00 ghala
    await db.insertTransaction(tx(TxCategory.sales, 50000));
    await db.insertTransaction(tx(TxCategory.shopRent, 20000));
    await db.insertTransaction(tx(TxCategory.fuel, 5050));
    await db.insertTransaction(tx(TxCategory.charity, 1000));

    final s = await db.getSummary();
    expect(s.baseBalanceCents, 100000);
    expect(s.totalSalesCents, 50000);
    expect(s.totalExpensesCents, 26050);
    expect(s.netProfitCents, 23950);
    expect(s.currentBalanceCents, 123950);

    final breakdown = await db.getExpenseBreakdown();
    expect(breakdown.keys.first, TxCategory.shopRent);
    expect(breakdown[TxCategory.fuel], 5050);
    await db.close();
  });

  test('CRUD round-trip', () async {
    final db = open();
    final saved = await db.insertTransaction(
      tx(TxCategory.generalExpenses, 1234, notes: 'lunch'),
    );
    expect(saved.id, isNotNull);

    await db.updateTransaction(
      saved.copyWith(amountCents: 999, category: TxCategory.purchases),
    );
    final updated = (await db.getTransaction(saved.id!))!;
    expect(updated.amountCents, 999);
    expect(updated.category, TxCategory.purchases);
    expect(updated.type, TransactionType.expense);
    expect(updated.notes, 'lunch');

    expect(await db.getTransactions(type: TransactionType.sale), isEmpty);
    expect(
      await db.getTransactions(category: TxCategory.purchases),
      hasLength(1),
    );

    await db.deleteTransaction(saved.id!);
    expect(await db.getTransaction(saved.id!), isNull);
    expect((await db.getSummary()).totalExpensesCents, 0);
    await db.close();
  });

  test('data survives closing and reopening the database', () async {
    final first = open();
    await first.setBaseBalance(5000);
    await first.insertTransaction(tx(TxCategory.sales, 700));
    await first.close();

    final second = open();
    final s = await second.getSummary();
    expect(s.baseBalanceCents, 5000);
    expect(s.totalSalesCents, 700);
    expect(await second.getTransactions(), hasLength(1));
    await second.close();
  });

  test('database rejects non-positive amounts', () async {
    final db = open();
    final raw = await db.database;
    expect(
      () => raw.insert(DatabaseHelper.tTransactions, {
        'type': 'expense',
        'category': 'shop_rent',
        'amount_cents': 0,
        'date': 0,
        'created_at': 0,
        'updated_at': 0,
      }),
      throwsA(isA<DatabaseException>()),
    );
    await db.close();
  });

  group('Money', () {
    test('parse', () {
      expect(Money.parse('12'), 1200);
      expect(Money.parse('12.5'), 1250);
      expect(Money.parse('1,234.56'), 123456);
      expect(Money.parse('0.07'), 7);
      expect(Money.parse('-3.10'), -310);
      expect(Money.parse('12.345'), isNull);
      expect(Money.parse('abc'), isNull);
      expect(Money.parse(''), isNull);
    });

    test('format / toInput', () {
      expect(Money.format(123456), '1,234.56');
      expect(Money.toInput(123456), '1234.56');
      expect(Money.toInput(-5), '-0.05');
    });
  });
}
