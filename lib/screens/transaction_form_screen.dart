import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/accounting_store.dart';
import '../data/settings_controller.dart';
import '../l10n/strings.dart';
import '../models/account_transaction.dart';
import '../models/category.dart';
import '../services/app_feedback.dart';
import '../utils/money.dart';
import '../widgets/common.dart';
import '../widgets/transaction_actions.dart';

/// Opens the add/edit form: a centered dialog on wide screens (laptops,
/// tablets) and a full-screen page on phones.
Future<void> openTransactionForm(
  BuildContext context, {
  AccountTransaction? existing,
  TransactionType initialType = TransactionType.expense,
}) {
  final form = TransactionFormScreen(
    existing: existing,
    initialType: initialType,
  );
  final size = MediaQuery.sizeOf(context);
  if (size.width >= 700) {
    return showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: 560,
          height: math.min(720, size.height * 0.92),
          child: form,
        ),
      ),
    );
  }
  return Navigator.of(
    context,
  ).push<void>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => form));
}

class TransactionFormScreen extends StatefulWidget {
  const TransactionFormScreen({
    super.key,
    this.existing,
    this.initialType = TransactionType.expense,
  });

  final AccountTransaction? existing;
  final TransactionType initialType;

  @override
  State<TransactionFormScreen> createState() => _TransactionFormScreenState();
}

class _TransactionFormScreenState extends State<TransactionFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountCtrl;
  late final TextEditingController _notesCtrl;
  late TransactionType _type;
  late TxCategory _category;
  late DateTime _date;
  bool _busy = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _type = e?.type ?? widget.initialType;
    _category = e?.category ?? TxCategory.forType(_type).first;
    _date = e?.date ?? AccountTransaction.dateOnly(DateTime.now());
    _amountCtrl = TextEditingController(
      text: e == null ? '' : Money.toInput(e.amountCents),
    );
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _date = AccountTransaction.dateOnly(picked));
    }
  }

  String? _validateAmount(String? value) {
    final s = S.of(context);
    final cents = Money.parse(value ?? '');
    if (cents == null) return s.invalidAmount;
    if (cents <= 0) return s.amountPositive;
    return null;
  }

  Future<void> _save() async {
    if (_busy) return;
    final feedback = SettingsScope.feedbackOf(context);
    if (!_formKey.currentState!.validate()) {
      feedback.play(Sfx.error);
      return;
    }
    final store = StoreScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    final s = S.of(context);
    final notes = _notesCtrl.text.trim();
    final tx = AccountTransaction(
      id: widget.existing?.id,
      category: _category,
      amountCents: Money.parse(_amountCtrl.text)!,
      date: _date,
      notes: notes.isEmpty ? null : notes,
      createdAt: widget.existing?.createdAt,
    );

    setState(() => _busy = true);
    try {
      _isEdit
          ? await store.updateTransaction(tx)
          : await store.addTransaction(tx);
      feedback.play(tx.isSale ? Sfx.sale : Sfx.expense);
      if (!mounted) return;
      Navigator.pop(context);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(tx.isSale ? s.saleSaved : s.expenseSaved),
            duration: const Duration(seconds: 2),
          ),
        );
    } catch (e) {
      feedback.play(Sfx.error);
      if (!mounted) return;
      setState(() => _busy = false);
      showMessage(context, s.couldNotSave(e));
    }
  }

  Future<void> _delete() async {
    setState(() => _busy = true);
    final ok = await deleteWithUndo(context, widget.existing!);
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final color = AppColors.forType(context, _type);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): _save,
        const SingleActivator(LogicalKeyboardKey.enter, control: true): _save,
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isEdit ? s.editTransaction : s.newTransaction),
          actions: [
            if (_isEdit)
              IconButton(
                tooltip: s.delete,
                icon: const Icon(Icons.delete_outline),
                onPressed: _busy ? null : _delete,
              ),
          ],
        ),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: MaxWidth(
              maxWidth: 640,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  SegmentedButton<TransactionType>(
                    segments: [
                      ButtonSegment(
                        value: TransactionType.sale,
                        icon: const Icon(Icons.trending_up),
                        label: Text(s.sale),
                      ),
                      ButtonSegment(
                        value: TransactionType.expense,
                        icon: const Icon(Icons.trending_down),
                        label: Text(s.expense),
                      ),
                    ],
                    selected: {_type},
                    onSelectionChanged: (sel) {
                      SettingsScope.feedbackOf(context).tap();
                      setState(() {
                        _type = sel.first;
                        _category = TxCategory.forType(_type).first;
                      });
                    },
                  ),
                  const SizedBox(height: 20),
                  // Category as tappable chips: quicker than a dropdown.
                  Text(
                    s.category,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: Wrap(
                      key: ValueKey(_type),
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final c in TxCategory.forType(_type))
                          ChoiceChip(
                            avatar: Icon(c.icon, size: 18),
                            label: Text(s.categoryLabel(c)),
                            selected: _category == c,
                            showCheckmark: false,
                            onSelected: (_) {
                              SettingsScope.feedbackOf(context).tap();
                              setState(() => _category = c);
                            },
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _amountCtrl,
                    autofocus: !_isEdit,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(Money.inputChars),
                    ],
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(color: color, fontWeight: FontWeight.bold),
                    decoration: InputDecoration(
                      labelText: s.amount,
                      prefixIcon: Icon(
                        _type == TransactionType.sale
                            ? Icons.add_circle_outline
                            : Icons.remove_circle_outline,
                        color: color,
                      ),
                    ),
                    validator: _validateAmount,
                    onFieldSubmitted: (_) => _save(),
                  ),
                  const SizedBox(height: 16),
                  InkWell(
                    onTap: _pickDate,
                    borderRadius: BorderRadius.circular(12),
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: s.date,
                        prefixIcon: const Icon(Icons.calendar_today_outlined),
                      ),
                      child: Text(context.shortDate(_date)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _notesCtrl,
                    maxLines: 3,
                    maxLength: 500,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: s.notesOptional,
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: _busy ? null : _save,
                    icon: _busy
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.check),
                    label: Text(_isEdit ? s.saveChanges : s.addTransaction),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(54),
                      backgroundColor: color,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
