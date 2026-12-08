import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../l10n/strings.dart';
import '../models/account_transaction.dart';
import '../models/category.dart';
import '../utils/money.dart';

/// The contents of a backup file.
class BackupData {
  const BackupData({
    required this.baseBalanceCents,
    required this.transactions,
  });

  final int baseBalanceCents;
  final List<AccountTransaction> transactions;
}

/// Builds and parses backup (JSON) and export (CSV) files, and talks to the
/// platform's save/open dialogs.
class BackupService {
  BackupService._();

  static const int formatVersion = 1;
  static const String appId = 'accounting_app';
  static String _two(int v) => v.toString().padLeft(2, '0');

  /// "2026-03-04". Hand-rolled so it never depends on locale data.
  static String isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}';

  static DateTime parseIsoDate(String text) {
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(text);
    if (m == null) throw const FormatException('bad date');
    final d = DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
    if (isoDate(d) != text) throw const FormatException('bad date');
    return d;
  }

  // ---------------------------------------------------------------- JSON

  static String buildBackupJson({
    required int baseBalanceCents,
    required List<AccountTransaction> transactions,
  }) {
    return const JsonEncoder.withIndent('  ').convert({
      'app': appId,
      'format': formatVersion,
      'exported_at': DateTime.now().toIso8601String(),
      'base_balance_cents': baseBalanceCents,
      'transactions': [
        for (final t in transactions)
          {
            'category': t.category.dbValue,
            'amount_cents': t.amountCents,
            // Calendar date as text: identical on every device / time zone.
            'date': isoDate(t.date),
            'notes': t.notes,
            'created_at': t.createdAt?.millisecondsSinceEpoch,
            'updated_at': t.updatedAt?.millisecondsSinceEpoch,
          },
      ],
    });
  }

  /// Validates the whole file before anything is restored. Throws
  /// [FormatException] describing the first problem found.
  static BackupData parseBackupJson(String text) {
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      throw const FormatException('not a JSON file');
    }
    if (decoded is! Map<String, dynamic> || decoded['app'] != appId) {
      throw const FormatException('not an Accounting backup');
    }
    final format = decoded['format'];
    if (format is! int || format > formatVersion) {
      throw const FormatException('made by a newer version of the app');
    }
    final base = decoded['base_balance_cents'];
    final rows = decoded['transactions'];
    if (base is! int || rows is! List) {
      throw const FormatException('missing data');
    }

    final transactions = <AccountTransaction>[];
    for (var i = 0; i < rows.length; i++) {
      final r = rows[i];
      try {
        if (r is! Map<String, dynamic>) throw const FormatException('bad row');
        final amount = r['amount_cents'];
        if (amount is! int || amount <= 0) {
          throw const FormatException('bad amount');
        }
        final created = r['created_at'];
        final updated = r['updated_at'];
        transactions.add(
          AccountTransaction(
            category: TxCategory.fromDb(r['category'] as String),
            amountCents: amount,
            date: parseIsoDate(r['date'] as String),
            notes: r['notes'] as String?,
            createdAt: created is int
                ? DateTime.fromMillisecondsSinceEpoch(created)
                : null,
            updatedAt: updated is int
                ? DateTime.fromMillisecondsSinceEpoch(updated)
                : null,
          ),
        );
      } catch (_) {
        throw FormatException('transaction #${i + 1} is invalid');
      }
    }
    return BackupData(baseBalanceCents: base, transactions: transactions);
  }

  // ----------------------------------------------------------------- CSV

  /// CSV with a UTF-8 BOM so Excel shows Arabic text correctly.
  static String buildCsv(List<AccountTransaction> transactions, S s) {
    String cell(String v) =>
        RegExp(r'[",\n\r]').hasMatch(v) ? '"${v.replaceAll('"', '""')}"' : v;

    final b = StringBuffer('﻿')
      ..writeln(
        [s.date, s.type, s.category, s.amount, s.notes].map(cell).join(','),
      );
    for (final t in transactions) {
      final signed = t.isSale ? t.amountCents : -t.amountCents;
      b.writeln(
        [
          isoDate(t.date),
          s.typeLabel(t.type),
          s.categoryLabel(t.category),
          Money.toInput(signed),
          t.notes ?? '',
        ].map(cell).join(','),
      );
    }
    return b.toString();
  }

  // ------------------------------------------------------------ File I/O

  static String timestamp() {
    final n = DateTime.now();
    return '${isoDate(n)}_${_two(n.hour)}${_two(n.minute)}';
  }

  /// Shows a "Save as" dialog and writes [text]. Returns the saved location,
  /// or null if the user cancelled.
  static Future<Uri?> saveText({
    required String fileName,
    required String text,
    required String mimeType,
    String? dialogTitle,
  }) {
    return FilePicker.saveFile(
      fileName: fileName,
      bytes: Uint8List.fromList(utf8.encode(text)),
      mimeType: mimeType,
      dialogTitle: dialogTitle,
    );
  }

  /// Shows an "Open" dialog for a backup file. Returns its text, or null if
  /// the user cancelled.
  static Future<String?> pickBackupText({String? dialogTitle}) async {
    final file = await FilePicker.pickFile(
      dialogTitle: dialogTitle,
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (file == null) return null;
    return utf8.decode(await file.readAsBytes(), allowMalformed: false);
  }
}
