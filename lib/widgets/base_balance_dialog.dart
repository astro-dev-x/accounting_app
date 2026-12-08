import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/accounting_store.dart';
import '../l10n/strings.dart';
import '../utils/money.dart';
import 'common.dart';

/// Asks for a new starting base balance (ghala) and saves it.
Future<void> editBaseBalance(BuildContext context) async {
  final store = StoreScope.read(context);
  final s = S.of(context);
  final cents = await showDialog<int>(
    context: context,
    builder: (_) =>
        _BaseBalanceDialog(initialCents: store.summary.baseBalanceCents),
  );
  if (cents == null) return;
  try {
    await store.setBaseBalance(cents);
  } catch (e) {
    if (context.mounted) showMessage(context, s.couldNotSave(e));
  }
}

class _BaseBalanceDialog extends StatefulWidget {
  const _BaseBalanceDialog({required this.initialCents});

  final int initialCents;

  @override
  State<_BaseBalanceDialog> createState() => _BaseBalanceDialogState();
}

class _BaseBalanceDialogState extends State<_BaseBalanceDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller = TextEditingController(
    text: Money.toInput(widget.initialCents),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, Money.parse(_controller.text));
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return AlertDialog(
      icon: const Icon(Icons.account_balance_wallet_outlined),
      title: Text(s.baseBalance),
      content: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 280, maxWidth: 420),
        child: Form(
          key: _formKey,
          child: TextFormField(
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
            inputFormatters: [
              FilteringTextInputFormatter.allow(
                RegExp('-|${Money.inputChars.pattern}'),
              ),
            ],
            decoration: InputDecoration(
              labelText: s.startingCapital,
              helperText: s.baseBalanceHelp,
              helperMaxLines: 2,
            ),
            validator: (v) =>
                Money.parse(v ?? '') == null ? s.invalidAmount : null,
            onFieldSubmitted: (_) => _submit(),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.cancel),
        ),
        FilledButton(onPressed: _submit, child: Text(s.save)),
      ],
    );
  }
}
