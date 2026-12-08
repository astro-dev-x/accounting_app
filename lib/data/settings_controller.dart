import 'package:flutter/material.dart';

import '../services/app_feedback.dart';
import '../utils/money.dart';
import 'database_helper.dart';

enum AppLanguage { system, en, ar }

class Currency {
  const Currency(
    this.code,
    this.enSymbol,
    this.arSymbol, {
    this.prefix = false,
  });

  final String code;
  final String enSymbol;
  final String arSymbol;

  /// English only: put the symbol before the number ($1.00) instead of after.
  final bool prefix;

  static const none = Currency('', '', '');

  static const all = <Currency>[
    Currency('EGP', 'EGP', 'ج.م'),
    Currency('SAR', 'SAR', 'ر.س'),
    Currency('AED', 'AED', 'د.إ'),
    Currency('KWD', 'KWD', 'د.ك'),
    Currency('QAR', 'QAR', 'ر.ق'),
    Currency('BHD', 'BHD', 'د.ب'),
    Currency('OMR', 'OMR', 'ر.ع'),
    Currency('JOD', 'JOD', 'د.أ'),
    Currency('IQD', 'IQD', 'د.ع'),
    Currency('SYP', 'SYP', 'ل.س'),
    Currency('LBP', 'LBP', 'ل.ل'),
    Currency('LYD', 'LYD', 'د.ل'),
    Currency('SDG', 'SDG', 'ج.س'),
    Currency('TND', 'TND', 'د.ت'),
    Currency('DZD', 'DZD', 'د.ج'),
    Currency('MAD', 'MAD', 'د.م'),
    Currency('YER', 'YER', 'ر.ي'),
    Currency('TRY', '₺', '₺', prefix: true),
    Currency('USD', r'$', r'$', prefix: true),
    Currency('EUR', '€', '€', prefix: true),
    Currency('GBP', '£', '£', prefix: true),
    none,
  ];

  static Currency byCode(String? code) =>
      all.firstWhere((c) => c.code == code, orElse: () => all.first);
}

/// User preferences, persisted in the same SQLite database as the data.
class SettingsController extends ChangeNotifier {
  SettingsController(this._db);

  final DatabaseHelper _db;

  ThemeMode _themeMode = ThemeMode.system;
  AppLanguage _language = AppLanguage.system;
  Currency _currency = Currency.all.first;
  bool _sounds = true;
  bool _vibration = true;

  ThemeMode get themeMode => _themeMode;
  AppLanguage get language => _language;
  Currency get currency => _currency;
  bool get sounds => _sounds;
  bool get vibration => _vibration;

  Locale? get locale => switch (_language) {
    AppLanguage.system => null,
    AppLanguage.en => const Locale('en'),
    AppLanguage.ar => const Locale('ar'),
  };

  /// Loads saved preferences. Falls back to defaults if anything is missing
  /// or unreadable, so a bad value can never stop the app from starting.
  Future<void> load() async {
    try {
      final p = await _db.getPreferences();
      _themeMode = ThemeMode.values.asNameMap()[p['theme']] ?? _themeMode;
      _language = AppLanguage.values.asNameMap()[p['language']] ?? _language;
      if (p.containsKey('currency')) _currency = Currency.byCode(p['currency']);
      _sounds = p['sounds'] != 'false';
      _vibration = p['vibration'] != 'false';
    } catch (_) {
      // Keep defaults; the database error is surfaced by AccountingStore.
    }
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode v) =>
      _set(() => _themeMode = v, 'theme', v.name);
  Future<void> setLanguage(AppLanguage v) =>
      _set(() => _language = v, 'language', v.name);
  Future<void> setCurrency(Currency v) =>
      _set(() => _currency = v, 'currency', v.code);
  Future<void> setSounds(bool v) => _set(() => _sounds = v, 'sounds', '$v');
  Future<void> setVibration(bool v) =>
      _set(() => _vibration = v, 'vibration', '$v');

  Future<void> _set(VoidCallback apply, String key, String value) async {
    apply();
    notifyListeners();
    await _db.setPreference(key, value);
  }

  /// Formats cents with the chosen currency, e.g. "EGP 1,234.50" /
  /// "1,234.50 ج.م". In Arabic the number is wrapped in a left-to-right
  /// isolate so the minus sign stays in the right place.
  String money(int cents, {required bool arabic}) {
    final number = Money.format(cents);
    final c = _currency;
    if (arabic) {
      final n = '\u2066$number\u2069';
      return c.arSymbol.isEmpty ? n : '$n ${c.arSymbol}';
    }
    if (c.enSymbol.isEmpty) return number;
    if (c.prefix) {
      return cents < 0
          ? '-${c.enSymbol}${Money.format(-cents)}'
          : '${c.enSymbol}$number';
    }
    return '$number ${c.enSymbol}';
  }
}

/// Provides [SettingsController] and [AppFeedback] to the widget tree.
class SettingsScope extends InheritedNotifier<SettingsController> {
  const SettingsScope({
    super.key,
    required SettingsController settings,
    required this.feedback,
    required super.child,
  }) : super(notifier: settings);

  final AppFeedback feedback;

  static SettingsController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SettingsScope>()!.notifier!;

  static SettingsController read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SettingsScope>()!.notifier!;

  static AppFeedback feedbackOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SettingsScope>()!.feedback;
}
