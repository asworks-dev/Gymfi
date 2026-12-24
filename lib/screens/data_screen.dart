// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models/app_backup.dart';
import '../models/backup_secrets.dart';
import '../models/progress_photo.dart';
import 'api_keys_screen.dart';
import '../services/backup_service.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/dates.dart';
import '../widgets/app_sheet.dart';
import '../widgets/common.dart';
import '../widgets/confirm_sheet.dart';
import '../widgets/settings_ui.dart';
import '../widgets/stats_ui.dart';

/// Data owns the export and restore actions, plus a read-only summary of what
/// the local vault holds. API keys are absent from the normal backup; the
/// export sheet can add them as an explicit, warned `.env` file.
class DataScreen extends StatefulWidget {
  const DataScreen({super.key, this.pickBackup});

  /// Injected by widget tests. The app uses [BackupService.pickBackup].
  final Future<AppBackup?> Function()? pickBackup;

  @override
  State<DataScreen> createState() => _DataScreenState();
}

class _DataScreenState extends State<DataScreen> {
  final BackupService _backups = const BackupService();
  bool _busy = false;

  Future<void> _export() async {
    setState(() => _busy = true);
    try {
      // Flush the in-memory state first, so a food or set added one second
      // before the export is on disk and inside the archive.
      final AppState state = AppScope.read(context);
      await state.persistNow();
      final AppBackup backup = await state.buildBackup();
      final BackupSecrets keys = state.backupSecrets;
      final int missing = backup.progressPhotos
          .where((ProgressPhoto photo) => photo.imageUrl.isEmpty)
          .length;

      final _ExportChoice? choice = await _chooseExport(
        keys: keys,
        missingPhotos: missing,
      );
      if (choice == null || !mounted) return;

      if (choice.includeKeys) {
        final bool go = await showConfirmSheet(
          context,
          title: 'Export API keys in plain text?',
          message:
              'The ZIP will hold a .env file with ${keys.summary}. This file is not encrypted. Anyone who opens the ZIP can use or copy these keys.',
          confirmLabel: 'Export with keys',
          icon: Icons.warning_amber_rounded,
          danger: true,
        );
        if (!go || !mounted) return;
      }

      if (missing > 0) {
        final bool go = await showConfirmSheet(
          context,
          title: 'Export with $missing missing photos?',
          message:
              '$missing progress photos have no image file on this device. Their dates and notes stay in the backup, but the images cannot be included. You can add the images again after a restore. The missing photos are not deleted.',
          confirmLabel: 'Export anyway',
          icon: Icons.image_not_supported_outlined,
        );
        if (!go || !mounted) return;
      }

      // Keep every photo record. Dropping a record because its file is missing
      // made an imported vault look like the photo never existed.
      final AppBackup payload = choice.includeMedia
          ? backup
          : backup.withoutMedia();
      final Uint8List bytes = _backups.encodeArchive(
        payload,
        secrets: choice.includeKeys ? keys : const BackupSecrets(),
      );
      final DateTime now = DateTime.now();
      final String stamp =
          '${dateKeyOf(now)}-${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
      final bool saved = await _backups.saveArchive(
        bytes,
        'gymfi-backup-$stamp.zip',
      );
      if (!mounted) return;
      if (saved) {
        // A browser cannot confirm that the download finished, so do not claim
        // a completed backup or reset the reminder there.
        if (!kIsWeb) {
          AppScope.read(context).markBackupExported();
          setState(() {});
        }
        final String what = choice.includeKeys
            ? 'Backup with API keys exported'
            : 'Backup exported';
        showToast(context, kIsWeb ? 'Download started' : what);
      }
    } catch (_) {
      if (!mounted) return;
      showToast(context, 'Could not export the backup');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<_ExportChoice?> _chooseExport({
    required BackupSecrets keys,
    required int missingPhotos,
  }) {
    return showAppSheet<_ExportChoice>(
      context: context,
      builder: (BuildContext sheetContext) =>
          _ExportChoiceSheet(keys: keys, missingPhotos: missingPhotos),
    );
  }

  Future<void> _restore() async {
    setState(() => _busy = true);
    try {
      final AppBackup? backup =
          await (widget.pickBackup ?? _backups.pickBackup)();
      if (backup == null) return;
      if (!mounted) return;
      final AppState state = AppScope.read(context);
      final bool restoreKeys = backup.secrets.isNotEmpty
          ? await _askRestoreKeys(backup.secrets)
          : false;
      if (!mounted) return;
      if (state.hasVaultData) {
        final _ImportMode? mode = await _chooseImport(backup);
        if (mode == null || !mounted) return;
        if (mode == _ImportMode.merge) {
          await _merge(backup, state, restoreKeys: restoreKeys);
          return;
        }
      }
      final String who = backup.settings.name.trim();
      final DateTime? when = DateTime.tryParse(backup.timestamp);
      final bool ok = await showConfirmSheet(
        context,
        title: 'Replace this vault?',
        message:
            '${who.isEmpty ? 'This backup' : who} has ${backup.logs.length} meals, ${backup.workoutLogs.length} workouts, ${backup.progressPhotos.length} progress photos and ${backup.aiChats.length} AI chats.${when == null ? '' : ' It was made ${shortDate(when)}.'} This removes the data on this device. Merge both vaults instead to keep it.',
        confirmLabel: 'Replace everything',
        icon: Icons.upload_rounded,
        danger: true,
      );
      if (!ok || !mounted) return;
      final bool saved = await state.restore(backup);
      if (!mounted) return;
      if (!saved && state.restoreSnapshotFailed) {
        // The device cannot hold a second copy of the vault. A backup that is
        // smaller than the current data may be the only way out of a full
        // device, so offer the explicit escape hatch.
        final bool without = await showConfirmSheet(
          context,
          title: 'Restore without a safety copy?',
          message: 'There is not enough space to save the current vault first. The file will replace it and the old data cannot be recovered.',
          confirmLabel: 'Restore anyway',
          icon: Icons.warning_amber_rounded,
          danger: true,
        );
        if (!without || !mounted) return;
        final bool second = await state.restore(
          backup,
          allowWithoutSnapshot: true,
        );
        final bool keysOk = second && restoreKeys
            ? await state.applyBackupSecrets(backup.secrets)
            : false;
        if (!mounted) return;
        showToast(
          context,
          second
              ? _restoreDoneMessage(
                  restoreKeys: restoreKeys,
                  keysOk: keysOk,
                  noSnapshot: true,
                )
              : 'Restore could not be saved. Free up storage and try again.',
        );
        return;
      }
      final bool keysOk = saved && restoreKeys
          ? await state.applyBackupSecrets(backup.secrets)
          : false;
      if (!mounted) return;
      showToast(
        context,
        saved
            ? _restoreDoneMessage(restoreKeys: restoreKeys, keysOk: keysOk)
            : 'Restore could not be saved. Free up storage and try again.',
      );
    } on FormatException catch (error) {
      if (mounted) showToast(context, error.message.toString());
    } catch (_) {
      if (!mounted) return;
      showToast(context, 'Invalid backup file');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<_ImportMode?> _chooseImport(AppBackup backup) {
    return showAppSheet<_ImportMode>(
      context: context,
      builder: (BuildContext sheetContext) => _ImportChoiceSheet(
        backup: backup,
        onMerge: () => Navigator.of(sheetContext).pop(_ImportMode.merge),
        onReplace: () => Navigator.of(sheetContext).pop(_ImportMode.replace),
      ),
    );
  }

  Future<void> _merge(
    AppBackup backup,
    AppState state, {
    bool restoreKeys = false,
  }) async {
    int? added = await state.mergeBackup(backup);
    if (!mounted) return;
    if (added == null && state.restoreSnapshotFailed) {
      final bool without = await showConfirmSheet(
        context,
        title: 'Merge without a safety copy?',
        message: 'There is not enough space to save the current vault first. The merged vault cannot be undone.',
        confirmLabel: 'Merge anyway',
        icon: Icons.warning_amber_rounded,
        danger: true,
      );
      if (!without || !mounted) return;
      added = await state.mergeBackup(backup, allowWithoutSnapshot: true);
    }
    if (!mounted) return;
    if (added == null) {
      showToast(
        context,
        'Could not save the merged vault. Free up storage and try again.',
      );
      return;
    }
    final bool keysOk = restoreKeys
        ? await state.applyBackupSecrets(backup.secrets)
        : false;
    if (!mounted) return;
    final String keyNote = restoreKeys
        ? (keysOk ? ' API keys restored.' : ' API keys could not be saved.')
        : '';
    if (added == 0) {
      showToast(
        context,
        keyNote.isEmpty
            ? 'Nothing new to merge from that backup'
            : 'Nothing new to merge.$keyNote',
      );
      return;
    }
    showToast(
      context,
      'Merged $added new item${added == 1 ? '' : 's'}. Your profile and plan were kept.$keyNote',
    );
  }

  Future<bool> _askRestoreKeys(BackupSecrets secrets) {
    final List<String> masked = <String>[
      if (secrets.gemini.trim().isNotEmpty)
        'Gemini ${BackupSecrets.mask(secrets.gemini)}',
      if (secrets.groq.trim().isNotEmpty)
        'Groq ${BackupSecrets.mask(secrets.groq)}',
      if (secrets.usda.trim().isNotEmpty)
        'USDA ${BackupSecrets.mask(secrets.usda)}',
      if (secrets.spoonacular.trim().isNotEmpty)
        'Spoonacular ${BackupSecrets.mask(secrets.spoonacular)}',
    ];
    return showConfirmSheet(
      context,
      title: 'Restore API keys too?',
      message:
          'This ZIP includes ${secrets.count} API key${secrets.count == 1 ? '' : 's'}: ${masked.join(', ')}. Restoring them replaces the keys saved on this device. They are stored in the secure store. Choose Cancel to restore only the vault.',
      confirmLabel: 'Restore keys',
      icon: Icons.key_rounded,
    );
  }

  String _restoreDoneMessage({
    required bool restoreKeys,
    required bool keysOk,
    bool noSnapshot = false,
  }) {
    final String suffix = noSnapshot
        ? ' Vault restored without a safety copy.'
        : ' Undo Last Restore is available on this screen.';
    if (restoreKeys && keysOk) {
      return 'Vault and API keys restored.$suffix';
    }
    if (restoreKeys && !keysOk) {
      return 'Vault restored, but the API keys could not be saved in the secure store.';
    }
    return 'Vault restored.$suffix';
  }

  Future<void> _undoRestore() async {
    setState(() => _busy = true);
    final bool saved = await AppScope.read(context).undoRestore();
    if (!mounted) return;
    setState(() => _busy = false);
    showToast(
      context,
      saved ? 'Previous vault restored' : 'Could not undo the restore',
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final AppState state = AppScope.of(context);
    final String? backupAge = state.backupAgeLabel;
    final bool backupStale = state.backupIsStale;
    final String backupNote = backupAge == null
        ? 'No backup yet. Export one to keep a copy outside this device.'
        : 'Last backup: $backupAge'
              '${backupStale ? ' — time to back up again.' : '.'}';
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: p.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        key: const ValueKey<String>('data-page'),
        backgroundColor: p.background,
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 576),
              child: ListView(
                padding: EdgeInsets.only(
                  top: MediaQuery.paddingOf(context).top,
                  bottom: 32 + MediaQuery.paddingOf(context).bottom,
                ),
                children: <Widget>[
                  SettingsSubpageHeader(
                    eyebrow: 'Settings',
                    title: 'Data',
                    onBack: () => Navigator.of(context).pop(),
                  ),
                  if (_busy)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          minHeight: 3,
                          color: p.primary,
                          backgroundColor: p.hairline,
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        SettingsGlowCard(
                          icon: Icons.shield_rounded,
                          eyebrow: 'On this device',
                          title: 'Your whole vault',
                          body: 'One ZIP folder holds backup.json plus a media folder with your profile photo, banner, progress photos and exercise demos. It also carries settings, meals, workouts, weight history, recipes, vault foods and AI chats. You can add your API keys as a separate .env file when you export.',
                          footer: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: <Widget>[
                              _HeroPill(
                                text:
                                    '${state.logs.length} '
                                    '${state.logs.length == 1 ? 'MEAL' : 'MEALS'}',
                              ),
                              _HeroPill(
                                text:
                                    '${state.workoutLogs.length} '
                                    '${state.workoutLogs.length == 1 ? 'WORKOUT' : 'WORKOUTS'}',
                              ),
                            ],
                          ),
                        ),
                        const SettingsSectionLabel('Backup'),
                        SettingsInfoNote(
                          icon: backupStale
                              ? Icons.warning_amber_rounded
                              : Icons.schedule_rounded,
                          text: backupNote,
                        ),
                        const SizedBox(height: 10),
                        SettingsStrip(
                          key: const ValueKey<String>('settings-export'),
                          icon: Icons.download_rounded,
                          tint: p.primary,
                          title: 'Export Full Vault',
                          subtitle: 'ZIP · optional .env API keys',
                          value: 'ZIP',
                          onTap: _busy ? null : _export,
                        ),
                        const SizedBox(height: 10),
                        SettingsStrip(
                          key: const ValueKey<String>('settings-restore'),
                          icon: Icons.upload_rounded,
                          tint: p.chartGreen,
                          title: 'Restore from Backup',
                          subtitle: 'Merge or replace with a ZIP or JSON file',
                          onTap: _busy ? null : _restore,
                        ),
                        if (state.hasPreRestore) ...<Widget>[
                          const SizedBox(height: 10),
                          SettingsStrip(
                            key: const ValueKey<String>(
                              'settings-undo-restore',
                            ),
                            icon: Icons.undo_rounded,
                            tint: p.chartOrange,
                            title: 'Undo Last Restore',
                            subtitle: 'Put back the vault from before it',
                            onTap: _busy ? null : _undoRestore,
                          ),
                        ],
                        const SizedBox(height: 10),
                        SettingsStrip(
                          key: const ValueKey<String>('data-api-keys'),
                          icon: Icons.key_rounded,
                          tint: p.chartBlue,
                          title: 'API keys',
                          subtitle: 'Set them here, or include them in a ZIP',
                          onTap: () => Navigator.of(
                            context,
                          ).push(statsPageRoute<void>(const ApiKeysScreen())),
                        ),
                        const SizedBox(height: 12),
                        const SettingsInfoNote(
                          icon: Icons.info_outline_rounded,
                          text: 'A restore asks first. Merge keeps this device and adds the other vault. Replace swaps this device for the file. API keys are absent unless you choose to add the .env at export. A restore asks before it puts those keys back.',
                        ),
                        const SettingsSectionLabel('In this vault'),
                        _VaultSummary(
                          meals: state.logs.length,
                          workouts: state.workoutLogs.length,
                          weighIns: state.weightEntries.length,
                          recipes: state.recipes.length,
                          photos: state.progressPhotos.length,
                          customFoods: state.customFoods.length,
                          customExercises: state.customExercises.length,
                          aiChats: state.aiChats.length,
                          favourites: state.favouriteExercises.length,
                          dayMarks: state.dayMarks.length,
                          routineDays: state.routine.trainingDayCount,
                          manualLifts: state.manualLifts.length,
                          goalPhases: state.settings.goalPhases.length,
                          sessionSaved: state.sessionDraft == null ? 0 : 1,
                        ),
                        const SizedBox(height: 26),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Text(
                              'GYM',
                              style: T.display(16, p.foreground, spacing: -1.0),
                            ),
                            Text(
                              'FI',
                              style: T.display(16, p.primary, spacing: -1.0),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'YOUR DATA STAYS ON THIS DEVICE',
                          textAlign: TextAlign.center,
                          style: T.label(7, p.slateMuted, spacing: 1.3),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _ImportMode { merge, replace }

class _ExportChoice {
  const _ExportChoice({required this.includeKeys, required this.includeMedia});

  final bool includeKeys;
  final bool includeMedia;
}

class _ExportChoiceSheet extends StatefulWidget {
  const _ExportChoiceSheet({required this.keys, required this.missingPhotos});

  final BackupSecrets keys;
  final int missingPhotos;

  @override
  State<_ExportChoiceSheet> createState() => _ExportChoiceSheetState();
}

class _ExportChoiceSheetState extends State<_ExportChoiceSheet> {
  bool _withKeys = false;
  bool _withMedia = true;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final bool hasKeys = widget.keys.isNotEmpty;
    return SheetFrame(
      title: 'Export backup',
      subtitle: 'One ZIP folder',
      onClose: () => Navigator.of(context).pop(),
      bodyPadding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
      footer: PrimaryButton(
        key: const ValueKey<String>('data-export-confirm'),
        label: 'Export ZIP',
        icon: Icons.download_rounded,
        height: 54,
        fontSize: 10.5,
        onPressed: () => Navigator.of(
          context,
        ).pop(_ExportChoice(includeKeys: _withKeys, includeMedia: _withMedia)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            _withMedia
                ? 'The ZIP carries backup.json and a media folder with your '
                      'profile photo, banner, progress photos and exercise '
                      'demos. Meals, workouts, weight, recipes, Vault foods, '
                      'chats and settings travel inside it too.'
                : 'The ZIP carries backup.json only. Your profile photo, '
                      'banner, progress photos and exercise demos are left out. '
                      'Progress photos keep their dates and notes. Meals, '
                      'workouts, weight, recipes, Vault foods, chats and '
                      'settings still travel inside it.',
            style: T.body(11.5, p.slateSecondary, height: 1.5),
          ),
          const SizedBox(height: 18),
          const SettingsSectionLabel('Images'),
          const SizedBox(height: 8),
          _ExportOption(
            key: const ValueKey<String>('data-export-with-media'),
            icon: Icons.photo_library_rounded,
            title: 'With images',
            body: 'Adds every picture to the ZIP: profile photo, banner, progress photos and exercise demos. This is the full backup.',
            selected: _withMedia,
            enabled: true,
            onTap: () => setState(() => _withMedia = true),
          ),
          const SizedBox(height: 10),
          _ExportOption(
            key: const ValueKey<String>('data-export-without-media'),
            icon: Icons.no_photography_rounded,
            title: 'Without images',
            body: 'Smaller ZIP with no pictures. Photos keep their dates and notes. All other data stays in the file.',
            selected: !_withMedia,
            enabled: true,
            onTap: () => setState(() => _withMedia = false),
          ),
          const SizedBox(height: 18),
          const SettingsSectionLabel('API keys'),
          const SizedBox(height: 8),
          _ExportOption(
            key: const ValueKey<String>('data-export-without-keys'),
            icon: Icons.lock_outline_rounded,
            title: 'Without API keys',
            body: 'Safe to share. This is the normal backup. Add the keys again on a new device.',
            selected: !_withKeys,
            enabled: true,
            onTap: () => setState(() => _withKeys = false),
          ),
          const SizedBox(height: 10),
          _ExportOption(
            key: const ValueKey<String>('data-export-with-keys'),
            icon: Icons.key_rounded,
            title: 'With API keys',
            body: hasKeys
                ? 'Adds a .env file with ${widget.keys.summary}. Use this only to move your own vault to your own device.'
                : 'No API keys are saved on this device. Add them in Settings → API keys first.',
            selected: _withKeys,
            enabled: hasKeys,
            onTap: () => setState(() => _withKeys = true),
          ),
          if (_withKeys) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: p.danger.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.danger.withValues(alpha: 0.22)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(Icons.warning_amber_rounded, size: 17, color: p.danger),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'PLAIN TEXT · NOT ENCRYPTED\n'
                      'Anyone who opens this ZIP can use or copy these keys. '
                      'Do not share this file. Rotate the keys if it leaks.',
                      style: T.body(
                        10,
                        p.danger,
                        weight: FontWeight.w600,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_withMedia && widget.missingPhotos > 0) ...<Widget>[
            const SizedBox(height: 12),
            SettingsInfoNote(
              icon: Icons.image_not_supported_outlined,
              text:
                  '${widget.missingPhotos} progress photo${widget.missingPhotos == 1 ? '' : 's'} has no image file on this device. The dates and notes stay in the ZIP; the images cannot be included.',
            ),
          ],
          const SizedBox(height: 16),
          SettingsInfoNote(
            icon: Icons.info_outline_rounded,
            text: 'Choose with keys only to restore your own Gemini, Groq, USDA or Spoonacular access. Choose without keys when you will share the ZIP or keep it somewhere less private.',
          ),
        ],
      ),
    );
  }
}

class _ExportOption extends StatelessWidget {
  const _ExportOption({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String body;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: enabled ? onTap : null,
          child: Ink(
            padding: const EdgeInsets.fromLTRB(13, 12, 12, 12),
            decoration: BoxDecoration(
              color: selected
                  ? p.primary.withValues(alpha: 0.07)
                  : p.isDark
                  ? p.subCard
                  : Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected ? p.primary : p.border,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: selected
                        ? p.primary.withValues(alpha: 0.12)
                        : p.hairline,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, size: 17, color: p.primary),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(title, style: T.title(12, p.foreground)),
                      const SizedBox(height: 3),
                      Text(
                        body,
                        style: T.body(
                          10,
                          p.slateSecondary,
                          height: 1.4,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? p.primary : Colors.transparent,
                      border: Border.all(
                        color: selected ? p.primary : p.slateMuted,
                        width: 1.5,
                      ),
                    ),
                    child: selected
                        ? Icon(
                            Icons.check_rounded,
                            size: 12,
                            color: p.onPrimary,
                          )
                        : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ImportChoiceSheet extends StatelessWidget {
  const _ImportChoiceSheet({
    required this.backup,
    required this.onMerge,
    required this.onReplace,
  });

  final AppBackup backup;
  final VoidCallback onMerge;
  final VoidCallback onReplace;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final String who = backup.settings.name.trim();
    final DateTime? when = DateTime.tryParse(backup.timestamp);
    return SheetFrame(
      title: 'Add this backup',
      subtitle: 'Both vaults have data',
      onClose: () => Navigator.of(context).pop(),
      bodyPadding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: p.primary.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: p.primary.withValues(alpha: 0.16)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  who.isEmpty ? 'This backup' : 'Backup from $who',
                  style: T.title(13, p.foreground),
                ),
                const SizedBox(height: 5),
                Text(
                  '${backup.logs.length} meals · ${backup.workoutLogs.length} workouts · '
                  '${backup.progressPhotos.length} photos · ${backup.recipes.length} recipes'
                  '${when == null ? '' : ' · ${shortDate(when)}'}',
                  style: T.body(10.5, p.slateSecondary, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'MERGE BOTH VAULTS',
            style: T.label(8, p.chartGreen, spacing: 1.4),
          ),
          const SizedBox(height: 5),
          Text(
            'Keeps your profile, plan, theme and current diary. Adds the other '
            'vault. Duplicate meals and sessions are skipped. You can undo it '
            'with Undo Last Restore.',
            style: T.body(11.5, p.slateSecondary, height: 1.5),
          ),
          const SizedBox(height: 12),
          PrimaryButton(
            key: const ValueKey<String>('data-merge'),
            label: 'Merge both vaults',
            icon: Icons.call_merge_rounded,
            height: 54,
            fontSize: 10.5,
            onPressed: onMerge,
          ),
          const SizedBox(height: 16),
          Text('REPLACE THIS VAULT', style: T.label(8, p.danger, spacing: 1.4)),
          const SizedBox(height: 5),
          Text(
            'Removes the data on this device and puts the backup in its place.',
            style: T.body(11.5, p.slateSecondary, height: 1.5),
          ),
          const SizedBox(height: 10),
          GlassButton(
            key: const ValueKey<String>('data-replace'),
            label: 'Replace this vault',
            icon: Icons.swap_horiz_rounded,
            height: 50,
            onPressed: onReplace,
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'CANCEL',
              style: T.label(9, p.slateMuted, spacing: 1.3),
            ),
          ),
        ],
      ),
    );
  }
}

class _VaultSummary extends StatelessWidget {
  const _VaultSummary({
    required this.meals,
    required this.workouts,
    required this.weighIns,
    required this.recipes,
    required this.photos,
    required this.customFoods,
    required this.customExercises,
    required this.aiChats,
    required this.favourites,
    required this.dayMarks,
    required this.routineDays,
    required this.manualLifts,
    required this.goalPhases,
    required this.sessionSaved,
  });

  final int meals;
  final int workouts;
  final int weighIns;
  final int recipes;
  final int photos;
  final int customFoods;
  final int customExercises;
  final int aiChats;
  final int favourites;
  final int dayMarks;
  final int routineDays;
  final int manualLifts;
  final int goalPhases;
  final int sessionSaved;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final List<(IconData, String, int)> rows = <(IconData, String, int)>[
      (Icons.restaurant_rounded, 'Meals', meals),
      (Icons.fitness_center_rounded, 'Workouts', workouts),
      (Icons.monitor_weight_outlined, 'Weigh-ins', weighIns),
      (Icons.menu_book_rounded, 'Recipes', recipes),
      (Icons.photo_library_outlined, 'Progress photos', photos),
      (Icons.storage_rounded, 'Vault foods', customFoods),
      (Icons.fitness_center_rounded, 'Custom exercises', customExercises),
      (Icons.auto_awesome_rounded, 'AI chats', aiChats),
      (Icons.star_rounded, 'Favourite lifts', favourites),
      (Icons.event_available_rounded, 'Day marks', dayMarks),
      (Icons.calendar_month_rounded, 'Routine days', routineDays),
      (Icons.trending_up_rounded, 'Manual PRs', manualLifts),
      (Icons.flag_rounded, 'Goal phases', goalPhases),
      (Icons.timer_outlined, 'Session saved', sessionSaved),
    ];
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final int columns = constraints.maxWidth < 340 ? 1 : 2;
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: p.isDark ? p.subCard : Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: p.border),
          ),
          child: Column(
            children: <Widget>[
              for (int i = 0; i < rows.length; i += columns) ...<Widget>[
                if (i > 0) const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    for (
                      int j = i;
                      j < i + columns && j < rows.length;
                      j++
                    ) ...<Widget>[
                      if (j > i) const SizedBox(width: 8),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
                          decoration: BoxDecoration(
                            color: p.subCard,
                            borderRadius: BorderRadius.circular(17),
                            border: Border.all(color: p.hairline),
                          ),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                rows[j].$1,
                                size: 16,
                                color: p.slateSecondary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  rows[j].$2,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: T.body(
                                    10.5,
                                    p.slateSecondary,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                '${rows[j].$3}',
                                style: T.number(14, p.foreground),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Text(text, style: T.label(6.6, Colors.white, spacing: 0.9)),
    );
  }
}
