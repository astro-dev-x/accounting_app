import 'package:flutter/material.dart';

import '../data/accounting_store.dart';
import '../data/settings_controller.dart';
import '../l10n/strings.dart';
import '../models/account_transaction.dart';
import '../models/category.dart';
import '../models/period.dart';
import '../utils/money.dart';
import '../widgets/common.dart';
import '../widgets/period_selector.dart';
import '../widgets/transaction_actions.dart';
import 'transaction_form_screen.dart';

/// Lists either sales or purchases/expenses with search, date and category
/// filters and a running total. Swipe to delete (with Undo), tap to edit.
class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key, required this.type});

  final TransactionType type;

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  final _search = TextEditingController();
  TxCategory? _category;
  Period _period = Period.allTime;
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(AccountTransaction t, S s) {
    if (_query.isEmpty) return true;
    final q = _query;
    return (t.notes ?? '').toLowerCase().contains(q) ||
        s.categoryLabel(t.category).toLowerCase().contains(q) ||
        Money.toInput(t.amountCents).contains(q) ||
        Money.format(t.amountCents).contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final s = S.of(context);
    final feedback = SettingsScope.feedbackOf(context);
    final firstDay = MaterialLocalizations.of(context).firstDayOfWeekIndex;
    final isSales = widget.type == TransactionType.sale;
    final categories = TxCategory.forType(widget.type);
    final color = AppColors.forType(context, widget.type);

    final items = store
        .byType(widget.type)
        .where(
          (t) =>
              (_category == null || t.category == _category) &&
              _period.contains(t.date, firstDayOfWeek: firstDay) &&
              _matches(t, s),
        )
        .toList();
    final total = items.fold<int>(0, (sum, t) => sum + t.amountCents);
    final compact =
        sizeClassFor(MediaQuery.sizeOf(context).width) == SizeClass.compact;
    final hPad = compact ? 12.0 : 24.0;

    final header = Padding(
      padding: EdgeInsets.fromLTRB(hPad, hPad, hPad, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SearchBar(
            controller: _search,
            hintText: s.search,
            elevation: const WidgetStatePropertyAll(0),
            leading: const Icon(Icons.search),
            trailing: [
              if (_query.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() {
                    _search.clear();
                    _query = '';
                  }),
                ),
            ],
            onChanged: (v) => setState(
              () => _query = Money.normalizeDigits(v).trim().toLowerCase(),
            ),
          ),
          const SizedBox(height: 12),
          PeriodSelector(
            value: _period,
            onChanged: (p) => setState(() => _period = p),
          ),
          if (categories.length > 1) ...[
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _chip(s.all, null, null, feedback.tap),
                  for (final c in categories)
                    _chip(s.categoryLabel(c), c.icon, c, feedback.tap),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            color: color.withValues(alpha: 0.08),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(
                    isSales ? Icons.trending_up : Icons.trending_down,
                    color: color,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _category == null
                              ? (isSales ? s.totalSales : s.totalExpenses)
                              : s.totalFor(s.categoryLabel(_category!)),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        Text(
                          s.transactionsCount(items.length),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerEnd,
                      child: AnimatedMoney(
                        total,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: color,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );

    return MaxWidth(
      maxWidth: 960,
      child: RefreshIndicator(
        onRefresh: store.load,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: header),
            if (items.isEmpty)
              SliverToBoxAdapter(
                child: EmptyState(
                  icon: isSales
                      ? Icons.point_of_sale
                      : Icons.shopping_cart_outlined,
                  message: isSales ? s.noSales : s.noExpenses,
                ),
              )
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(hPad - 8, 4, hPad - 8, 96),
                sliver: SliverList.builder(
                  itemCount: items.length,
                  itemBuilder: (context, i) {
                    final tx = items[i];
                    return Dismissible(
                      key: ValueKey(tx.id),
                      direction: DismissDirection.endToStart,
                      confirmDismiss: (_) => deleteWithUndo(context, tx),
                      background: Container(
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.errorContainer,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        alignment: AlignmentDirectional.centerEnd,
                        padding: const EdgeInsetsDirectional.only(end: 24),
                        child: Icon(
                          Icons.delete_outline,
                          color: Theme.of(context).colorScheme.onErrorContainer,
                        ),
                      ),
                      child: TransactionTile(
                        tx: tx,
                        onTap: () => openTransactionForm(context, existing: tx),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _chip(
    String label,
    IconData? icon,
    TxCategory? value,
    VoidCallback tap,
  ) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: FilterChip(
        avatar: icon == null ? null : Icon(icon, size: 18),
        label: Text(label),
        selected: _category == value,
        showCheckmark: false,
        onSelected: (_) {
          tap();
          setState(() => _category = value);
        },
      ),
    );
  }
}
