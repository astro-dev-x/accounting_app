import 'package:flutter/widgets.dart';

import '../models/category.dart';
import '../models/period.dart';

/// All user-visible text in English and Arabic.
///
/// Usage: `final s = S.of(context); Text(s.dashboard)`.
class S {
  const S._(this.isArabic);

  static const S en = S._(false);
  static const S ar = S._(true);

  static S of(BuildContext context) =>
      Localizations.localeOf(context).languageCode == 'ar' ? ar : en;

  final bool isArabic;
  String get localeName => isArabic ? 'ar' : 'en';

  String _(String en, String ar) => isArabic ? ar : en;

  // App & navigation
  String get appTitle => _('Accounting', 'المحاسبة');
  String get dashboard => _('Dashboard', 'الرئيسية');
  String get sales => _('Sales', 'المبيعات');
  String get expenses => _('Expenses', 'المصروفات');
  String get purchasesAndExpenses =>
      _('Purchases & Expenses', 'المشتريات والمصروفات');
  String get settings => _('Settings', 'الإعدادات');

  // Dashboard
  String get currentBalance => _('Current balance', 'الرصيد الحالي');
  String get baseBalance => _('Base balance (Ghala)', 'الرصيد الأساسي (الغلة)');
  String get editBaseBalance => _('Edit base balance', 'تعديل الرصيد الأساسي');
  String get totalSales => _('Total sales', 'إجمالي المبيعات');
  String get totalExpenses => _('Purchases & expenses', 'المشتريات والمصروفات');
  String get netProfit => _('Net profit', 'صافي الربح');
  String get netLoss => _('Net loss', 'صافي الخسارة');
  String get expensesByCategory =>
      _('Expenses by category', 'المصروفات حسب الفئة');
  String get monthlyOverview => _('Last 6 months', 'آخر ٦ أشهر');
  String get recentTransactions => _('Recent transactions', 'آخر المعاملات');
  String get seeAll => _('See all', 'عرض الكل');
  String get noTransactionsYet => _(
    'No transactions yet.\nTap “Add” to record a sale or expense.',
    'لا توجد معاملات بعد.\nاضغط "إضافة" لتسجيل بيع أو مصروف.',
  );
  String get noExpensesInPeriod =>
      _('No expenses in this period.', 'لا توجد مصروفات في هذه الفترة.');
  String transactionsCount(int n) => _('$n transaction(s)', '$n معاملة');

  // Lists, filters, search
  String get search => _(
    'Search notes, category or amount',
    'ابحث في الملاحظات أو الفئة أو المبلغ',
  );
  String get all => _('All', 'الكل');
  String get noSales => _('No sales found.', 'لا توجد مبيعات.');
  String get noExpenses =>
      _('No purchases or expenses found.', 'لا توجد مشتريات أو مصروفات.');
  String totalFor(String label) => _('Total · $label', 'الإجمالي · $label');

  String periodLabel(PeriodKind k) => switch (k) {
    PeriodKind.all => _('All time', 'كل الوقت'),
    PeriodKind.today => _('Today', 'اليوم'),
    PeriodKind.week => _('This week', 'هذا الأسبوع'),
    PeriodKind.month => _('This month', 'هذا الشهر'),
    PeriodKind.year => _('This year', 'هذه السنة'),
    PeriodKind.custom => _('Custom…', 'مخصص…'),
  };

  // Form
  String get add => _('Add', 'إضافة');
  String get addSale => _('Add sale', 'إضافة بيع');
  String get addExpense => _('Add expense', 'إضافة مصروف');
  String get newTransaction => _('New transaction', 'معاملة جديدة');
  String get editTransaction => _('Edit transaction', 'تعديل المعاملة');
  String get sale => _('Sale', 'بيع');
  String get expense => _('Purchase / Expense', 'شراء / مصروف');
  String get category => _('Category', 'الفئة');
  String get amount => _('Amount', 'المبلغ');
  String get date => _('Date', 'التاريخ');
  String get notesOptional => _('Notes (optional)', 'ملاحظات (اختياري)');
  String get addTransaction => _('Add transaction', 'إضافة المعاملة');
  String get saveChanges => _('Save changes', 'حفظ التعديلات');
  String get invalidAmount => _(
    'Enter a valid amount (max 2 decimals)',
    'أدخل مبلغًا صحيحًا (رقمان عشريان كحد أقصى)',
  );
  String get amountPositive =>
      _('Amount must be greater than zero', 'يجب أن يكون المبلغ أكبر من صفر');

  // Actions & messages
  String get cancel => _('Cancel', 'إلغاء');
  String get save => _('Save', 'حفظ');
  String get delete => _('Delete', 'حذف');
  String get undo => _('Undo', 'تراجع');
  String get retry => _('Retry', 'إعادة المحاولة');
  String get saleSaved => _('Sale saved', 'تم حفظ البيع');
  String get expenseSaved => _('Expense saved', 'تم حفظ المصروف');
  String get transactionDeleted => _('Transaction deleted', 'تم حذف المعاملة');
  String couldNotSave(Object e) => _('Could not save: $e', 'تعذر الحفظ: $e');
  String couldNotOpenDb(Object e) =>
      _('Could not open the database:\n$e', 'تعذر فتح قاعدة البيانات:\n$e');
  String get startingCapital => _('Starting capital', 'رأس المال الابتدائي');
  String get baseBalanceHelp => _(
    'Sales are added to it, expenses deducted from it.',
    'تُضاف إليه المبيعات وتُخصم منه المصروفات.',
  );

  // Settings
  String get appearance => _('Appearance', 'المظهر');
  String get language => _('Language', 'اللغة');
  String get systemDefault => _('System default', 'حسب النظام');
  String get theme => _('Theme', 'السمة');
  String get light => _('Light', 'فاتح');
  String get dark => _('Dark', 'داكن');
  String get currency => _('Currency', 'العملة');
  String get soundAndFeel => _('Sound & feel', 'الصوت والاهتزاز');
  String get sounds => _('Sound effects', 'المؤثرات الصوتية');
  String get soundsHelp =>
      _('Play a sound when saving or deleting', 'تشغيل صوت عند الحفظ أو الحذف');
  String get vibration => _('Vibration', 'الاهتزاز');
  String get vibrationHelp =>
      _('Phones and tablets only', 'للهواتف والأجهزة اللوحية فقط');
  String get dataAndBackup => _('Data & backup', 'البيانات والنسخ الاحتياطي');
  String get exportCsv => _('Export to Excel (CSV)', 'تصدير إلى Excel (CSV)');
  String get exportCsvHelp => _(
    'Open your transactions in Excel or Google Sheets',
    'افتح معاملاتك في Excel أو Google Sheets',
  );
  String get backup => _('Create backup', 'إنشاء نسخة احتياطية');
  String get backupHelp =>
      _('Save all your data to a file', 'احفظ جميع بياناتك في ملف');
  String get restore => _('Restore from backup', 'الاستعادة من نسخة احتياطية');
  String get restoreHelp =>
      _('Replaces all current data', 'يستبدل جميع البيانات الحالية');
  String get restoreConfirmTitle =>
      _('Restore backup?', 'استعادة النسخة الاحتياطية؟');
  String restoreConfirmMessage(int n) => _(
    'The backup contains $n transaction(s). All current data will be replaced. This cannot be undone.',
    'تحتوي النسخة على $n معاملة. سيتم استبدال جميع البيانات الحالية ولا يمكن التراجع عن ذلك.',
  );
  String get restoreAction => _('Restore', 'استعادة');
  String get restored => _('Backup restored', 'تمت استعادة النسخة الاحتياطية');
  String savedTo(String path) => _('Saved to $path', 'تم الحفظ في $path');
  String get saved => _('Saved', 'تم الحفظ');
  String invalidBackup(Object e) => _(
    'This is not a valid backup file: $e',
    'هذا ليس ملف نسخة احتياطية صالحًا: $e',
  );
  String get eraseAll => _('Erase all data', 'مسح جميع البيانات');
  String get eraseAllHelp => _(
    'Delete every transaction and reset the balance',
    'حذف كل المعاملات وتصفير الرصيد',
  );
  String get eraseConfirmTitle => _('Erase all data?', 'مسح جميع البيانات؟');
  String get eraseConfirmMessage => _(
    'All transactions will be deleted and the base balance reset to 0. This cannot be undone. Consider creating a backup first.',
    'سيتم حذف جميع المعاملات وتصفير الرصيد الأساسي. لا يمكن التراجع عن ذلك. يُنصح بإنشاء نسخة احتياطية أولًا.',
  );
  String get erase => _('Erase', 'مسح');
  String get erased => _('All data erased', 'تم مسح جميع البيانات');
  String get about => _('About', 'حول التطبيق');
  String get version => _('Version', 'الإصدار');

  // CSV headers
  String get type => _('Type', 'النوع');
  String get notes => _('Notes', 'ملاحظات');

  String typeLabel(TransactionType t) =>
      t == TransactionType.sale ? sale : _('Expense', 'مصروف');

  String categoryLabel(TxCategory c) => switch (c) {
    TxCategory.sales => _('Sales', 'مبيعات'),
    TxCategory.workerSalaries => _('Worker Salaries', 'رواتب عمال'),
    TxCategory.salary => _('Salary', 'راتب'),
    TxCategory.electricity => _('Electricity', 'كهرباء'),
    TxCategory.internet => _('Internet', 'نت'),
    TxCategory.generalExpenses => _('General Expenses', 'مصاريف'),
    TxCategory.charity => _('Charity', 'صدقة'),
    TxCategory.purchases => _('Purchases', 'مشتريات'),
    TxCategory.shopRent => _('Shop Rent', 'أجار محل'),
    TxCategory.fuel => _('Fuel / Gasoline', 'بنزين'),
    TxCategory.other => _('Other', 'أخرى'),
  };
}
