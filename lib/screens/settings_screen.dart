import 'package:flutter/material.dart';

import '../data/accounting_store.dart';
import '../data/settings_controller.dart';
import '../l10n/strings.dart';
import '../services/app_feedback.dart';
import '../services/backup_service.dart';
import '../widgets/base_balance_dialog.dart';
import '../widgets/common.dart';

const String appVersion = '2.1.0';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _busy = false;

  /// Runs a file operation with a busy indicator, reporting errors.
  Future<void> _guard(Future<void> Function() action) async {
    if (_busy) return;
    final s = S.of(context);
    final feedback = SettingsScope.feedbackOf(context);
    setState(() => _busy = true);
    try {
      await action();
    } on FormatException catch (e) {
      feedback.play(Sfx.error);
      if (mounted) showMessage(context, s.invalidBackup(e.message));
    } catch (e) {
      feedback.play(Sfx.error);
      if (mounted) showMessage(context, s.couldNotSave(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _reportSaved(Uri? uri) {
    if (uri == null || !mounted) return; // cancelled
    final s = S.of(context);
    showMessage(
      context,
      uri.scheme == 'file' ? s.savedTo(uri.toFilePath()) : s.saved,
    );
  }

  Future<void> _exportCsv() => _guard(() async {
    final s = S.of(context);
    final csv = BackupService.buildCsv(
      StoreScope.read(context).transactions,
      s,
    );
    final uri = await BackupService.saveText(
      fileName: 'accounting_${BackupService.timestamp()}.csv',
      text: csv,
      mimeType: 'text/csv',
      dialogTitle: s.exportCsv,
    );
    _reportSaved(uri);
  });

  Future<void> _backup() => _guard(() async {
    final s = S.of(context);
    final store = StoreScope.read(context);
    final json = BackupService.buildBackupJson(
      baseBalanceCents: store.summary.baseBalanceCents,
      transactions: store.transactions,
    );
    final uri = await BackupService.saveText(
      fileName: 'accounting_backup_${BackupService.timestamp()}.json',
      text: json,
      mimeType: 'application/json',
      dialogTitle: s.backup,
    );
    _reportSaved(uri);
  });

  Future<void> _restore() => _guard(() async {
    final s = S.of(context);
    final store = StoreScope.read(context);
    final feedback = SettingsScope.feedbackOf(context);
    final text = await BackupService.pickBackupText(dialogTitle: s.restore);
    if (text == null || !mounted) return;
    final data = BackupService.parseBackupJson(text); // validates everything
    final ok = await confirmDialog(
      context,
      title: s.restoreConfirmTitle,
      message: s.restoreConfirmMessage(data.transactions.length),
      confirmLabel: s.restoreAction,
    );
    if (!ok) return;
    await store.replaceAllData(
      baseBalanceCents: data.baseBalanceCents,
      transactions: data.transactions,
    );
    feedback.play(Sfx.undo);
    if (mounted) showMessage(context, s.restored);
  });

  Future<void> _eraseAll() => _guard(() async {
    final s = S.of(context);
    final store = StoreScope.read(context);
    final feedback = SettingsScope.feedbackOf(context);
    final ok = await confirmDialog(
      context,
      title: s.eraseConfirmTitle,
      message: s.eraseConfirmMessage,
      confirmLabel: s.erase,
    );
    if (!ok) return;
    await store.resetAll();
    feedback.play(Sfx.delete);
    if (mounted) showMessage(context, s.erased);
  });

  String _currencyLabel(Currency c, S s) => c.code.isEmpty
      ? '—'
      : '${c.code} · ${s.isArabic ? c.arSymbol : c.enSymbol}';

  Future<void> _pickCurrency(SettingsController settings) async {
    final s = S.of(context);
    final picked = await showDialog<Currency>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(s.currency),
        children: [
          for (final c in Currency.all)
            ListTile(
              title: Text(_currencyLabel(c, s)),
              trailing: c == settings.currency ? const Icon(Icons.check) : null,
              onTap: () => Navigator.pop(ctx, c),
            ),
        ],
      ),
    );
    if (picked != null) await settings.setCurrency(picked);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final settings = SettingsScope.of(context);
    final store = StoreScope.of(context);
    final feedback = SettingsScope.feedbackOf(context);
    final compact =
        sizeClassFor(MediaQuery.sizeOf(context).width) == SizeClass.compact;

    return MaxWidth(
      maxWidth: 760,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          compact ? 12 : 24,
          12,
          compact ? 12 : 24,
          32,
        ),
        children: [
          if (_busy) const LinearProgressIndicator(),
          _Section(
            title: s.appearance,
            icon: Icons.palette_outlined,
            children: [
              _Labeled(
                label: s.language,
                icon: Icons.translate,
                child: SegmentedButton<AppLanguage>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: AppLanguage.system,
                      label: Text(s.systemDefault),
                    ),
                    const ButtonSegment(
                      value: AppLanguage.en,
                      label: Text('English'),
                    ),
                    const ButtonSegment(
                      value: AppLanguage.ar,
                      label: Text('العربية'),
                    ),
                  ],
                  selected: {settings.language},
                  onSelectionChanged: (v) => settings.setLanguage(v.first),
                ),
              ),
              _Labeled(
                label: s.theme,
                icon: Icons.brightness_6_outlined,
                child: SegmentedButton<ThemeMode>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: ThemeMode.system,
                      icon: const Icon(Icons.brightness_auto_outlined),
                      label: Text(s.systemDefault),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      icon: const Icon(Icons.light_mode_outlined),
                      label: Text(s.light),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      icon: const Icon(Icons.dark_mode_outlined),
                      label: Text(s.dark),
                    ),
                  ],
                  selected: {settings.themeMode},
                  onSelectionChanged: (v) => settings.setThemeMode(v.first),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.payments_outlined),
                title: Text(s.currency),
                subtitle: Text(_currencyLabel(settings.currency, s)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _pickCurrency(settings),
              ),
            ],
          ),
          _Section(
            title: s.soundAndFeel,
            icon: Icons.music_note_outlined,
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.volume_up_outlined),
                title: Text(s.sounds),
                subtitle: Text(s.soundsHelp),
                value: settings.sounds,
                onChanged: (v) async {
                  await settings.setSounds(v);
                  if (v) feedback.play(Sfx.sale); // preview
                },
              ),
              SwitchListTile(
                secondary: const Icon(Icons.vibration),
                title: Text(s.vibration),
                subtitle: Text(s.vibrationHelp),
                value: settings.vibration,
                onChanged: (v) async {
                  await settings.setVibration(v);
                  if (v) feedback.tap();
                },
              ),
            ],
          ),
          _Section(
            title: s.dataAndBackup,
            icon: Icons.storage_outlined,
            children: [
              ListTile(
                leading: const Icon(Icons.account_balance_wallet_outlined),
                title: Text(s.baseBalance),
                subtitle: Text(context.money(store.summary.baseBalanceCents)),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => editBaseBalance(context),
              ),
              ListTile(
                leading: const Icon(Icons.table_view_outlined),
                title: Text(s.exportCsv),
                subtitle: Text(s.exportCsvHelp),
                onTap: _busy ? null : _exportCsv,
              ),
              ListTile(
                leading: const Icon(Icons.backup_outlined),
                title: Text(s.backup),
                subtitle: Text(s.backupHelp),
                onTap: _busy ? null : _backup,
              ),
              ListTile(
                leading: const Icon(Icons.settings_backup_restore),
                title: Text(s.restore),
                subtitle: Text(s.restoreHelp),
                onTap: _busy ? null : _restore,
              ),
              ListTile(
                leading: Icon(
                  Icons.delete_forever_outlined,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: Text(
                  s.eraseAll,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                subtitle: Text(s.eraseAllHelp),
                onTap: _busy ? null : _eraseAll,
              ),
            ],
          ),
          _Section(
            title: s.about,
            icon: Icons.info_outline,
            children: [
              ListTile(
                leading: const Icon(Icons.verified_outlined),
                title: Text(s.appTitle),
                subtitle: Text('${s.version} $appVersion'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.icon,
    required this.children,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(8, 8, 8, 8),
            child: Row(
              children: [
                Icon(icon, size: 20, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Column(children: children),
          ),
        ],
      ),
    );
  }
}

/// A label row with a full-width control underneath (fits small phones).
class _Labeled extends StatelessWidget {
  const _Labeled({
    required this.label,
    required this.icon,
    required this.child,
  });

  final String label;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.onSurfaceVariant),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(scrollDirection: Axis.horizontal, child: child),
        ],
      ),
    );
  }
}
