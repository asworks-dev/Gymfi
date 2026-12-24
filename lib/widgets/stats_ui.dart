// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:math' as math;
import 'dart:ui' show PathMetric, PointerDeviceKind;

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';

/// Surfaces from the Stats reference: a white card with a slate hairline and
/// 28 px corners, sitting on the app background.
Color statsSurface(AppColors p) => p.isDark ? p.subCard : Colors.white;

Color statsLine(AppColors p) => p.isDark ? p.border : const Color(0xFFE2E8F0);

/// The light grey fill the reference uses for inset fields and photo slots.
Color statsInset(AppColors p) => p.isDark ? p.field : const Color(0xFFF1F5F9);

class StatsCard extends StatelessWidget {
  const StatsCard({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.all(16),
    this.gap = 14,
  });

  final List<Widget> children;
  final EdgeInsetsGeometry padding;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: statsSurface(p),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: statsLine(p)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = 0; i < children.length; i++) ...<Widget>[
            children[i],
            if (i < children.length - 1) SizedBox(height: gap),
          ],
        ],
      ),
    );
  }
}

/// The reference's small tracked label: 11 px, extra bold, .1em tracking.
class StatsLabel extends StatelessWidget {
  const StatsLabel(this.text, {super.key, this.color, this.size = 11});

  final String text;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Text(
      text.toUpperCase(),
      style: T.label(size, color ?? p.slateSecondary, spacing: 1.1, weight: FontWeight.w800),
    );
  }
}

/// A 36 px pill. The soft pill is the reference's "Change" button; the
/// outlined one is the "KG" chip in the header.
class StatsPill extends StatelessWidget {
  const StatsPill({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.soft = true,
    this.tooltip,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final bool soft;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final Widget pill = Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Ink(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: soft ? p.primary.withValues(alpha: 0.10) : statsSurface(p),
            borderRadius: BorderRadius.circular(18),
            border: soft ? null : Border.all(color: statsLine(p)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (icon != null) ...<Widget>[
                Icon(icon, size: 15, color: p.primary),
                const SizedBox(width: 6),
              ],
              Text(
                label.toUpperCase(),
                style: T.label(12, p.primary, spacing: 0.3, weight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    );
    if (tooltip == null) return pill;
    return Tooltip(message: tooltip!, child: pill);
  }
}

/// Search field from the reference. [filled] is the gallery variant: a grey
/// inset with no border. The stats variant is white with a hairline.
class StatsSearchField extends StatelessWidget {
  const StatsSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.height = 48,
    this.radius = 16,
    this.filled = false,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final double height;
  final double radius;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: filled ? statsInset(p) : statsSurface(p),
        borderRadius: BorderRadius.circular(radius),
        border: filled ? null : Border.all(color: statsLine(p)),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.search_rounded, size: 18, color: p.slateMuted),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              textInputAction: TextInputAction.search,
              cursorColor: p.primary,
              style: T.body(14, p.foreground, weight: FontWeight.w600),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: hint,
                hintStyle: T.body(14, p.slateMuted, weight: FontWeight.w600),
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (BuildContext context, TextEditingValue value, Widget? _) {
              if (value.text.isEmpty) return const SizedBox.shrink();
              return GestureDetector(
                onTap: () {
                  controller.clear();
                  onChanged('');
                },
                child: Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Icon(Icons.close_rounded, size: 18, color: p.slateMuted),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// The dashed indigo outline around "Add progress photo".
class DashedBorder extends StatelessWidget {
  const DashedBorder({
    super.key,
    required this.child,
    required this.color,
    this.radius = 18,
    this.height,
    this.width = 1.5,
    this.dash = 6,
    this.gap = 4,
  });

  final Widget child;
  final Color color;
  final double radius;
  final double? height;
  final double width;
  final double dash;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedBorderPainter(
        color: color,
        radius: radius,
        width: width,
        dash: dash,
        gap: gap,
      ),
      child: SizedBox(height: height, child: child),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({
    required this.color,
    required this.radius,
    required this.width,
    required this.dash,
    required this.gap,
  });

  final Color color;
  final double radius;
  final double width;
  final double dash;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final RRect rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    ).deflate(width / 2);
    final Path path = Path()..addRRect(rrect);
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    for (final PathMetric metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final double end = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance = end + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) =>
      old.color != color ||
      old.radius != radius ||
      old.width != width ||
      old.dash != dash ||
      old.gap != gap;
}

/// Lets a mouse, trackpad, pen and finger drag the scroll views it wraps.
/// Flutter web leaves the mouse out of its default drag devices, so a
/// left/right drag on the photo pager or the photo strip did nothing there.
class StatsDragScrollBehavior extends MaterialScrollBehavior {
  const StatsDragScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => <PointerDeviceKind>{
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus,
      };
}

/// A sub-page of Stats slides in from the side: 220 ms in, 180 ms out, with an
/// ease-out curve so the page arrives at once instead of drifting.
Route<R> statsPageRoute<R>(Widget page) {
  return PageRouteBuilder<R>(
    transitionDuration: const Duration(milliseconds: 220),
    reverseTransitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (
      BuildContext context,
      Animation<double> animation,
      Animation<double> secondaryAnimation,
    ) =>
        page,
    transitionsBuilder: (
      BuildContext context,
      Animation<double> animation,
      Animation<double> secondaryAnimation,
      Widget child,
    ) {
      final Animation<double> curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.06, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}
