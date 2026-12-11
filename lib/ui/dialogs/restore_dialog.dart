import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:gloomhaven_enhancement_calc/data/constants.dart';
import 'package:gloomhaven_enhancement_calc/data/database_helper.dart';
import 'package:gloomhaven_enhancement_calc/l10n/app_localizations.dart';
import 'package:gloomhaven_enhancement_calc/shared_prefs.dart';
import 'package:gloomhaven_enhancement_calc/theme/theme_config.dart';
import 'package:gloomhaven_enhancement_calc/theme/theme_provider.dart';
import 'package:gloomhaven_enhancement_calc/utils/settings_helpers.dart';
import 'package:gloomhaven_enhancement_calc/viewmodels/characters_model.dart';
import 'package:gloomhaven_enhancement_calc/viewmodels/enhancement_calculator_model.dart';
import 'package:provider/provider.dart';

/// Handles the database restore flow including confirmation, file picking,
/// and the actual restore operation.
///
/// This is not a traditional dialog widget but a utility class that manages
/// the entire restore workflow.
///
/// ## Example Usage
///
/// ```dart
/// await RestoreDialog.show(context: context);
/// // If successful, the characters model will be reloaded
/// ```
class RestoreDialog {
  RestoreDialog._();

  /// Shows the restore confirmation dialog and handles the restore process.
  ///
  /// The flow is:
  /// 1. Show warning dialog asking for confirmation
  /// 2. Request storage permission (iOS only)
  /// 3. Open file picker to select backup file
  /// 4. Show loading dialog while restoring
  /// 5. Restore the database and reload characters
  /// 6. Show error dialog if restore fails, saying whether the backup was
  ///    applied
  static Future<void> show({required BuildContext context}) async {
    final confirmed = await _showConfirmationDialog(context);
    if (confirmed != true) return;
    if (!context.mounted) return;

    await _handleFilePicker(context);
  }

  static Future<bool?> _showConfirmationDialog(BuildContext context) async {
    final l10n = AppLocalizations.of(context);

    return showDialog<bool?>(
      context: context,
      builder: (context) {
        return AlertDialog(
          content: Container(
            constraints: BoxConstraints(
              maxWidth: ResponsiveLayout.dialogMaxWidth(context),
            ),
            child: Text(l10n.restoreWarning),
          ),
          actions: <Widget>[
            TextButton(
              child: Text(l10n.cancel),
              onPressed: () => Navigator.of(context).pop(false),
            ),
            TextButton(
              child: Text(l10n.continue_),
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
        );
      },
    );
  }

  static Future<void> _handleFilePicker(BuildContext context) async {
    const XTypeGroup typeGroup = XTypeGroup(
      label: 'backups',
      extensions: <String>['json', 'txt'],
      mimeTypes: <String>['application/json', 'text/plain'],
      uniformTypeIdentifiers: <String>['public.json', 'public.plain-text'],
    );

    final XFile? file = await openFile(
      acceptedTypeGroups: <XTypeGroup>[typeGroup],
    );

    if (file == null) return;

    final String contents = await file.readAsString();

    if (!context.mounted) return;
    await performRestore(context, contents);
  }

  /// Restores [contents] and refreshes the app, or shows the error dialog.
  @visibleForTesting
  static Future<void> performRestore(
    BuildContext context,
    String contents,
  ) async {
    // Read before the first await, while the context is known to be mounted.
    final calculatorModel = context.read<EnhancementCalculatorModel>();
    showLoaderDialog(context);

    var restored = false;
    try {
      await DatabaseHelper.instance.backupService.restoreBackup(contents);
      restored = true;
      // Sync the calculator before anything below can return early or throw,
      // so it never computes costs from the pre-restore settings.
      calculatorModel.reloadFromPrefs();
      SharedPrefs().initialPage = kCharactersPageIndex;
      if (!context.mounted) return;

      // Refresh theme from restored SharedPrefs
      final prefs = SharedPrefs();
      context.read<ThemeProvider>().updateThemeConfig(
        ThemeConfig(
          seedColor: Color(prefs.primaryClassColor),
          useDarkMode: prefs.darkTheme,
          useDefaultFonts: prefs.useDefaultFonts,
        ),
      );

      // Sync showRetired with restored value
      final charactersModel = context.read<CharactersModel>();
      if (charactersModel.showRetired != prefs.showRetiredCharacters) {
        charactersModel.showRetired = prefs.showRetiredCharacters;
      }

      await charactersModel.loadCharacters();
      if (!context.mounted) return;
      context.read<CharactersModel>().jumpToPage(0);
    } catch (e) {
      if (!context.mounted) return;
      // Either the restore rolled back (the database still holds the user's
      // data) or it committed and refreshing the app failed. Reload anyway so
      // the UI never shows stale in-memory state.
      try {
        await context.read<CharactersModel>().loadCharacters();
      } catch (_) {}
      if (!context.mounted) return;
      await _showErrorDialog(context, e, restored: restored);
    }

    if (!context.mounted) return;
    // Pop the loader dialog
    Navigator.of(context).pop();
    // Pop the settings screen (restore successful)
    Navigator.of(context).pop();
  }

  static Future<void> _showErrorDialog(
    BuildContext context,
    Object error, {
    required bool restored,
  }) async {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    await showDialog(
      barrierDismissible: false,
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            l10n.errorDuringRestore,
            style: theme.textTheme.headlineLarge,
          ),
          actions: [
            TextButton.icon(
              onPressed: () =>
                  Clipboard.setData(ClipboardData(text: error.toString())),
              icon: const Icon(Icons.copy),
              label: Text(l10n.copy),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.close),
            ),
          ],
          content: Container(
            constraints: BoxConstraints(
              maxWidth: ResponsiveLayout.dialogMaxWidth(context),
            ),
            child: SingleChildScrollView(
              child: Text(
                restored
                    ? l10n.restoreAppliedErrorMessage(error.toString())
                    : l10n.restoreErrorMessage(error.toString()),
              ),
            ),
          ),
        );
      },
    );
  }
}
