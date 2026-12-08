import 'package:flutter/material.dart';

import '../data/accounting_store.dart';
import '../l10n/strings.dart';
import '../models/account_transaction.dart';
import '../models/category.dart';
import '../models/financial_summary.dart';
import '../models/period.dart';
import '../widgets/base_balance_dialog.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import '../widgets/period_selector.dart';
import 'transaction_form_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.onSeeAll});

  /// Switches to the full transaction lists.
  final VoidCallback onSeeAll;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Period _period = Period.allTime;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final s = S.of(context);
    final firstDay = MaterialLocalizations.of(context).firstDayOfWeekIndex;

    // Figures for the selected period (the balance is always all-time).
    var sales = 0;
    var expenses = 0;
    final breakdown = <TxCategory, int>{};
    for (final t in store.transactions) {
      if (!_period.contains(t.date, firstDayOfWeek: firstDay)) continue;
      if (t.isSale) {
        sales += t.amountCents;
      } else {
        expenses += t.amountCents;
        breakdown.update(
          t.category,
          (v) => v + t.amountCents,
          ifAbsent: () => t.amountCents,
        );
      }
    }
    final recent = store.transactions.take(6).toList();

    return RefreshIndicator(
      onRefresh: store.load,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = sizeClassFor(constraints.maxWidth);
          final pad = size == SizeClass.compact ? 12.0 : 24.0;

          final balance = _BalanceCard(summary: store.summary);
          final stats = _StatsGrid(
            sales: sales,
            expenses: expenses,
            threeColumns: size != SizeClass.compact,
          );
          final bar = _ChartCard(
            title: s.monthlyOverview,
            child: MonthlyBarChart(transactions: store.transactions),
          );
          final pie = _ChartCard(
            title: s.expensesByCategory,
            child: ExpensePieChart(breakdown: breakdown),
          );
          final recentCard = _RecentCard(
            transactions: recent,
            onSeeAll: widget.onSeeAll,
          );

          final List<Widget> sections = size == SizeClass.expanded
              ? [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: Column(
                          children: [
                            _FadeSlideIn(index: 0, child: balance),
                            _FadeSlideIn(index: 1, child: stats),
                            _FadeSlideIn(index: 2, child: bar),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        flex: 2,
                        child: Column(
                          children: [
                            _FadeSlideIn(index: 1, child: pie),
                            _FadeSlideIn(index: 2, child: recentCard),
                          ],
                        ),
                      ),
                    ],
                  ),
                ]
              : [
                  for (final (i, w) in [
                    balance,
                    stats,
                    bar,
                    pie,
                    recentCard,
                  ].indexed)
                    _FadeSlideIn(index: i, child: w),
                ];

          return ListView(
            padding: EdgeInsets.fromLTRB(pad, pad, pad, 96),
            children: [
              MaxWidth(
                maxWidth: 1400,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PeriodSelector(
                      value: _period,
                      onChanged: (p) => setState(() => _period = p),
                    ),
                    const SizedBox(height: 12),
                    ...sections,
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Fades and slides a dashboard section in, staggered by [index].
class _FadeSlideIn extends StatelessWidget {
  const _FadeSlideIn({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 350 + index * 90),
        curve: Curves.easeOutCubic,
        builder: (context, t, child) => Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 24),
            child: child,
          ),
        ),
        child: child,
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.summary});

  final FinancialSummary summary;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final fg = scheme.onPrimary;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            scheme.primary,
            Color.lerp(scheme.primary, scheme.tertiary, 0.7)!,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 22, 16, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.savings_outlined, color: fg.withValues(alpha: 0.9)),
                const SizedBox(width: 8),
                Text(
                  s.currentBalance,
                  style: text.titleSmall?.copyWith(
                    color: fg.withValues(alpha: 0.9),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: AnimatedMoney(
                summary.currentBalanceCents,
                style: text.displaySmall?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 4, 4, 4),
              decoration: BoxDecoration(
                color: fg.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.account_balance_wallet_outlined,
                    color: fg,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${s.baseBalance}: ${context.money(summary.baseBalanceCents)}',
                      style: text.bodyMedium?.copyWith(color: fg),
                    ),
                  ),
                  IconButton(
                    tooltip: s.editBaseBalance,
                    onPressed: () => editBaseBalance(context),
                    icon: Icon(Icons.edit_outlined, color: fg),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({
    required this.sales,
    required this.expenses,
    required this.threeColumns,
  });

  final int sales;
  final int expenses;
  final bool threeColumns;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final profit = sales - expenses;
    final salesCard = _StatCard(
      label: s.totalSales,
      cents: sales,
      icon: Icons.trending_up,
      color: AppColors.income(context),
    );
    final expensesCard = _StatCard(
      label: s.totalExpenses,
      cents: expenses,
      icon: Icons.trending_down,
      color: AppColors.expense(context),
    );
    final profitCard = _StatCard(
      label: profit < 0 ? s.netLoss : s.netProfit,
      cents: profit,
      icon: profit < 0 ? Icons.south_east : Icons.north_east,
      color: AppColors.forSigned(context, profit),
    );
    const gap = SizedBox(width: 12, height: 12);
    if (threeColumns) {
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: salesCard),
            gap,
            Expanded(child: expensesCard),
            gap,
            Expanded(child: profitCard),
          ],
        ),
      );
    }
    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: salesCard),
              gap,
              Expanded(child: expensesCard),
            ],
          ),
        ),
        gap,
        profitCard,
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.cents,
    required this.icon,
    required this.color,
  });

  final String label;
  final int cents;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: color, size: 18),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    style: text.labelLarge,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: AnimatedMoney(
                cents,
                style: text.headlineSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [SectionHeader(title), child],
        ),
      ),
    );
  }
}

class _RecentCard extends StatelessWidget {
  const _RecentCard({required this.transactions, required this.onSeeAll});

  final List<AccountTransaction> transactions;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SectionHeader(
              s.recentTransactions,
              trailing: transactions.isEmpty
                  ? null
                  : TextButton(onPressed: onSeeAll, child: Text(s.seeAll)),
            ),
          ),
          if (transactions.isEmpty)
            EmptyState(
              icon: Icons.receipt_long_outlined,
              message: s.noTransactionsYet,
            )
          else
            for (final tx in transactions)
              TransactionTile(
                tx: tx,
                onTap: () => openTransactionForm(context, existing: tx),
              ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
