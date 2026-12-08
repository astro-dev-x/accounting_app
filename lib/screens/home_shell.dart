import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/accounting_store.dart';
import '../data/settings_controller.dart';
import '../l10n/strings.dart';
import '../models/category.dart';
import '../widgets/common.dart';
import 'dashboard_screen.dart';
import 'settings_screen.dart';
import 'transaction_form_screen.dart';
import 'transactions_screen.dart';

/// Adaptive shell: bottom navigation bar on phones, a side navigation rail on
/// tablets and laptops (labels expand on wide screens).
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const _dashboard = 0, _sales = 1, _expenses = 2, _settings = 3;
  int _index = _dashboard;

  void _select(int i) {
    if (i == _index) return;
    SettingsScope.feedbackOf(context).tap();
    setState(() => _index = i);
  }

  void _add() => openTransactionForm(
    context,
    initialType: _index == _sales
        ? TransactionType.sale
        : TransactionType.expense,
  );

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final store = StoreScope.of(context);
    final screen = MediaQuery.sizeOf(context);
    final width = screen.width;
    // Side rail on tablets/laptops; bottom bar on phones (incl. landscape,
    // where the rail would not fit vertically).
    final useRail =
        sizeClassFor(width) != SizeClass.compact && screen.height >= 520;
    final showAdd =
        !store.isLoading && store.error == null && _index != _settings;
    final titles = [s.dashboard, s.sales, s.purchasesAndExpenses, s.settings];
    final addLabel = _index == _sales
        ? s.addSale
        : _index == _expenses
        ? s.addExpense
        : s.add;

    final destinations = [
      (Icons.dashboard_outlined, Icons.dashboard, s.dashboard),
      (Icons.point_of_sale_outlined, Icons.point_of_sale, s.sales),
      (Icons.shopping_cart_outlined, Icons.shopping_cart, s.expenses),
      (Icons.settings_outlined, Icons.settings, s.settings),
    ];

    final Widget content;
    if (store.isLoading) {
      content = const Center(child: CircularProgressIndicator());
    } else if (store.error != null) {
      content = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48),
              const SizedBox(height: 12),
              Text(s.couldNotOpenDb(store.error!), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(onPressed: store.load, child: Text(s.retry)),
            ],
          ),
        ),
      );
    } else {
      content = _FadeIndexedStack(
        index: _index,
        children: [
          DashboardScreen(onSeeAll: () => _select(_expenses)),
          const TransactionsScreen(type: TransactionType.sale),
          const TransactionsScreen(type: TransactionType.expense),
          const SettingsScreen(),
        ],
      );
    }

    final extendedRail = width >= 1200;

    return CallbackShortcuts(
      bindings: {
        // Ctrl+N: new transaction (handy on laptops).
        const SingleActivator(LogicalKeyboardKey.keyN, control: true): () {
          if (showAdd) _add();
        },
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: AppBar(title: Text(titles[_index]), centerTitle: !useRail),
          body: useRail
              ? Row(
                  children: [
                    NavigationRail(
                      extended: extendedRail,
                      minExtendedWidth: 220,
                      labelType: extendedRail
                          ? NavigationRailLabelType.none
                          : NavigationRailLabelType.all,
                      groupAlignment: -0.85,
                      leading: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: AnimatedOpacity(
                          opacity: showAdd ? 1 : 0,
                          duration: const Duration(milliseconds: 200),
                          child: extendedRail
                              ? FloatingActionButton.extended(
                                  heroTag: 'rail-add',
                                  elevation: 0,
                                  onPressed: showAdd ? _add : null,
                                  icon: const Icon(Icons.add),
                                  label: Text(addLabel),
                                )
                              : FloatingActionButton(
                                  heroTag: 'rail-add',
                                  elevation: 0,
                                  tooltip: addLabel,
                                  onPressed: showAdd ? _add : null,
                                  child: const Icon(Icons.add),
                                ),
                        ),
                      ),
                      selectedIndex: _index,
                      onDestinationSelected: _select,
                      destinations: [
                        for (final (icon, selected, label) in destinations)
                          NavigationRailDestination(
                            icon: Icon(icon),
                            selectedIcon: Icon(selected),
                            label: Text(label),
                          ),
                      ],
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(child: content),
                  ],
                )
              : content,
          floatingActionButton: useRail || !showAdd
              ? null
              : FloatingActionButton.extended(
                  onPressed: _add,
                  icon: const Icon(Icons.add),
                  label: Text(addLabel),
                ),
          bottomNavigationBar: useRail
              ? null
              : NavigationBar(
                  selectedIndex: _index,
                  onDestinationSelected: _select,
                  destinations: [
                    for (final (icon, selected, label) in destinations)
                      NavigationDestination(
                        icon: Icon(icon),
                        selectedIcon: Icon(selected),
                        label: label,
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Like [IndexedStack] (keeps each tab's state, e.g. filters), but fades the
/// newly selected tab in.
class _FadeIndexedStack extends StatefulWidget {
  const _FadeIndexedStack({required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  State<_FadeIndexedStack> createState() => _FadeIndexedStackState();
}

class _FadeIndexedStackState extends State<_FadeIndexedStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    value: 1,
  );

  @override
  void didUpdateWidget(_FadeIndexedStack old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: CurvedAnimation(parent: _controller, curve: Curves.easeOut),
      child: IndexedStack(index: widget.index, children: widget.children),
    );
  }
}
