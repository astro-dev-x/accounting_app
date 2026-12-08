import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/strings.dart';
import '../models/account_transaction.dart';
import '../models/category.dart';
import 'common.dart';

/// Grouped bars: sales vs. purchases/expenses for each of the last [months].
class MonthlyBarChart extends StatelessWidget {
  const MonthlyBarChart({
    super.key,
    required this.transactions,
    this.months = 6,
  });

  final List<AccountTransaction> transactions;
  final int months;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final income = AppColors.income(context);
    final expense = AppColors.expense(context);

    final now = DateTime.now();
    var monthList = [
      for (var i = months - 1; i >= 0; i--) DateTime(now.year, now.month - i),
    ];
    // Arabic reads right-to-left, so the newest month goes on the left.
    if (s.isArabic) monthList = monthList.reversed.toList();
    final index = {
      for (var i = 0; i < monthList.length; i++)
        monthList[i].year * 12 + monthList[i].month: i,
    };
    final sales = List.filled(months, 0);
    final expenses = List.filled(months, 0);
    for (final t in transactions) {
      final i = index[t.date.year * 12 + t.date.month];
      if (i == null) continue;
      if (t.isSale) {
        sales[i] += t.amountCents;
      } else {
        expenses[i] += t.amountCents;
      }
    }
    final maxCents = [...sales, ...expenses].fold<int>(0, math.max);
    final maxY = maxCents == 0 ? 100.0 : maxCents / 100 * 1.15;
    final compact = NumberFormat.compact(locale: 'en');
    final small = theme.textTheme.labelSmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final monthFmt = DateFormat.MMM(s.localeName);

    BarChartRodData rod(int cents, Color color) => BarChartRodData(
      toY: cents / 100,
      color: color,
      width: 12,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
      backDrawRodData: BackgroundBarChartRodData(show: false),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 16,
          children: [
            _LegendDot(color: income, label: s.sales),
            _LegendDot(color: expense, label: s.expenses),
          ],
        ),
        const SizedBox(height: 16),
        AspectRatio(
          aspectRatio: 1.9,
          child: BarChart(
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeOutCubic,
            BarChartData(
              maxY: maxY,
              alignment: BarChartAlignment.spaceAround,
              borderData: FlBorderData(show: false),
              gridData: FlGridData(
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) =>
                    FlLine(color: scheme.outlineVariant, strokeWidth: 0.8),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 42,
                    getTitlesWidget: (v, meta) => SideTitleWidget(
                      meta: meta,
                      child: Text(compact.format(v), style: small),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    getTitlesWidget: (v, meta) => SideTitleWidget(
                      meta: meta,
                      child: Text(
                        monthFmt.format(monthList[v.toInt()]),
                        style: small,
                      ),
                    ),
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => scheme.inverseSurface,
                  getTooltipItem: (group, gi, rod, ri) => BarTooltipItem(
                    '${ri == 0 ? s.sales : s.expenses}\n'
                    '${context.money((rod.toY * 100).round())}',
                    TextStyle(
                      color: scheme.onInverseSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < months; i++)
                  BarChartGroupData(
                    x: i,
                    barsSpace: 4,
                    barRods: [rod(sales[i], income), rod(expenses[i], expense)],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Donut chart of spending per expense category, with a legend.
class ExpensePieChart extends StatefulWidget {
  const ExpensePieChart({super.key, required this.breakdown});

  /// Cents per category; categories with 0 are ignored.
  final Map<TxCategory, int> breakdown;

  @override
  State<ExpensePieChart> createState() => _ExpensePieChartState();
}

class _ExpensePieChartState extends State<ExpensePieChart> {
  int _touched = -1;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final entries = widget.breakdown.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = entries.fold<int>(0, (sum, e) => sum + e.value);
    if (entries.isEmpty) {
      return EmptyState(
        icon: Icons.pie_chart_outline,
        message: s.noExpensesInPeriod,
      );
    }
    final touched = _touched >= 0 && _touched < entries.length
        ? entries[_touched]
        : null;

    final chart = SizedBox.square(
      dimension: 190,
      child: Stack(
        alignment: Alignment.center,
        children: [
          PieChart(
            duration: const Duration(milliseconds: 400),
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 58,
              pieTouchData: PieTouchData(
                touchCallback: (event, response) {
                  final i = event.isInterestedForInteractions
                      ? response?.touchedSection?.touchedSectionIndex ?? -1
                      : -1;
                  if (i != _touched) setState(() => _touched = i);
                },
              ),
              sections: [
                for (var i = 0; i < entries.length; i++)
                  PieChartSectionData(
                    value: entries[i].value.toDouble(),
                    color: entries[i].key.color,
                    radius: i == _touched ? 30 : 24,
                    showTitle: false,
                  ),
              ],
            ),
          ),
          SizedBox(
            width: 100,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  touched == null ? s.all : s.categoryLabel(touched.key),
                  style: theme.textTheme.labelMedium,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                ),
                FittedBox(
                  child: Text(
                    context.money(touched?.value ?? total),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final legend = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < entries.length; i++)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => setState(() => _touched = _touched == i ? -1 : i),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              child: Row(
                children: [
                  CategoryAvatar(entries[i].key, size: 28),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 3,
                    child: Text(
                      s.categoryLabel(entries[i].key),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: i == _touched
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ),
                  Text(
                    '${(entries[i].value * 100 / total).round()}%',
                    style: theme.textTheme.labelMedium,
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    flex: 2,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text(
                        context.money(entries[i].value),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );

    return LayoutBuilder(
      builder: (context, c) => c.maxWidth >= 460
          ? Row(
              children: [
                chart,
                const SizedBox(width: 20),
                Expanded(child: legend),
              ],
            )
          : Column(children: [chart, const SizedBox(height: 16), legend]),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.labelMedium),
      ],
    );
  }
}
