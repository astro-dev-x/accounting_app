import 'dart:io';

import 'package:accounting_app/data/accounting_store.dart';
import 'package:accounting_app/data/database_helper.dart';
import 'package:accounting_app/data/settings_controller.dart';
import 'package:accounting_app/main.dart';
import 'package:accounting_app/models/account_transaction.dart';
import 'package:accounting_app/models/category.dart';
import 'package:accounting_app/services/app_feedback.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Fails with the full Flutter diagnostics (which widget overflowed, where).
void expectNoError(WidgetTester tester, String where) {
  final e = tester.takeException();
  if (e != null) fail('$where: ${e is FlutterError ? e.toStringDeep() : e}');
}

/// Renders every screen at phone, tablet and laptop sizes in English and
/// Arabic, failing on any layout overflow or exception.
void main() {
  sqfliteFfiInit();

  const sizes = {
    'small phone': Size(320, 640),
    'phone': Size(390, 844),
    'phone landscape': Size(844, 390),
    'tablet': Size(820, 1180),
    'laptop': Size(1366, 768),
    'full HD': Size(1920, 1080),
  };

  for (final lang in [AppLanguage.en, AppLanguage.ar]) {
    for (final entry in sizes.entries) {
      testWidgets('${lang.name} · ${entry.key}', (tester) async {
        final dir = await tester.runAsync(
          () => Directory.systemTemp.createTemp('accounting_ui'),
        );
        addTearDown(() => tester.runAsync(() => dir!.delete(recursive: true)));

        final db = DatabaseHelper(
          dbFactory: databaseFactoryFfi,
          dbPath: p.join(dir!.path, 'ui.db'),
        );
        final settings = SettingsController(db);
        final store = AccountingStore(db);
        await tester.runAsync(() async {
          await initializeDateFormatting();
          await settings.setLanguage(lang);
          await settings.setSounds(false);
          await settings.setVibration(false);
          await db.setBaseBalance(1500000);
          final now = DateTime.now();
          var day = 0;
          for (final c in TxCategory.values) {
            for (var i = 0; i < 3; i++) {
              await db.insertTransaction(
                AccountTransaction(
                  category: c,
                  amountCents: 123456789 + i * 1000,
                  date: DateTime(now.year, now.month - i, 1 + (day++ % 27)),
                  notes: i == 0
                      ? 'A rather long note to test ellipsis in lists'
                      : null,
                ),
              );
            }
          }
          await store.load();
        });
        addTearDown(() => tester.runAsync(db.close));

        tester.view.physicalSize = entry.value;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          AccountingApp(
            store: store,
            settings: settings,
            feedback: AppFeedback(settings),
          ),
        );
        await tester.pumpAndSettle();
        expectNoError(tester, 'dashboard');

        // Visit every tab.
        for (final icon in [
          Icons.point_of_sale_outlined,
          Icons.shopping_cart_outlined,
          Icons.settings_outlined,
          Icons.dashboard_outlined,
        ]) {
          await tester.tap(find.byIcon(icon).last);
          await tester.pumpAndSettle();
          expectNoError(tester, 'tab $icon');
        }

        // Open the add form (dialog on wide screens, page on phones).
        await tester.tap(find.byIcon(Icons.add).first);
        await tester.pumpAndSettle();
        expect(find.byType(TextFormField), findsWidgets);
        expectNoError(tester, 'form');
      });
    }
  }
}
