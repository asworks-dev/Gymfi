// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';

/// Frosted glass card — the Flutter equivalent of
/// `bg-white/60 dark:bg-black/40 backdrop-blur-3xl rounded-[40px] border`.
class GymCard extends StatelessWidget {
  const GymCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.radius = 24,
    this.color,
    this.borderColor,
    this.blur = true,
    this.shadows,
    this.borderWidth = 1,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;
  final Color? borderColor;
  final bool blur;
  final List<BoxShadow>? shadows;
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final BorderRadius shape = BorderRadius.circular(radius);
    final Widget surface = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? p.card,
        borderRadius: shape,
        border: Border.all(color: borderColor ?? p.border, width: borderWidth),
        boxShadow: shadows ?? softShadow,
      ),
      child: child,
    );
    if (!blur) return surface;
    return ClipRRect(
      borderRadius: shape,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: surface,
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(
    this.text, {
    super.key,
    this.icon,
    this.color,
    this.fontSize = 10,
    this.spacing = 1.8,
    this.padding = EdgeInsets.zero,
  });

  final String text;
  final IconData? icon;
  final Color? color;
  final double fontSize;
  final double spacing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final Color tint = color ?? p.slateMuted;
    return Padding(
      padding: padding,
      // A Wrap lets a large OS text scale put the word on a second line
      // instead of drawing a `RenderFlex overflowed` stripe.
      child: Wrap(
        spacing: 8,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          if (icon != null) Icon(icon, size: fontSize + 4, color: tint),
          Text(
            text.toUpperCase(),
            softWrap: true,
            style: T.label(fontSize, tint, spacing: spacing),
          ),
        ],
      ),
    );
  }
}

/// Small uppercase caption used above inputs.
class FieldLabel extends StatelessWidget {
  const FieldLabel(
    this.text, {
    super.key,
    this.color,
    this.padding = const EdgeInsets.only(left: 4),
  });

  final String text;
  final Color? color;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Padding(
      padding: padding,
      child: Text(
        text.toUpperCase(),
        style: T.label(9, color ?? p.slateMuted, spacing: 1.6),
      ),
    );
  }
}

class AppField extends StatelessWidget {
  const AppField({
    super.key,
    required this.controller,
    this.hint,
    this.keyboardType,
    this.maxLines = 1,
    this.minLines,
    this.autofocus = false,
    this.obscureText = false,
    this.onChanged,
    this.onSubmitted,
    this.textAlign = TextAlign.start,
    this.suffix,
    this.prefix,
    this.fontSize = 16,
    this.fillColor,
    this.radius = 20,
    this.inputFormatters,
    this.textCapitalization = TextCapitalization.none,
    this.focusNode,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
  });

  final TextEditingController controller;
  final String? hint;
  final TextInputType? keyboardType;
  final int maxLines;

  /// Start height. With [maxLines] above it, the field grows as the user types.
  final int? minLines;
  final bool autofocus;
  final bool obscureText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextAlign textAlign;
  final Widget? suffix;
  final Widget? prefix;
  final double fontSize;
  final Color? fillColor;
  final double radius;
  final List<TextInputFormatter>? inputFormatters;
  final TextCapitalization textCapitalization;
  final FocusNode? focusNode;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final BorderRadius shape = BorderRadius.circular(radius);
    return TextField(
      controller: controller,
      focusNode: focusNode,
      keyboardType: keyboardType,
      maxLines: maxLines,
      minLines: minLines,
      autofocus: autofocus,
      obscureText: obscureText,
      enableSuggestions: !obscureText,
      autocorrect: !obscureText,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      textAlign: textAlign,
      inputFormatters: inputFormatters,
      textCapitalization: textCapitalization,
      cursorColor: p.primary,
      style: T.title(fontSize, p.foreground, spacing: -0.2),
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: fillColor ?? (p.isDark ? p.subCard : p.field),
        hintText: hint,
        hintStyle: T.body(fontSize, p.slateMuted, weight: FontWeight.w600),
        prefixIcon: prefix,
        suffixIcon: suffix,
        contentPadding: padding,
        border: OutlineInputBorder(
          borderRadius: shape,
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: shape,
          borderSide: BorderSide(
            color: p.isDark ? const Color(0x33FFFFFF) : p.hairline,
            width: 1.5,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: shape,
          borderSide: BorderSide(
            color: p.primary.withValues(alpha: 0.55),
            width: 2,
          ),
        ),
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.height = 60,
    this.icon,
    this.radius = 24,
    this.fontSize = 12,
    this.spacing = 2,
  });

  final String label;
  final VoidCallback? onPressed;
  final double height;
  final IconData? icon;
  final double radius;
  final double fontSize;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final bool enabled = onPressed != null;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: enabled ? 1 : 0.45,
      child: Container(
        height: height,
        width: double.infinity,
        decoration: BoxDecoration(
          color: p.primary,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(
            color: p.onPrimary.withValues(alpha: 0.22),
            width: 1.2,
          ),
          boxShadow: enabled
              ? <BoxShadow>[
                  BoxShadow(
                    color: p.primary.withValues(alpha: 0.28),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(radius),
            onTap: onPressed,
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (icon != null) ...<Widget>[
                    Icon(icon, size: 18, color: p.onPrimary),
                    const SizedBox(width: 10),
                  ],
                  Text(
                    label.toUpperCase(),
                    style: T.label(fontSize, p.onPrimary, spacing: spacing),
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

class GlassButton extends StatelessWidget {
  const GlassButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.height = 56,
    this.radius = 20,
    this.color,
    this.textColor,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;
  final double radius;
  final Color? color;
  final Color? textColor;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final Color tint = textColor ?? p.slateSecondary;
    final bool enabled = onPressed != null;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: enabled ? 1 : 0.45,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(radius),
            onTap: onPressed,
            child: Ink(
              decoration: BoxDecoration(
                color: color ?? p.card,
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(color: p.border, width: 1.5),
              ),
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (icon != null) ...<Widget>[
                      Icon(icon, size: 16, color: tint),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      label.toUpperCase(),
                      style: T.label(10, tint, spacing: 1.6),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ChipButton extends StatelessWidget {
  const ChipButton({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Ink(
          padding: padding,
          decoration: BoxDecoration(
            color: active ? p.primary : (p.isDark ? p.subCard : Colors.white),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: active ? p.primary : p.hairline),
          ),
          child: Text(
            label.toUpperCase(),
            style: T.label(
              9.5,
              active ? p.onPrimary : p.slateMuted,
              spacing: 1.4,
            ),
          ),
        ),
      ),
    );
  }
}

class PillTag extends StatelessWidget {
  const PillTag({
    super.key,
    required this.text,
    this.color,
    this.background,
    this.icon,
    this.fontSize = 9,
  });

  final String text;
  final Color? color;
  final Color? background;
  final IconData? icon;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final Color tint = color ?? p.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background ?? tint.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tint.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: fontSize + 1, color: tint),
            const SizedBox(width: 4),
          ],
          Text(
            text.toUpperCase(),
            style: T.label(fontSize, tint, spacing: 1.1),
          ),
        ],
      ),
    );
  }
}

class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 42,
    this.iconSize = 20,
    this.background,
    this.color,
    this.tooltip,
    this.radius = 15,
    this.border = true,
    this.dot = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final double iconSize;
  final Color? background;
  final Color? color;
  final String? tooltip;
  final double radius;
  final bool border;

  /// A small warning dot in the corner, used when a backup is overdue.
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final Widget button = Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: onTap,
        child: Ink(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: background ?? p.card,
            borderRadius: BorderRadius.circular(radius),
            border: border ? Border.all(color: p.border) : null,
          ),
          child: Stack(
            fit: StackFit.expand,
            alignment: Alignment.center,
            children: <Widget>[
              Center(
                child: Icon(
                  icon,
                  size: iconSize,
                  color: color ?? p.slateSecondary,
                ),
              ),
              if (dot)
                Align(
                  alignment: const Alignment(0.72, -0.72),
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: p.chartOrange,
                      shape: BoxShape.circle,
                      border: Border.all(color: p.card, width: 1.4),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.text,
    this.padding = const EdgeInsets.symmetric(vertical: 56),
    this.action,
  });

  final IconData icon;
  final String text;
  final EdgeInsetsGeometry padding;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Padding(
      padding: padding,
      child: Column(
        children: <Widget>[
          Icon(icon, size: 52, color: p.foreground.withValues(alpha: 0.06)),
          const SizedBox(height: 18),
          Text(
            text.toUpperCase(),
            textAlign: TextAlign.center,
            style: T.label(10, p.slateMuted, spacing: 1.8),
          ),
          if (action != null) ...<Widget>[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }
}

class MacroTile extends StatelessWidget {
  const MacroTile({
    super.key,
    required this.label,
    required this.value,
    this.color,
    this.align = CrossAxisAlignment.center,
    this.fontSize = 14,
  });

  final String label;
  final String value;
  final Color? color;
  final CrossAxisAlignment align;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Column(
      crossAxisAlignment: align,
      children: <Widget>[
        Text(
          label.toUpperCase(),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: T.label(8, p.slateSecondary, spacing: 1.3),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value, style: T.number(fontSize, color ?? p.foreground)),
        ),
      ],
    );
  }
}

/// Constrains page content to the web app's `max-w-xl` column.
class CenteredBody extends StatelessWidget {
  const CenteredBody({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    // heightFactor keeps the column at its natural height even when the parent
    // offers full screen height (Scaffold's bottomNavigationBar would otherwise
    // stretch this Center to the whole viewport).
    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 576),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Shows a snackbar styled like the web app's alerts.
void showToast(BuildContext context, String message) {
  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      content: Text(message.toUpperCase()),
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      duration: const Duration(seconds: 3),
    ),
  );
}
