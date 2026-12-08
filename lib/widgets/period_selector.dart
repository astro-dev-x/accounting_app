import 'package:flutter/material.dart';

import '../data/settings_controller.dart';
import '../l10n/strings.dart';
import '../models/period.dart';
import 'common.dart';

/// Horizontal chips: All time / Today / This week / This month / This year /
/// Custom range.
class PeriodSelector extends StatelessWidget {
  const PeriodSelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final Period value;
  final ValueChanged<Period> onChanged;

  Future<void> _pickCustom(BuildContext context) async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange:
          value.customRange ??
          DateTimeRange(start: DateTime(now.year, now.month), end: now),
    );
    if (range != null) {
      onChanged(Period(PeriodKind.custom, customRange: range));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final feedback = SettingsScope.feedbackOf(context);

    String label(PeriodKind k) {
      final r = value.customRange;
      if (k == PeriodKind.custom &&
          value.kind == PeriodKind.custom &&
          r != null) {
        return '${context.shortDate(r.start)} – ${context.shortDate(r.end)}';
      }
      return s.periodLabel(k);
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final k in PeriodKind.values)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: ChoiceChip(
                avatar: k == PeriodKind.custom
                    ? const Icon(Icons.date_range, size: 18)
                    : null,
                label: Text(label(k)),
                selected: value.kind == k,
                showCheckmark: false,
                onSelected: (_) {
                  feedback.tap();
                  if (k == PeriodKind.custom) {
                    _pickCustom(context);
                  } else {
                    onChanged(Period(k));
                  }
                },
              ),
            ),
        ],
      ),
    );
  }
}
