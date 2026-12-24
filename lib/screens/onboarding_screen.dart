// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models/app_backup.dart';
import '../models/backup_secrets.dart';
import '../models/onboarding_draft.dart';
import '../services/backup_service.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/dates.dart';
import '../util/profile_photo.dart';
import '../util/ring_geometry.dart';
import '../util/units.dart';
import '../widgets/common.dart';
import '../widgets/confirm_sheet.dart';
import '../widgets/profile_dialogs.dart';

/// Seven-step setup: name, photo, goal, units, body numbers, training
/// frequency and daily fuel. The layout follows the reference onboarding, with
/// GymFi's palette and type scale.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    this.draft = const OnboardingDraft(),
    this.photoPicker,
  });

  /// Answers saved before the profile was complete. A draft resumes the same
  /// step after a restart; it never counts as a configured profile.
  final OnboardingDraft draft;

  /// Injected by widget tests; the app uses `pickProfilePhoto`.
  final Future<Uint8List?> Function(BuildContext context)? photoPicker;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const int _stepCount = 7;

  late final PageController _pages;
  late final TextEditingController _name;
  late final TextEditingController _calories;
  late final TextEditingController _protein;
  Uint8List? _photoBytes;

  int _index = 0;
  bool _importing = false;

  /// No goal is picked for the user: the goal step asks, and Next waits.
  String? _goal;
  String _unit = 'kg';
  String _sex = 'male';
  int _age = 28;
  double _heightCm = 175;
  double _weightKg = 75;
  int _weeklyGoal = 4;

  @override
  void initState() {
    super.initState();
    final OnboardingDraft d = widget.draft;
    _index = d.step.clamp(0, _stepCount - 1);
    _name = TextEditingController(text: d.name);
    _calories = TextEditingController(text: '${d.dailyCalories}');
    _protein = TextEditingController(text: '${d.dailyProtein}');
    _photoBytes = decodeProfilePhoto(d.photo);
    _goal = d.goal.isEmpty ? null : d.goal;
    _unit = d.unitSystem;
    _sex = d.sex;
    _age = d.age;
    _heightCm = d.heightCm;
    _weightKg = d.weightKg;
    _weeklyGoal = d.weeklyGoal;
    _pages = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _pages.dispose();
    _name.dispose();
    _calories.dispose();
    _protein.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    FocusManager.instance.primaryFocus?.unfocus();
    _pages.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  /// A name is required on the first step, and a goal on the goal step. The
  /// photo, units, numbers, training days and fuel all have a usable default.
  bool get _canAdvance {
    if (_index == 0) return _name.text.trim().isNotEmpty;
    if (_index == 2) return _goal != null;
    return true;
  }

  String? get _blockedHint {
    if (_index == 0) {
      return _name.text.trim().isEmpty ? 'Type your name to continue' : null;
    }
    if (_index == 2 && _goal == null) return 'Pick a goal to continue';
    return null;
  }

  /// A new phone can put its backup in before finishing setup. The Data page
  /// keeps the same action for later.
  Future<void> _importBackup() async {
    if (_importing) return;
    final bool go = await showConfirmSheet(
      context,
      title: 'Import a backup?',
      message: 'Choose a GymFi backup folder (.zip) or an older .json file from another device. It restores the profile, photos, food, training, settings and chats from that file.',
      confirmLabel: 'Choose file',
      icon: Icons.upload_file_rounded,
    );
    if (!go || !mounted) return;
    setState(() => _importing = true);
    try {
      final AppBackup? backup = await const BackupService().pickBackup();
      if (backup == null || !mounted) return;
      final String who = backup.settings.name.trim();
      final DateTime? when = DateTime.tryParse(backup.timestamp);
      final bool restoreIt = await showConfirmSheet(
        context,
        title: 'Restore this backup?',
        message:
            '${who.isEmpty ? 'This backup' : who} has ${backup.logs.length} meals, ${backup.workoutLogs.length} workouts, ${backup.progressPhotos.length} progress photos and ${backup.aiChats.length} AI chats.${when == null ? '' : ' It was made ${shortDate(when)}.'}',
        confirmLabel: 'Restore',
        icon: Icons.upload_rounded,
      );
      if (!restoreIt || !mounted) return;
      final bool restoreKeys = backup.secrets.isNotEmpty
          ? await _askRestoreKeys(backup.secrets)
          : false;
      if (!mounted) return;
      final AppState state = AppScope.read(context);
      final bool saved = await state.restore(backup);
      final bool keysOk = saved && restoreKeys
          ? await state.applyBackupSecrets(backup.secrets)
          : false;
      if (!mounted) return;
      if (!saved && state.restoreSnapshotFailed) {
        final bool without = await showConfirmSheet(
          context,
          title: 'Restore without a safety copy?',
          message: 'There is not enough space to save the current data first. The file will replace it and the old data cannot be recovered.',
          confirmLabel: 'Restore anyway',
          icon: Icons.warning_amber_rounded,
          danger: true,
        );
        if (!without || !mounted) return;
        final bool second = await state.restore(
          backup,
          allowWithoutSnapshot: true,
        );
        final bool secondKeys = second && restoreKeys
            ? await state.applyBackupSecrets(backup.secrets)
            : false;
        if (!mounted) return;
        showToast(
          context,
          second
              ? _importedMessage(restoreKeys: restoreKeys, keysOk: secondKeys)
              : 'Could not save the restored data',
        );
        return;
      }
      showToast(
        context,
        saved
            ? _importedMessage(restoreKeys: restoreKeys, keysOk: keysOk)
            : 'Could not save the restored data',
      );
    } on FormatException catch (error) {
      if (mounted) showToast(context, error.message.toString());
    } catch (_) {
      if (mounted) showToast(context, 'Invalid backup file');
    } finally {
      if (mounted) setState(() => _importing = false);
    }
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
          'This ZIP includes ${secrets.count} API key${secrets.count == 1 ? '' : 's'}: ${masked.join(', ')}. Restoring them puts them in the secure store on this device. Choose Cancel to import only the vault.',
      confirmLabel: 'Restore keys',
      icon: Icons.key_rounded,
    );
  }

  String _importedMessage({required bool restoreKeys, required bool keysOk}) {
    if (restoreKeys && keysOk) return 'Backup and API keys imported';
    if (restoreKeys && !keysOk) {
      return 'Backup imported, but the API keys could not be saved';
    }
    return 'Backup imported';
  }

  void _next() {
    if (!_canAdvance) return;
    if (_index == _stepCount - 1) {
      _finish();
      return;
    }
    _saveDraft();
    _goTo(_index + 1);
  }

  /// Stores the answers outside `settings`, so restarting the app resumes this
  /// step instead of treating a half-finished setup as a profile.
  void _saveDraft() {
    if (!mounted) return;
    AppScope.read(context).saveOnboardingDraft(
      OnboardingDraft(
        step: _index,
        name: _name.text.trim(),
        photo: _photoBytes == null ? '' : encodeProfilePhoto(_photoBytes!),
        goal: _goal ?? '',
        unitSystem: _unit,
        sex: _sex,
        age: _age,
        heightCm: _heightCm,
        weightKg: _weightKg,
        weeklyGoal: _weeklyGoal,
        dailyCalories:
            int.tryParse(_calories.text.trim()) ??
            suggestedCalories(_weightKg, _goal ?? 'maintain'),
        dailyProtein:
            int.tryParse(_protein.text.trim()) ??
            suggestedProtein(_weightKg, _goal ?? 'maintain'),
      ),
    );
  }

  void _finish() {
    FocusManager.instance.primaryFocus?.unfocus();
    final AppState state = AppScope.read(context);
    state.clearOnboardingDraft();
    final String goal = _goal ?? 'maintain';
    final int calories =
        int.tryParse(_calories.text.trim()) ??
        suggestedCalories(_weightKg, goal);
    final int protein =
        int.tryParse(_protein.text.trim()) ?? suggestedProtein(_weightKg, goal);
    final String photo = _photoBytes == null
        ? state.settings.photo
        : encodeProfilePhoto(_photoBytes!);
    state.saveSettings(
      state.settings.copyWith(
        name: _name.text.trim(),
        photo: photo,
        onboardingComplete: true,
        unitSystem: _unit,
        sex: _sex,
        age: _age,
        heightCm: _heightCm,
        weightKg: _weightKg,
        weeklyGoal: _weeklyGoal,
        goal: goal,
        dailyCalories: calories,
        dailyProtein: protein,
      ),
    );
    // The setup weight is the first weigh-in, not a detached profile value.
    state.addWeight(_weightKg, 'kg');
  }

  Future<void> _pickPhoto() async {
    // Save before the platform picker starts: Android may recreate the
    // activity behind the camera or gallery app.
    _saveDraft();
    final Future<Uint8List?> Function(BuildContext)? picker =
        widget.photoPicker;
    final Uint8List? bytes =
        await (picker?.call(context) ?? pickProfilePhoto(context));
    if (bytes == null || !mounted) return;
    setState(() => _photoBytes = bytes);
    _saveDraft();
  }

  void _removePhoto() {
    setState(() => _photoBytes = null);
    _saveDraft();
  }

  Future<void> _editAge() async {
    final int? value = await showIntDialog(
      context,
      title: 'Age',
      value: _age,
      min: 13,
      max: 100,
    );
    if (value != null && mounted) setState(() => _age = value);
  }

  Future<void> _editHeight() async {
    final double? value = await showHeightDialog(
      context,
      heightCm: _heightCm,
      unit: _unit,
    );
    if (value != null && mounted) setState(() => _heightCm = value);
  }

  Future<void> _editWeight() async {
    final double? value = await showWeightDialog(
      context,
      weightKg: _weightKg,
      unit: _unit,
    );
    if (value != null && mounted) setState(() => _weightKg = value);
  }

  void _useSuggested() {
    final String goal = _goal ?? 'maintain';
    _calories.text = suggestedCalories(_weightKg, goal).toString();
    _protein.text = suggestedProtein(_weightKg, goal).toString();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Scaffold(
      backgroundColor: p.background,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: <Widget>[
          Positioned.fill(
            child: CustomPaint(
              painter: _DotGridPainter(
                color: p.foreground.withValues(alpha: p.isDark ? 0.045 : 0.05),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Column(
                  children: <Widget>[
                    _topBar(p),
                    Expanded(
                      child: PageView(
                        controller: _pages,
                        physics: const NeverScrollableScrollPhysics(),
                        onPageChanged: (int index) {
                          setState(() => _index = index);
                          _saveDraft();
                        },
                        children: <Widget>[
                          _nameStep(p),
                          _photoStep(p),
                          _goalStep(p),
                          _unitsStep(p),
                          _bodyStep(p),
                          _trainingStep(p),
                          _fuelStep(p),
                        ],
                      ),
                    ),
                    _bottomBar(p),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _topBar(AppColors p) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 16, 0),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Row(
              children: <Widget>[
                // One segment per step. The unlit track uses the border token
                // so all seven segments stay visible on the light background;
                // the previous subCard track vanished and left "two lines".
                for (int i = 0; i < _stepCount; i++) ...<Widget>[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: AnimatedContainer(
                      key: ValueKey<String>('step-bar-$i'),
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      height: 3,
                      decoration: BoxDecoration(
                        color: i <= _index ? p.foreground : p.border,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          RoundIconButton(
            key: const ValueKey<String>('onboarding-import'),
            icon: Icons.upload_file_rounded,
            iconSize: 18,
            size: 38,
            radius: 13,
            background: p.subCard,
            color: p.primary,
            tooltip: 'Import a backup from another device',
            onTap: _importing ? () {} : _importBackup,
          ),
          const SizedBox(width: 4),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _finish,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              child: Text(
                'Skip',
                style: T.body(12.5, p.slateMuted, weight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottomBar(AppColors p) {
    final String? hint = _blockedHint;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            child: hint == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      hint,
                      textAlign: TextAlign.center,
                      style: T.label(9, p.slateMuted, spacing: 1.2),
                    ),
                  ),
          ),
          Row(
            children: <Widget>[
              if (_index > 0) ...<Widget>[
                RoundIconButton(
                  icon: Icons.arrow_back_rounded,
                  onTap: () => _goTo(_index - 1),
                  size: 56,
                  radius: 28,
                  iconSize: 20,
                  background: p.subCard,
                  color: p.slateSecondary,
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: PrimaryButton(
                  label: _index == _stepCount - 1
                      ? 'Start Tracking'
                      : _index == 1 && _photoBytes == null
                      ? 'Later'
                      : 'Next',
                  height: 56,
                  radius: 28,
                  fontSize: 11,
                  spacing: 1.8,
                  onPressed: _canAdvance ? _next : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _page({
    required int step,
    required String title,
    required String why,
    required Widget child,
    Widget? hero,
    double heroFactor = 0.3,
  }) {
    final AppColors p = context.palette;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double heroHeight = (box.maxHeight * heroFactor).clamp(
          118.0,
          250.0,
        );
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 18),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight - 28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (hero != null) ...<Widget>[
                  // The hero sits in a fixed-height slot so every step lines up,
                  // but its content can be taller at short window sizes (the
                  // photo step is ~195 px). A scale-down FittedBox keeps that
                  // slot without a RenderFlex overflow stripe.
                  SizedBox(
                    height: heroHeight,
                    width: double.infinity,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.center,
                      child: SizedBox(
                        width: (box.maxWidth - 48).clamp(0.0, 380.0),
                        child: Center(child: hero),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
                Padding(
                  padding: const EdgeInsets.only(left: 2),
                  child: Text(
                    'STEP $step OF $_stepCount',
                    style: T.label(10, p.slateMuted, spacing: 1.4),
                  ),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.only(left: 2),
                  child: Text(title, style: T.display(30, p.foreground)),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.only(left: 2),
                  child: Text(
                    why,
                    style: T.body(13.5, p.slateSecondary, height: 1.45),
                  ),
                ),
                const SizedBox(height: 24),
                child,
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _nameStep(AppColors p) {
    return _page(
      step: 1,
      title: 'What should we call you?',
      why: 'Only used to greet you. It never leaves the phone.',
      hero: ValueListenableBuilder<TextEditingValue>(
        valueListenable: _name,
        builder: (BuildContext context, TextEditingValue value, Widget? _) {
          final String name = value.text.trim();
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              AnimatedContainer(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                width: 104,
                height: 104,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: name.isEmpty ? p.subCard : p.primary,
                  border: Border.all(color: p.border, width: 1.5),
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  transitionBuilder:
                      (Widget child, Animation<double> animation) =>
                          ScaleTransition(
                            scale: animation,
                            child: FadeTransition(
                              opacity: animation,
                              child: child,
                            ),
                          ),
                  child: name.isEmpty
                      ? Icon(
                          Icons.person_outline_rounded,
                          key: const ValueKey<String>('empty'),
                          size: 42,
                          color: p.slateMuted,
                        )
                      : Text(
                          name.characters.first.toUpperCase(),
                          key: ValueKey<String>(name.characters.first),
                          style: T.display(40, p.onPrimary),
                        ),
                ),
              ),
              const SizedBox(height: 14),
              AnimatedOpacity(
                duration: const Duration(milliseconds: 180),
                opacity: name.isEmpty ? 0.35 : 1,
                child: Text(
                  'Hi, ${name.isEmpty ? '…' : name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.title(26, p.foreground),
                ),
              ),
            ],
          );
        },
      ),
      child: Container(
        decoration: BoxDecoration(
          color: p.subCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: p.border, width: 1.5),
        ),
        child: Row(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(left: 16, right: 12),
              child: Icon(
                Icons.person_outline_rounded,
                size: 19,
                color: p.slateMuted,
              ),
            ),
            Expanded(
              child: TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _next(),
                cursorColor: p.primary,
                style: T.body(17, p.foreground, weight: FontWeight.w600),
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: 'Your name',
                  hintStyle: T.body(17, p.slateMuted, weight: FontWeight.w600),
                  contentPadding: const EdgeInsets.symmetric(vertical: 20),
                ),
              ),
            ),
            const SizedBox(width: 16),
          ],
        ),
      ),
    );
  }

  Widget _photoStep(AppColors p) {
    final bool hasPhoto = _photoBytes != null;
    return _page(
      step: 2,
      title: 'Put a face to your profile',
      why: 'A photo makes your progress feel personal. It stays on this phone.',
      heroFactor: 0.34,
      hero: _PhotoPicker(bytes: _photoBytes, onTap: _pickPhoto),
      child: hasPhoto
          ? Center(
              child: TextButton(
                onPressed: _removePhoto,
                child: Text(
                  'REMOVE PHOTO',
                  style: T.label(8.5, p.slateMuted, spacing: 1.1),
                ),
              ),
            )
          : Center(
              child: Text(
                'YOU CAN ADD OR CHANGE IT LATER IN SETTINGS',
                textAlign: TextAlign.center,
                style: T.label(8, p.slateMuted, spacing: 1.1),
              ),
            ),
    );
  }

  Widget _goalStep(AppColors p) {
    return _page(
      step: 3,
      title: "What's your goal?",
      why: 'We use it to suggest your starting calories and protein.',
      hero: _HeroIcon(
        icon: Icons.flag_rounded,
        color: p.primary,
        background: p.subCard,
        border: p.border,
      ),
      child: Column(
        children: <Widget>[
          for (final String goal in const <String>[
            'lose',
            'maintain',
            'build',
            'recomp',
          ]) ...<Widget>[
            _GoalCard(
              goal: goal,
              selected: _goal == goal,
              onTap: () => setState(() => _goal = goal),
            ),
            if (goal != 'recomp') const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Widget _unitsStep(AppColors p) {
    final bool metric = _unit == 'kg';
    return _page(
      step: 4,
      title: 'Kilos or pounds?',
      why: 'For weights, measurements and distances. You can change it anytime in Settings.',
      hero: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: <Widget>[
          Text(metric ? '100' : '220', style: T.display(64, p.foreground)),
          const SizedBox(width: 8),
          Text(_unit, style: T.display(24, p.primary)),
        ],
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _UnitTile(
              unit: 'kg',
              selected: _unit == 'kg',
              sample: '60 kg · 175 cm · 5 km',
              onTap: () => setState(() => _unit = 'kg'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _UnitTile(
              unit: 'lb',
              selected: _unit == 'lb',
              sample: '135 lb · 5′9″ · 3 mi',
              onTap: () => setState(() => _unit = 'lb'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bodyStep(AppColors p) {
    return _page(
      step: 5,
      title: 'A few numbers',
      why: 'They feed the calculators. You can change them any time in Settings.',
      heroFactor: 0.22,
      hero: Icon(
        Icons.accessibility_new_rounded,
        size: 120,
        color: p.primary.withValues(alpha: 0.78),
      ),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: p.subCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: p.border),
        ),
        child: Column(
          children: <Widget>[
            _BodyRow(
              icon: Icons.wc_rounded,
              label: 'Sex',
              trailing: _SexToggle(
                sex: _sex,
                onChanged: (String value) => setState(() => _sex = value),
              ),
            ),
            _divider(p),
            _BodyRow(
              icon: Icons.cake_outlined,
              label: 'Age',
              value: '$_age',
              onTap: _editAge,
            ),
            _divider(p),
            _BodyRow(
              icon: Icons.straighten_rounded,
              label: 'Height',
              value: formatHeight(_heightCm, _unit),
              onTap: _editHeight,
            ),
            _divider(p),
            _BodyRow(
              icon: Icons.monitor_weight_outlined,
              label: 'Weight',
              value: formatWeight(_weightKg, _unit),
              onTap: _editWeight,
            ),
          ],
        ),
      ),
    );
  }

  Widget _trainingStep(AppColors p) {
    return _page(
      step: 6,
      title: 'How often do you train?',
      why: 'Sets your weekly goal ring. Be honest, not ambitious.',
      heroFactor: 0.32,
      hero: SizedBox(
        width: 184,
        height: 184,
        child: CustomPaint(
          painter: _WeekRingPainter(
            goal: _weeklyGoal,
            on: p.primary,
            off: p.border,
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text('$_weeklyGoal', style: T.display(58, p.foreground)),
                Text(
                  'SESSIONS A WEEK',
                  style: T.label(8.5, p.slateMuted, spacing: 1.2),
                ),
              ],
            ),
          ),
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: p.subCard,
          borderRadius: BorderRadius.circular(100),
          border: Border.all(color: p.border),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            for (int n = 1; n <= 7; n++)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _weeklyGoal = n),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: n <= _weeklyGoal
                        ? p.primary
                        : p.background.withValues(alpha: 0.35),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$n',
                    style: T.label(
                      13,
                      n <= _weeklyGoal ? p.onPrimary : p.slateMuted,
                      spacing: 0,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _fuelStep(AppColors p) {
    final String goal = _goal ?? 'maintain';
    final int suggestedKcal = suggestedCalories(_weightKg, goal);
    final int suggestedGrams = suggestedProtein(_weightKg, goal);
    return _page(
      step: 7,
      title: 'Calories & protein',
      why: 'Set the daily targets you want to hit. You can change them later.',
      heroFactor: 0.2,
      hero: _HeroIcon(
        icon: Icons.local_fire_department_rounded,
        color: p.primary,
        background: p.subCard,
        border: p.border,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const FieldLabel('Calories'),
                    const SizedBox(height: 6),
                    AppField(
                      key: const ValueKey<String>('onboarding-calories'),
                      controller: _calories,
                      keyboardType: TextInputType.number,
                      fontSize: 18,
                      suffix: _UnitSuffix(text: 'kcal', color: p.slateMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const FieldLabel('Protein (g)'),
                    const SizedBox(height: 6),
                    AppField(
                      key: const ValueKey<String>('onboarding-protein'),
                      controller: _protein,
                      keyboardType: TextInputType.number,
                      fontSize: 18,
                      suffix: _UnitSuffix(text: 'g', color: p.slateMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'SUGGESTED FOR ${formatWeight(_weightKg, _unit).toUpperCase()} · ${goalLabel(goal).toUpperCase()}: $suggestedKcal KCAL · $suggestedGrams G',
                  style: T
                      .label(7.5, p.slateMuted, spacing: 0.9)
                      .copyWith(height: 1.45),
                ),
              ),
              TextButton(
                onPressed: _useSuggested,
                child: Text(
                  'USE SUGGESTED',
                  style: T.label(8, p.primary, spacing: 1.1),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _divider(AppColors p) => Divider(
    height: 1,
    thickness: 1,
    indent: 16,
    endIndent: 16,
    color: p.hairline,
  );
}

class _PhotoPicker extends StatelessWidget {
  const _PhotoPicker({required this.bytes, required this.onTap});

  final Uint8List? bytes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final bool hasPhoto = bytes != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            width: 164,
            height: 164,
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Positioned.fill(
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: p.subCard,
                      border: Border.all(color: p.border, width: 1.5),
                    ),
                    child: hasPhoto
                        ? Image.memory(
                            bytes!,
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
                          )
                        : Icon(
                            Icons.person_outline_rounded,
                            size: 58,
                            color: p.slateMuted,
                          ),
                  ),
                ),
                Positioned(
                  right: 2,
                  bottom: 4,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: p.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: p.background, width: 3),
                    ),
                    child: Icon(
                      Icons.photo_camera_rounded,
                      size: 19,
                      color: p.onPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            hasPhoto ? 'Change photo' : 'Add a photo',
            style: T.body(13, p.primary, weight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({
    required this.goal,
    required this.selected,
    required this.onTap,
  });

  final String goal;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final IconData icon = switch (goal) {
      'lose' => Icons.trending_down_rounded,
      'build' => Icons.fitness_center_rounded,
      'recomp' => Icons.swap_vert_rounded,
      _ => Icons.monitor_weight_outlined,
    };
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: p.subCard,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? p.primary : p.border,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: selected
                      ? p.primary.withValues(alpha: 0.14)
                      : p.background.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  icon,
                  size: 20,
                  color: selected ? p.primary : p.slateMuted,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(goalLabel(goal), style: T.title(14, p.foreground)),
                    const SizedBox(height: 3),
                    Text(goalBlurb(goal), style: T.body(11.5, p.slateMuted)),
                  ],
                ),
              ),
              AnimatedOpacity(
                duration: const Duration(milliseconds: 160),
                opacity: selected ? 1 : 0,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: p.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    size: 14,
                    color: p.onPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UnitTile extends StatelessWidget {
  const _UnitTile({
    required this.unit,
    required this.selected,
    required this.sample,
    required this.onTap,
  });

  final String unit;
  final bool selected;
  final String sample;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        height: 124,
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        decoration: BoxDecoration(
          color: p.subCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? p.primary : p.border,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Spacer(),
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 160),
                  opacity: selected ? 1 : 0,
                  child: Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: p.primary,
                  ),
                ),
              ],
            ),
            const Spacer(),
            Text(
              unit,
              style: T.display(30, selected ? p.primary : p.foreground),
            ),
            const SizedBox(height: 6),
            Text(
              sample,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: T.body(11.5, p.slateMuted, weight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _BodyRow extends StatelessWidget {
  const _BodyRow({
    required this.icon,
    required this.label,
    this.value,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final Widget row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 24,
            child: Icon(icon, size: 19, color: p.slateSecondary),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: T.body(14, p.foreground))),
          ?trailing,
          if (value case final String text) ...<Widget>[
            Text(
              text,
              style: T.body(14.5, p.foreground, weight: FontWeight.w700),
            ),
            const SizedBox(width: 7),
            Icon(Icons.chevron_right_rounded, size: 16, color: p.slateMuted),
          ],
        ],
      ),
    );
    if (onTap == null) return row;
    return Material(
      color: Colors.transparent,
      child: InkWell(onTap: onTap, child: row),
    );
  }
}

class _SexToggle extends StatelessWidget {
  const _SexToggle({required this.sex, required this.onChanged});

  final String sex;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: p.background.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final String option in const <String>['male', 'female'])
            GestureDetector(
              onTap: () => onChanged(option),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: sex == option ? p.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  sexLabel(option),
                  style: T.label(
                    9,
                    sex == option ? p.onPrimary : p.slateMuted,
                    spacing: 0.4,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HeroIcon extends StatelessWidget {
  const _HeroIcon({
    required this.icon,
    required this.color,
    required this.background,
    required this.border,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 132,
      height: 132,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: background,
        border: Border.all(color: border, width: 1.5),
      ),
      child: Icon(icon, size: 56, color: color),
    );
  }
}

class _UnitSuffix extends StatelessWidget {
  const _UnitSuffix({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 14),
      child: Center(
        widthFactor: 1,
        child: Text(
          text.toUpperCase(),
          style: T.label(8.5, color, spacing: 1.1),
        ),
      ),
    );
  }
}

class _WeekRingPainter extends CustomPainter {
  _WeekRingPainter({required this.goal, required this.on, required this.off});

  final int goal;
  final Color on;
  final Color off;

  @override
  void paint(Canvas canvas, Size size) {
    final double stroke = size.shortestSide * 0.065;
    final double radius = (size.shortestSide - stroke) / 2 - 2;
    final Rect rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: radius,
    );
    final List<RingSegment> segments = weekRingSegments(
      stroke: stroke,
      radius: radius,
    );
    for (int i = 0; i < segments.length; i++) {
      final Paint paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = i < goal ? on : off;
      canvas.drawArc(rect, segments[i].start, segments[i].sweep, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _WeekRingPainter old) =>
      old.goal != goal || old.on != on || old.off != off;
}

class _DotGridPainter extends CustomPainter {
  _DotGridPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()..color = color;
    const double step = 18;
    for (double x = 9; x < size.width; x += step) {
      for (double y = 9; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotGridPainter old) => old.color != color;
}
