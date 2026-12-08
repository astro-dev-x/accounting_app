import 'package:flutter/material.dart';

enum PeriodKind { all, today, week, month, year, custom }

/// A date filter such as "This month" or a custom range.
class Period {
  const Period(this.kind, {this.customRange});

  static const allTime = Period(PeriodKind.all);

  final PeriodKind kind;

  /// Used only when [kind] is [PeriodKind.custom]. Both ends are inclusive.
  final DateTimeRange? customRange;

  /// Returns `[start, end)` for this period, or nulls for "all time".
  /// [firstDayOfWeek] uses [MaterialLocalizations.firstDayOfWeekIndex]
  /// numbering (0 = Sunday, 6 = Saturday).
  (DateTime?, DateTime?) bounds(DateTime now, {int firstDayOfWeek = 1}) {
    final today = DateTime(now.year, now.month, now.day);
    switch (kind) {
      case PeriodKind.all:
        return (null, null);
      case PeriodKind.today:
        return (today, today.add(const Duration(days: 1)));
      case PeriodKind.week:
        final weekday = now.weekday % 7; // 0 = Sunday
        final back = (weekday - firstDayOfWeek + 7) % 7;
        final start = DateTime(today.year, today.month, today.day - back);
        return (start, DateTime(start.year, start.month, start.day + 7));
      case PeriodKind.month:
        return (
          DateTime(now.year, now.month),
          DateTime(now.year, now.month + 1),
        );
      case PeriodKind.year:
        return (DateTime(now.year), DateTime(now.year + 1));
      case PeriodKind.custom:
        final r = customRange;
        if (r == null) return (null, null);
        final end = r.end;
        return (
          DateTime(r.start.year, r.start.month, r.start.day),
          DateTime(end.year, end.month, end.day + 1),
        );
    }
  }

  bool contains(DateTime date, {DateTime? now, int firstDayOfWeek = 1}) {
    final (start, end) = bounds(
      now ?? DateTime.now(),
      firstDayOfWeek: firstDayOfWeek,
    );
    if (start != null && date.isBefore(start)) return false;
    if (end != null && !date.isBefore(end)) return false;
    return true;
  }
}
