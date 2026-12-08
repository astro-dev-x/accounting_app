/// Aggregated figures shown on the dashboard. All values are in cents.
class FinancialSummary {
  const FinancialSummary({
    required this.baseBalanceCents,
    required this.totalSalesCents,
    required this.totalExpensesCents,
  });

  static const empty = FinancialSummary(
    baseBalanceCents: 0,
    totalSalesCents: 0,
    totalExpensesCents: 0,
  );

  /// Starting capital (ghala).
  final int baseBalanceCents;
  final int totalSalesCents;
  final int totalExpensesCents;

  /// Sales minus purchases/expenses. Negative means a loss.
  int get netProfitCents => totalSalesCents - totalExpensesCents;

  /// Base balance after all sales are added and expenses deducted.
  int get currentBalanceCents => baseBalanceCents + netProfitCents;
}
