// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models/user_settings.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/profile_identity.dart';
import '../util/profile_photo.dart';
import '../util/units.dart';
import '../widgets/app_sheet.dart';
import '../widgets/common.dart';
import '../widgets/profile_dialogs.dart';
import '../widgets/settings_ui.dart';

Future<void> showEditProfileSheet(BuildContext context) => showAppSheet<void>(
  context: context,
  builder: (BuildContext _) => const EditProfileSheet(),
);

/// The one place a profile photo, cover or body number can change.
class EditProfileSheet extends StatefulWidget {
  const EditProfileSheet({super.key});

  @override
  State<EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<EditProfileSheet> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _handle = TextEditingController();
  final TextEditingController _calories = TextEditingController();
  final TextEditingController _protein = TextEditingController();

  bool _ready = false;
  String _photo = '';
  String _banner = '';
  String _badge = 'blue';
  String _sex = 'male';
  int _age = 28;
  double _heightCm = 175;
  double _weightKg = 75;
  int _weeklyGoal = 4;
  String? _nameError;
  String? _fuelError;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    final AppState state = AppScope.read(context);
    final UserSettings settings = state.settings;
    _name.text = settings.name;
    _handle.text = settings.handle.trim().isEmpty
        ? profileHandleOf(settings)
        : settings.handle;
    _photo = settings.photo;
    _banner = settings.banner;
    _badge = settings.badge;
    _sex = settings.sex;
    _age = settings.age;
    _heightCm = settings.heightCm;
    _weightKg = state.latestWeightKg ?? settings.weightKg;
    _weeklyGoal = settings.weeklyGoal;
    _calories.text = settings.dailyCalories.toString();
    _protein.text = settings.dailyProtein.toString();
    _ready = true;
  }

  @override
  void dispose() {
    _name.dispose();
    _handle.dispose();
    _calories.dispose();
    _protein.dispose();
    super.dispose();
  }

  String _unitOf(BuildContext context) => AppScope.read(context).settings.unit;

  Future<void> _pickAvatar() async {
    final Uint8List? bytes = await pickProfilePhoto(
      context,
      removeLabel: _photo.isEmpty ? null : 'Remove photo',
      onRemove: () {
        if (mounted) setState(() => _photo = '');
      },
    );
    if (bytes == null || !mounted) return;
    setState(() => _photo = encodeProfilePhoto(bytes));
  }

  Future<void> _pickCover() async {
    final Uint8List? bytes = await pickProfilePhoto(
      context,
      maxWidth: 1600,
      maxHeight: 900,
      quality: 82,
      removeLabel: _banner.isEmpty ? null : 'Remove banner',
      onRemove: () {
        if (mounted) setState(() => _banner = '');
      },
    );
    if (bytes == null || !mounted) return;
    setState(() => _banner = encodeProfilePhoto(bytes));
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
      unit: _unitOf(context),
    );
    if (value != null && mounted) setState(() => _heightCm = value);
  }

  Future<void> _editWeight() async {
    final double? value = await showWeightDialog(
      context,
      weightKg: _weightKg,
      unit: _unitOf(context),
    );
    if (value != null && mounted) setState(() => _weightKg = value);
  }

  void _stepAge(int delta) =>
      setState(() => _age = (_age + delta).clamp(13, 100).toInt());

  void _stepHeight(int delta) => setState(
    () => _heightCm = (_heightCm + delta).clamp(100, 250).toDouble(),
  );

  void _stepWeight(int delta) {
    final bool imperial = _unitOf(context) == 'lb';
    final double step = imperial ? 1 / 2.2046226218 : 0.5;
    setState(
      () => _weightKg = (_weightKg + delta * step).clamp(30, 300).toDouble(),
    );
  }

  void _stepGoal(int delta) =>
      setState(() => _weeklyGoal = (_weeklyGoal + delta).clamp(1, 7).toInt());

  void _useSuggested() {
    setState(() {
      _calories.text = suggestedCalories(
        _weightKg,
        AppScope.read(context).settings.goal,
      ).toString();
      _protein.text = suggestedProtein(
        _weightKg,
        AppScope.read(context).settings.goal,
      ).toString();
      _fuelError = null;
    });
  }

  void _save() {
    final String name = _name.text.trim();
    final int? calories = int.tryParse(_calories.text.trim());
    final int? protein = int.tryParse(_protein.text.trim());
    final String? nameError = name.isEmpty ? 'Enter a display name.' : null;
    final String? fuelError =
        (calories == null || calories < 800 || calories > 8000)
        ? 'Calories must be between 800 and 8000 kcal.'
        : (protein == null || protein < 30 || protein > 500)
        ? 'Protein must be between 30 and 500 g.'
        : null;
    if (nameError != null || fuelError != null) {
      setState(() {
        _nameError = nameError;
        _fuelError = fuelError;
      });
      return;
    }
    final AppState state = AppScope.read(context);
    final double previousWeight = state.latestWeightKg ?? state.settings.weightKg;
    state.saveSettings(
      state.settings.copyWith(
        name: name,
        handle: sanitiseProfileHandle(_handle.text),
        photo: _photo,
        banner: _banner,
        badge: _badge,
        sex: _sex,
        age: _age,
        heightCm: _heightCm,
        weightKg: _weightKg,
        weeklyGoal: _weeklyGoal,
        dailyCalories: calories!,
        dailyProtein: protein!,
      ),
    );
    if ((previousWeight - _weightKg).abs() > 0.05) {
      // A profile weight is a real weigh-in: the pill, chart and home all read
      // the history, not the detached settings value.
      state.addWeight(_weightKg, 'kg');
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final AppState state = AppScope.of(context);
    final String unit = state.settings.unit;
    final int suggestedKcal = suggestedCalories(_weightKg, state.settings.goal);
    final int suggestedGrams = suggestedProtein(_weightKg, state.settings.goal);
    return SheetFrame(
      title: 'Edit profile',
      subtitle: 'Your photo, identity and body',
      onClose: () => Navigator.of(context).pop(),
      bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
      footer: PrimaryButton(
        key: const ValueKey<String>('save-profile'),
        label: 'Save profile',
        height: 52,
        onPressed: _save,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            height: 154,
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 108,
                  child: GestureDetector(
                    onTap: _pickCover,
                    child: SettingsCover(
                      image: decodeProfilePhoto(_banner),
                      height: 108,
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
                Positioned(
                  right: 12,
                  top: 72,
                  child: GestureDetector(
                    onTap: _pickCover,
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.42),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.25),
                        ),
                      ),
                      child: const Icon(
                        Icons.image_rounded,
                        size: 13,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 14,
                  top: 62,
                  child: SettingsAvatar(
                    image: decodeProfilePhoto(_photo),
                    size: 86,
                    onTap: _pickAvatar,
                    showCameraBadge: true,
                  ),
                ),
                Positioned(
                  left: 112,
                  right: 44,
                  top: 124,
                  child: Text(
                    'TAP THE PHOTO OR THE COVER TO CHANGE OR REMOVE IT',
                    style: T.label(6.8, p.slateMuted, spacing: 0.8),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const FieldLabel('Display name'),
          const SizedBox(height: 6),
          AppField(
            key: const ValueKey<String>('edit-name-field'),
            controller: _name,
            hint: 'Your name',
            textCapitalization: TextCapitalization.words,
            onChanged: (_) {
              if (_nameError != null) setState(() => _nameError = null);
            },
          ),
          if (_nameError != null) ...<Widget>[
            const SizedBox(height: 6),
            Text(_nameError!, style: T.label(7.5, p.danger, spacing: 0.3)),
          ],
          const SizedBox(height: 14),
          const FieldLabel('Username'),
          const SizedBox(height: 6),
          AppField(
            key: const ValueKey<String>('edit-handle-field'),
            controller: _handle,
            hint: profileHandleOf(state.settings),
            prefix: Padding(
              padding: const EdgeInsets.only(left: 16, right: 2),
              child: Center(
                widthFactor: 1,
                child: Text('@', style: T.title(16, p.slateMuted)),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              const FieldLabel('Badge'),
              const Spacer(),
              Text(
                profileBadgeName(_badge).toUpperCase(),
                style: T.label(7, p.slateMuted, spacing: 1.0),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              for (final String id in kProfileBadges) ...<Widget>[
                _BadgeChoice(
                  id: id,
                  selected: _badge == id,
                  onTap: () => setState(() => _badge = id),
                ),
                if (id != kProfileBadges.last) const SizedBox(width: 8),
              ],
            ],
          ),
          const SizedBox(height: 18),
          const FieldLabel('Sex'),
          const SizedBox(height: 6),
          SettingsSegmented(
            key: const ValueKey<String>('edit-sex'),
            value: _sex,
            options: const <String, String>{'male': 'MALE', 'female': 'FEMALE'},
            onChanged: (String value) => setState(() => _sex = value),
            expand: true,
          ),
          const SizedBox(height: 18),
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: p.isDark ? p.subCard : Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: p.border),
            ),
            child: Column(
              children: <Widget>[
                _StepperRow(
                  id: 'edit-age',
                  p: p,
                  icon: Icons.cake_outlined,
                  label: 'Age',
                  value: '$_age',
                  onMinus: () => _stepAge(-1),
                  onPlus: () => _stepAge(1),
                  onValue: _editAge,
                ),
                Divider(height: 1, color: p.hairline),
                _StepperRow(
                  id: 'edit-height',
                  p: p,
                  icon: Icons.straighten_rounded,
                  label: 'Height',
                  value: formatHeight(_heightCm, unit),
                  onMinus: () => _stepHeight(-1),
                  onPlus: () => _stepHeight(1),
                  onValue: _editHeight,
                ),
                Divider(height: 1, color: p.hairline),
                _StepperRow(
                  id: 'edit-weight',
                  p: p,
                  icon: Icons.monitor_weight_outlined,
                  label: 'Weight',
                  value: formatWeight(_weightKg, unit),
                  onMinus: () => _stepWeight(-1),
                  onPlus: () => _stepWeight(1),
                  onValue: _editWeight,
                ),
                Divider(height: 1, color: p.hairline),
                _StepperRow(
                  id: 'edit-goal',
                  p: p,
                  icon: Icons.fitness_center_rounded,
                  label: 'Weekly goal',
                  value: '$_weeklyGoal×',
                  onMinus: () => _stepGoal(-1),
                  onPlus: () => _stepGoal(1),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const FieldLabel('Daily fuel'),
          const SizedBox(height: 8),
          DailyFuelFields(
            calories: _calories,
            protein: _protein,
            suggestedCalories: suggestedKcal,
            suggestedProtein: suggestedGrams,
            suggestionLabel:
                'FOR ${formatWeight(_weightKg, unit).toUpperCase()} · ${goalLabel(state.settings.goal).toUpperCase()}',
            onUseSuggested: _useSuggested,
            error: _fuelError,
          ),
        ],
      ),
    );
  }
}

class _BadgeChoice extends StatelessWidget {
  const _BadgeChoice({
    required this.id,
    required this.selected,
    required this.onTap,
  });

  final String id;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color color = profileBadgeColor(id);
    return Semantics(
      button: true,
      selected: selected,
      label: profileBadgeName(id),
      child: GestureDetector(
        key: ValueKey<String>('edit-badge-$id'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: selected
                ? color.withValues(alpha: 0.16)
                : Colors.transparent,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? color : Colors.transparent,
              width: 1.4,
            ),
          ),
          child: Icon(
            Icons.verified_rounded,
            size: selected ? 26 : 23,
            color: selected ? color : color.withValues(alpha: 0.35),
          ),
        ),
      ),
    );
  }
}

class _StepperRow extends StatelessWidget {
  const _StepperRow({
    required this.id,
    required this.p,
    required this.icon,
    required this.label,
    required this.value,
    required this.onMinus,
    required this.onPlus,
    this.onValue,
  });

  final String id;
  final AppColors p;
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final VoidCallback? onValue;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 7, 8, 7),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 17, color: p.slateSecondary),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              label,
              style: T.body(13, p.foreground, weight: FontWeight.w600),
            ),
          ),
          _StepButton(
            key: ValueKey<String>('$id-minus'),
            icon: Icons.remove_rounded,
            semanticsLabel: 'Decrease ${label.toLowerCase()}',
            p: p,
            onTap: onMinus,
          ),
          SizedBox(
            width: 68,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onValue,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(value, style: T.number(13, p.foreground)),
                ),
              ),
            ),
          ),
          _StepButton(
            key: ValueKey<String>('$id-plus'),
            icon: Icons.add_rounded,
            semanticsLabel: 'Increase ${label.toLowerCase()}',
            p: p,
            onTap: onPlus,
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    super.key,
    required this.icon,
    required this.p,
    required this.onTap,
    required this.semanticsLabel,
  });

  final IconData icon;
  final AppColors p;
  final VoidCallback onTap;
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticsLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: p.background.withValues(alpha: p.isDark ? 0.6 : 0.5),
            shape: BoxShape.circle,
            border: Border.all(color: p.hairline),
          ),
          child: Icon(icon, size: 14, color: p.foreground),
        ),
      ),
    );
  }
}
