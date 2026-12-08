import 'dart:io';

import 'package:accounting_app/data/database_helper.dart';
import 'package:accounting_app/data/settings_controller.dart';
import 'package:accounting_app/l10n/strings.dart';
import 'package:accounting_app/models/account_transaction.dart';
import 'package:accounting_app/models/category.dart';
import 'package:accounting_app/models/period.dart';
import 'package:accounting_app/services/backup_service.dart';
import 'package:accounting_app/utils/money.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory tmp;
  late DatabaseHelper db;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('accounting_features');
    db = DatabaseHelper(
      dbFactory: databaseFactoryFfi,
      dbPath: p.join(tmp.path, 't.db'),
    );
  });
  tearDown(() async {
    await db.close();
    await tmp.delete(recursive: true);
  });

  AccountTransaction tx(TxCategory c, int cents, DateTime d, {String? notes}) =>
      AccountTransaction(
        category: c,
        amountCents: cents,
        date: d,
        notes: notes,
      );

  test('undo: a deleted transaction is restored with the same id', () async {
    final saved = await db.insertTransaction(
      tx(TxCategory.shopRent, 5000, DateTime(2026, 5, 1)),
    );
    await db.deleteTransaction(saved.id!);
    expect(await db.getTransactions(), isEmpty);
    await db.restoreTransaction(saved);
    final back = await db.getTransaction(saved.id!);
    expect(back!.amountCents, 5000);
    expect(back.createdAt, saved.createdAt);
  });

  test(
    'backup → restore round-trip keeps every value (incl. Arabic notes)',
    () async {
      await db.setBaseBalance(-2550);
      await db.insertTransaction(
        tx(
          TxCategory.sales,
          99999,
          DateTime(2026, 1, 31),
          notes: 'بيع "خاص", اليوم',
        ),
      );
      await db.insertTransaction(tx(TxCategory.fuel, 1, DateTime(2025, 12, 1)));
      final json = BackupService.buildBackupJson(
        baseBalanceCents: await db.getBaseBalance(),
        transactions: await db.getTransactions(),
      );

      await db.resetAll();
      final data = BackupService.parseBackupJson(json);
      await db.replaceAllData(
        baseBalanceCents: data.baseBalanceCents,
        transactions: data.transactions,
      );

      final s = await db.getSummary();
      expect(s.baseBalanceCents, -2550);
      expect(s.totalSalesCents, 99999);
      expect(s.totalExpensesCents, 1);
      final all = await db.getTransactions();
      expect(all.first.notes, 'بيع "خاص", اليوم');
      expect(all.first.date, DateTime(2026, 1, 31));
    },
  );

  test('old v1 database migrates to the new categories without losing data', () async {
    final path = p.join(tmp.path, 'old.db');
    // Build a database exactly like app version 1 created it.
    final old = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (d, _) async {
          await d.execute('''
            CREATE TABLE transactions (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              type TEXT NOT NULL CHECK (type IN ('sale', 'expense')),
              category TEXT NOT NULL,
              amount_cents INTEGER NOT NULL CHECK (amount_cents > 0),
              date INTEGER NOT NULL, notes TEXT,
              created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL)''');
          await d.execute(
            'CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
          );
          await d.insert('settings', {
            'key': 'base_balance_cents',
            'value': '777',
          });
        },
      ),
    );
    var id = 0;
    for (final (type, cat) in [
      ('sale', 'sales'),
      ('expense', 'rent'),
      ('expense', 'fuel'),
      ('expense', 'charity'),
      ('expense', 'food'),
      ('expense', 'goods'),
      ('expense', 'something_weird'),
    ]) {
      await old.insert('transactions', {
        'id': ++id,
        'type': type,
        'category': cat,
        'amount_cents': 100 * id,
        'date': 0,
        'notes': cat,
        'created_at': 0,
        'updated_at': 0,
      });
    }
    await old.close();

    final migrated = DatabaseHelper(
      dbFactory: databaseFactoryFfi,
      dbPath: path,
    );
    final byNote = {
      for (final t in await migrated.getTransactions()) t.notes: t.category,
    };
    expect(byNote, {
      'sales': TxCategory.sales,
      'rent': TxCategory.shopRent,
      'fuel': TxCategory.fuel,
      'charity': TxCategory.charity,
      'food': TxCategory.generalExpenses,
      'goods': TxCategory.purchases,
      'something_weird': TxCategory.other,
    });
    final summary = await migrated.getSummary();
    expect(summary.baseBalanceCents, 777);
    expect(summary.totalSalesCents, 100);
    expect(summary.totalExpensesCents, 2700); // 200+300+…+700, nothing lost
    final raw = await migrated.database;
    expect(await raw.getVersion(), 2);
    await migrated.close();
  });

  test('old backup files with old category names still restore', () {
    final data = BackupService.parseBackupJson(
      '{"app":"accounting_app","format":1,"base_balance_cents":0,'
      '"transactions":[{"category":"goods","amount_cents":5,"date":"2026-01-01"},'
      '{"category":"rent","amount_cents":6,"date":"2026-01-02"}]}',
    );
    expect(data.transactions.map((t) => t.category), [
      TxCategory.purchases,
      TxCategory.shopRent,
    ]);
  });

  test('exactly the 10 requested expense categories, in order', () {
    expect(
      TxCategory.forType(TransactionType.expense).map(S.ar.categoryLabel),
      [
        'رواتب عمال',
        'راتب',
        'كهرباء',
        'نت',
        'مصاريف',
        'صدقة',
        'مشتريات',
        'أجار محل',
        'بنزين',
        'أخرى',
      ],
    );
  });

  test('invalid backups are rejected before touching data', () {
    expect(() => BackupService.parseBackupJson('hello'), throwsFormatException);
    expect(
      () => BackupService.parseBackupJson('{"app":"other"}'),
      throwsFormatException,
    );
    expect(
      () => BackupService.parseBackupJson(
        '{"app":"accounting_app","format":1,"base_balance_cents":0,'
        '"transactions":[{"category":"shop_rent","amount_cents":-5,"date":"2026-01-01"}]}',
      ),
      throwsFormatException,
    );
  });

  test('CSV escapes commas/quotes and starts with a BOM for Excel', () {
    final csv = BackupService.buildCsv([
      tx(
        TxCategory.generalExpenses,
        1250,
        DateTime(2026, 3, 4),
        notes: 'bread, "fresh"',
      ),
    ], S.en);
    expect(csv.startsWith('﻿'), isTrue);
    expect(
      csv,
      contains('2026-03-04,Expense,General Expenses,-12.50,"bread, ""fresh"""'),
    );
  });

  test('preferences persist', () async {
    final a = SettingsController(db);
    await a.setLanguage(AppLanguage.ar);
    await a.setThemeMode(ThemeMode.dark);
    await a.setSounds(false);
    await a.setCurrency(Currency.byCode('SAR'));
    final b = SettingsController(db);
    await b.load();
    expect(b.language, AppLanguage.ar);
    expect(b.themeMode, ThemeMode.dark);
    expect(b.sounds, isFalse);
    expect(b.currency.code, 'SAR');
    expect(b.money(-123456, arabic: true), contains('ر.س'));
    expect(b.money(-123456, arabic: false), '-1,234.56 SAR');
  });

  test('Arabic-Indic digits are accepted', () {
    expect(Money.parse('١٢٣٫٥'), 12350);
    expect(Money.parse('۱,۰۰۰'), 100000);
  });

  group('Period', () {
    final now = DateTime(2026, 12, 2); // Wednesday
    test('today / month / year', () {
      expect(
        const Period(PeriodKind.today)
            .contains(DateTime(2026, 12, 2), now: now),
        isTrue,
      );
      expect(
        const Period(PeriodKind.today)
            .contains(DateTime(2026, 12, 1), now: now),
        isFalse,
      );
      expect(
        const Period(PeriodKind.month)
            .contains(DateTime(2026, 12, 31), now: now),
        isTrue,
      );
      expect(
        const Period(PeriodKind.month)
            .contains(DateTime(2026, 11, 30), now: now),
        isFalse,
      );
      expect(
        const Period(PeriodKind.year).contains(DateTime(2026, 1, 1), now: now),
        isTrue,
      );
    });
    test('week respects first day of week (Saturday for Arabic)', () {
      const week = Period(PeriodKind.week);
      // Week starting Saturday: Sat 28 Nov – Fri 4 Dec.
      expect(
        week.contains(DateTime(2026, 11, 28), now: now, firstDayOfWeek: 6),
        isTrue,
      );
      expect(
        week.contains(DateTime(2026, 11, 27), now: now, firstDayOfWeek: 6),
        isFalse,
      );
      // Week starting Monday: Mon 30 Nov – Sun 6 Dec.
      expect(
        week.contains(DateTime(2026, 11, 29), now: now, firstDayOfWeek: 1),
        isFalse,
      );
      expect(
        week.contains(DateTime(2026, 12, 6), now: now, firstDayOfWeek: 1),
        isTrue,
      );
    });
    test('custom range is inclusive', () {
      final p = Period(
        PeriodKind.custom,
        customRange: DateTimeRange(
          start: DateTime(2026, 1, 10),
          end: DateTime(2026, 1, 20),
        ),
      );
      expect(p.contains(DateTime(2026, 1, 20), now: now), isTrue);
      expect(p.contains(DateTime(2026, 1, 21), now: now), isFalse);
    });
  });
}
