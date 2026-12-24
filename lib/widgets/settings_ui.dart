// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.
// Contains parts adapted from GymMane 2.7.0 (Copyright (C) 2026 InlitX,
// GPL-3.0-only with its section 7(b) attribution term). See CREDITS.md.

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import 'common.dart';

/// One independent settings card. Each strip owns its surface, so the page
/// reads as a stack of separate choices instead of one connected list.
class SettingsStrip extends StatelessWidget {
  const SettingsStrip({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.value,
    this.trailing,
    this.tint,
    this.onTap,
    this.onInfo,
    this.infoKey,
    this.infoTooltip = 'Privacy and data use',
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? value;
  final Widget? trailing;
  final Color? tint;
  final VoidCallback? onTap;

  /// Opens the provider's data-use help without opening the key form.
  final VoidCallback? onInfo;
  final Key? infoKey;
  final String infoTooltip;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final Color color = tint ?? p.primary;
    final Widget row = Padding(
      padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.body(14.5, p.foreground, weight: FontWeight.w700),
                ),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.label(7.2, p.slateMuted, spacing: 0.7),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (onInfo != null) ...<Widget>[
            IconButton(
              key: infoKey,
              tooltip: infoTooltip,
              onPressed: onInfo,
              visualDensity: VisualDensity.compact,
              iconSize: 18,
              color: p.slateMuted,
              icon: const Icon(Icons.help_outline_rounded),
            ),
            const SizedBox(width: 2),
          ],
          if (trailing != null)
            trailing!
          else if (value != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  value!,
                  style: T.body(12.5, p.foreground, weight: FontWeight.w700),
                ),
                if (onTap != null) ...<Widget>[
                  const SizedBox(width: 2),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 17,
                    color: p.slateMuted,
                  ),
                ],
              ],
            )
          else if (onTap != null)
            Icon(Icons.chevron_right_rounded, size: 17, color: p.slateMuted),
        ],
      ),
    );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: p.isDark ? p.subCard : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.border),
        boxShadow: p.isDark
            ? null
            : const <BoxShadow>[
                BoxShadow(
                  color: Color(0x0A0F172A),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(onTap: onTap, child: row),
      ),
    );
  }
}

class SettingsSectionLabel extends StatelessWidget {
  const SettingsSectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
      child: Text(
        text.toUpperCase(),
        style: T.label(9, p.slateMuted, spacing: 2.0),
      ),
    );
  }
}

class SettingsStatusPill extends StatelessWidget {
  const SettingsStatusPill({
    super.key,
    required this.text,
    required this.color,
  });

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Text(text.toUpperCase(), style: T.label(6.8, color, spacing: 0.7)),
    );
  }
}

class SettingsSegmented extends StatelessWidget {
  const SettingsSegmented({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.expand = false,
  });

  final String value;
  final Map<String, String> options;
  final ValueChanged<String> onChanged;

  /// True makes the track fill its row and every option share the width, so a
  /// two-choice control has no empty tail.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final List<Widget> cells = <Widget>[
      for (final MapEntry<String, String> entry in options.entries)
        _option(context, p, entry.key, entry.value),
    ];
    return Container(
      width: expand ? double.infinity : null,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: p.background.withValues(alpha: p.isDark ? 0.55 : 0.7),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.hairline),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        children: <Widget>[
          for (int i = 0; i < cells.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: 3),
            if (expand) Expanded(child: cells[i]) else cells[i],
          ],
        ],
      ),
    );
  }

  Widget _option(BuildContext context, AppColors p, String key, String label) {
    final bool selected = value == key;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(key),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? p.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text(
            label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: T.label(
              7.5,
              selected ? p.onPrimary : p.slateMuted,
              spacing: 0.9,
            ),
          ),
        ),
      ),
    );
  }
}

class SettingsThemeSwitch extends StatelessWidget {
  const SettingsThemeSwitch({
    super.key,
    required this.dark,
    required this.onChanged,
  });

  final bool dark;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Container(
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        color: p.background.withValues(alpha: p.isDark ? 0.55 : 0.7),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _option(
            key: const ValueKey<String>('settings-theme-light'),
            p: p,
            label: 'Light',
            icon: Icons.light_mode_rounded,
            active: !dark,
            onTap: () => onChanged(false),
          ),
          _option(
            key: const ValueKey<String>('settings-theme-dark'),
            p: p,
            label: 'Dark',
            icon: Icons.dark_mode_rounded,
            active: dark,
            onTap: () => onChanged(true),
          ),
        ],
      ),
    );
  }

  Widget _option({
    required Key key,
    required AppColors p,
    required String label,
    required IconData icon,
    required bool active,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      selected: active,
      label: '$label theme',
      child: GestureDetector(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: active ? p.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 11, color: active ? p.onPrimary : p.slateMuted),
              const SizedBox(width: 4),
              Text(
                label.toUpperCase(),
                style: T.label(
                  6.8,
                  active ? p.onPrimary : p.slateMuted,
                  spacing: 0.7,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Back button, eyebrow and title for a settings sub-page.
class SettingsSubpageHeader extends StatelessWidget {
  const SettingsSubpageHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.onBack,
  });

  final String eyebrow;
  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Row(
        children: <Widget>[
          GestureDetector(
            key: const ValueKey<String>('settings-subpage-back'),
            behavior: HitTestBehavior.opaque,
            onTap: onBack,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: p.subCard,
                shape: BoxShape.circle,
                border: Border.all(color: p.border),
              ),
              child: Icon(
                Icons.chevron_left_rounded,
                size: 22,
                color: p.foreground,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  eyebrow.toUpperCase(),
                  style: T.label(7.5, p.slateMuted, spacing: 1.8),
                ),
                const SizedBox(height: 2),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.display(26, p.foreground, spacing: -0.8),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text('GYM', style: T.label(9, p.foreground, spacing: 1.2)),
              Text('FI', style: T.label(9, p.primary, spacing: 1.2)),
            ],
          ),
        ],
      ),
    );
  }
}

/// A brand-gradient hero used at the top of the API keys and Data pages.
class SettingsGlowCard extends StatelessWidget {
  const SettingsGlowCard({
    super.key,
    required this.icon,
    required this.eyebrow,
    required this.title,
    required this.body,
    this.footer,
  });

  final IconData icon;
  final String eyebrow;
  final String title;
  final String body;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0xFF312E81),
            Color(0xFF4F46E5),
            Color(0xFF0EA5E9),
          ],
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x2E4F46E5),
            blurRadius: 30,
            offset: Offset(0, 14),
          ),
        ],
      ),
      child: Stack(
        children: <Widget>[
          Positioned(
            right: -22,
            bottom: -26,
            child: Icon(
              icon,
              size: 150,
              color: Colors.white.withValues(alpha: 0.07),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.16),
                        ),
                      ),
                      child: Icon(icon, size: 19, color: Colors.white),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.18),
                        ),
                      ),
                      child: Text(
                        eyebrow.toUpperCase(),
                        style: T.label(6.8, Colors.white, spacing: 1.0),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(title, style: T.display(21, Colors.white, spacing: -0.6)),
                const SizedBox(height: 6),
                Text(
                  body,
                  style: T.body(
                    12.5,
                    Colors.white.withValues(alpha: 0.80),
                    height: 1.45,
                  ),
                ),
                if (footer != null) ...<Widget>[
                  const SizedBox(height: 14),
                  footer!,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SettingsInfoNote extends StatelessWidget {
  const SettingsInfoNote({super.key, required this.text, this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
      decoration: BoxDecoration(
        color: p.subCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.hairline),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon ?? Icons.lock_outline_rounded, size: 15, color: p.primary),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: T.body(11.5, p.slateSecondary, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}

class SettingsCover extends StatelessWidget {
  const SettingsCover({
    super.key,
    required this.height,
    required this.borderRadius,
    this.image,
    this.watermark = false,
  });

  final Uint8List? image;
  final double height;
  final BorderRadius borderRadius;
  final bool watermark;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final List<Color> colors = p.isDark
        ? const <Color>[Color(0xFF0B1020), Color(0xFF312E81), Color(0xFF155E75)]
        : const <Color>[
            Color(0xFF312E81),
            Color(0xFF4F46E5),
            Color(0xFF0EA5E9),
          ];
    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: colors,
                ),
              ),
            ),
            if (image == null) const CustomPaint(painter: _CoverLinesPainter()),
            if (image != null)
              Image.memory(image!, fit: BoxFit.cover, gaplessPlayback: true),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    Colors.black.withValues(alpha: 0.18),
                    Colors.black.withValues(alpha: 0.0),
                    Colors.black.withValues(alpha: 0.42),
                  ],
                  stops: const <double>[0, 0.45, 1],
                ),
              ),
            ),
            if (watermark)
              Positioned(
                right: 20,
                bottom: 42,
                child: Text(
                  'GYMFI',
                  style: T.display(
                    48,
                    Colors.white.withValues(alpha: 0.15),
                    spacing: -3.0,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CoverLinesPainter extends CustomPainter {
  const _CoverLinesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.055)
      ..strokeWidth = 1;
    for (double x = -size.height; x < size.width; x += 34) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class SettingsAvatar extends StatelessWidget {
  const SettingsAvatar({
    super.key,
    required this.size,
    this.image,
    this.onTap,
    this.showCameraBadge = false,
  });

  final Uint8List? image;
  final double size;
  final VoidCallback? onTap;
  final bool showCameraBadge;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final double badge = size * 0.30;
    final Widget avatar = SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned.fill(
            child: Container(
              padding: EdgeInsets.all(size * 0.045),
              decoration: BoxDecoration(
                color: p.background,
                shape: BoxShape.circle,
              ),
              child: ClipOval(
                child: Container(
                  color: p.subCard,
                  child: image == null
                      ? Icon(
                          Icons.person_rounded,
                          size: size * 0.40,
                          color: p.slateMuted,
                        )
                      : Image.memory(
                          image!,
                          fit: BoxFit.cover,
                          gaplessPlayback: true,
                        ),
                ),
              ),
            ),
          ),
          if (showCameraBadge)
            Positioned(
              right: 0,
              bottom: size * 0.02,
              child: Container(
                width: badge,
                height: badge,
                decoration: BoxDecoration(
                  color: p.primary,
                  shape: BoxShape.circle,
                  border: Border.all(color: p.background, width: 2.2),
                ),
                child: Icon(
                  Icons.photo_camera_rounded,
                  size: badge * 0.48,
                  color: p.onPrimary,
                ),
              ),
            ),
        ],
      ),
    );
    return Semantics(
      image: true,
      button: onTap != null,
      label: onTap == null ? 'Profile photo' : 'Change profile photo',
      child: onTap == null
          ? avatar
          : GestureDetector(onTap: onTap, child: avatar),
    );
  }
}

/// Calories and protein together, with the suggested targets inside the same
/// section. The profile editor and the daily fuel sheet both use it.
class DailyFuelFields extends StatelessWidget {
  const DailyFuelFields({
    super.key,
    required this.calories,
    required this.protein,
    required this.suggestedCalories,
    required this.suggestedProtein,
    required this.suggestionLabel,
    required this.onUseSuggested,
    this.error,
  });

  final TextEditingController calories;
  final TextEditingController protein;
  final int suggestedCalories;
  final int suggestedProtein;
  final String suggestionLabel;
  final VoidCallback onUseSuggested;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const FieldLabel('Calories'),
                  const SizedBox(height: 6),
                  AppField(
                    key: const ValueKey<String>('daily-fuel-calories'),
                    controller: calories,
                    keyboardType: TextInputType.number,
                    fontSize: 17,
                    suffix: _FieldSuffix(text: 'kcal', color: p.slateMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const FieldLabel('Protein (g)'),
                  const SizedBox(height: 6),
                  AppField(
                    key: const ValueKey<String>('daily-fuel-protein'),
                    controller: protein,
                    keyboardType: TextInputType.number,
                    fontSize: 17,
                    suffix: _FieldSuffix(text: 'g', color: p.slateMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (error != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(error!, style: T.label(7.5, p.danger, spacing: 0.3)),
        ],
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 6, 8, 12),
          decoration: BoxDecoration(
            color: p.primary.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.primary.withValues(alpha: 0.14)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // The label and the action share a row, so the numbers below get
              // the whole width instead of wrapping beside the button.
              Row(
                children: <Widget>[
                  Icon(Icons.auto_fix_high_rounded, size: 16, color: p.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'SUGGESTED TARGETS',
                      style: T.label(7.2, p.primary, spacing: 1.0),
                    ),
                  ),
                  TextButton(
                    key: const ValueKey<String>('daily-fuel-suggested'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: onUseSuggested,
                    child: Text(
                      'USE',
                      style: T.label(8, p.primary, spacing: 1.1),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(left: 24, right: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '$suggestedCalories kcal · $suggestedProtein g',
                      style: T.body(
                        13,
                        p.foreground,
                        weight: FontWeight.w700,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      suggestionLabel,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: T.label(7, p.slateMuted, spacing: 0.8),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FieldSuffix extends StatelessWidget {
  const _FieldSuffix({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 14),
      child: Center(
        widthFactor: 1,
        child: Text(text.toUpperCase(), style: T.label(8, color, spacing: 0.8)),
      ),
    );
  }
}
