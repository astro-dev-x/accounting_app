import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/settings_controller.dart';
import '../l10n/strings.dart';
import '../models/account_transaction.dart';
import '../models/category.dart';

// ----------------------------------------------------------------------------
// Responsive layout
// ----------------------------------------------------------------------------

/// Material 3 window size classes.
enum SizeClass { compact, medium, expanded }

SizeClass sizeClassFor(double width) => width < 600
    ? SizeClass.compact
    : width < 1024
    ? SizeClass.medium
    : SizeClass.expanded;

/// Centers [child] and caps its width so content doesn't stretch across wide
/// laptop screens.
class MaxWidth extends StatelessWidget {
  const MaxWidth({super.key, this.maxWidth = 1200, required this.child});

  final double maxWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

// ----------------------------------------------------------------------------
// Colors & formatting
// ----------------------------------------------------------------------------

/// Semantic colors for money in/out that work on light and dark themes.
class AppColors {
  AppColors._();

  static bool _dark(BuildContext c) =>
      Theme.of(c).brightness == Brightness.dark;

  static Color income(BuildContext context) =>
      _dark(context) ? const Color(0xFF81C784) : const Color(0xFF2E7D32);

  static Color expense(BuildContext context) =>
      _dark(context) ? const Color(0xFFE57373) : const Color(0xFFC62828);

  static Color forType(BuildContext context, TransactionType type) =>
      type == TransactionType.sale ? income(context) : expense(context);

  static Color forSigned(BuildContext context, int cents) =>
      cents < 0 ? expense(context) : income(context);
}

extension FormatContext on BuildContext {
  /// Formats cents with the selected currency and language.
  String money(int cents) =>
      SettingsScope.of(this).money(cents, arabic: S.of(this).isArabic);

  String shortDate(DateTime d) =>
      DateFormat.yMMMd(S.of(this).localeName).format(d);
}

// ----------------------------------------------------------------------------
// Widgets
// ----------------------------------------------------------------------------

/// Money text that counts smoothly to its new value whenever it changes.
class AnimatedMoney extends StatelessWidget {
  const AnimatedMoney(this.cents, {super.key, this.style});

  final int cents;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: cents.toDouble()),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) =>
          Text(context.money(value.round()), style: style, maxLines: 1),
    );
  }
}

class CategoryAvatar extends StatelessWidget {
  const CategoryAvatar(this.category, {super.key, this.size = 40});

  final TxCategory category;
  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = dark
        ? Color.lerp(category.color, Colors.white, 0.35)!
        : category.color;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: category.color.withValues(alpha: dark ? 0.25 : 0.12),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(category.icon, color: color, size: size * 0.55),
    );
  }
}

class TransactionTile extends StatelessWidget {
  const TransactionTile({super.key, required this.tx, this.onTap});

  final AccountTransaction tx;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final color = AppColors.forType(context, tx.type);
    final notes = tx.notes;
    final date = context.shortDate(tx.date);
    final text = Theme.of(context).textTheme;
    // Custom row instead of ListTile so very large amounts shrink to fit
    // narrow phones instead of overflowing.
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            CategoryAvatar(tx.category),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.categoryLabel(tx.category),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    notes == null || notes.isEmpty ? date : '$date · $notes',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerEnd,
                child: Text(
                  context.money(tx.isSale ? tx.amountCents : -tx.amountCents),
                  style: text.titleMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(4, 20, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 56, color: color.withValues(alpha: 0.6)),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: color),
          ),
        ],
      ),
    );
  }
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = true,
}) async {
  final s = S.of(context);
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final scheme = Theme.of(ctx).colorScheme;
      return AlertDialog(
        title: Text(title),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Text(message),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: scheme.error,
                    foregroundColor: scheme.onError,
                  )
                : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
  return result ?? false;
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
