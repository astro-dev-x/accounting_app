import 'package:flutter/material.dart';

import '../data/accounting_store.dart';
import '../data/settings_controller.dart';
import '../l10n/strings.dart';
import '../models/account_transaction.dart';
import '../services/app_feedback.dart';

/// Deletes [tx] and shows a snackbar with an Undo button that puts it back.
/// Returns true if the delete succeeded.
Future<bool> deleteWithUndo(BuildContext context, AccountTransaction tx) async {
  // Grab everything from context up-front: the caller may be closed (e.g. the
  // edit form pops) before the user taps Undo.
  final store = StoreScope.read(context);
  final feedback = SettingsScope.feedbackOf(context);
  final messenger = ScaffoldMessenger.of(context);
  final s = S.of(context);

  try {
    await store.deleteTransaction(tx.id!);
  } catch (e) {
    feedback.play(Sfx.error);
    messenger.showSnackBar(SnackBar(content: Text(s.couldNotSave(e))));
    return false;
  }

  feedback.play(Sfx.delete);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(s.transactionDeleted),
        duration: const Duration(seconds: 6),
        persist: false,
        action: SnackBarAction(
          label: s.undo,
          onPressed: () async {
            try {
              await store.restoreTransaction(tx);
              feedback.play(Sfx.undo);
            } catch (e) {
              feedback.play(Sfx.error);
              messenger.showSnackBar(
                SnackBar(content: Text(s.couldNotSave(e))),
              );
            }
          },
        ),
      ),
    );
  return true;
}
