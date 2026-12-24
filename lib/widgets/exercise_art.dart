// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.
// Contains parts adapted from GymMane 2.7.0 (Copyright (C) 2026 InlitX,
// GPL-3.0-only with its section 7(b) attribution term). See CREDITS.md.

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../util/svg_path_data.dart';

/// Animated exercise demonstration, ported from GymMane 2.7.0.
///
/// Each asset is a list of SVG paths, one per key frame. The painter shows a
/// still frame until [live] is true, then cross-fades between frames the same
/// way the reference does.
class ExerciseArtData {
  const ExerciseArtData(this.frames, this.bounds);

  final List<Path> frames;
  final Rect bounds;
}

const int _cacheLimit = 60;
final Map<String, ExerciseArtData> _cache = <String, ExerciseArtData>{};
final Map<String, Future<ExerciseArtData>> _pending = <String, Future<ExerciseArtData>>{};

ExerciseArtData _parseArt(String raw) {
  final List<String> lines = <String>[
    for (final String line in raw.split('\n'))
      if (line.trim().isNotEmpty) line.trim(),
  ];
  final List<Path> frames = <Path>[
    for (final String line in lines) svgPathData(line)..fillType = PathFillType.evenOdd,
  ];
  Rect bounds = frames.first.getBounds();
  for (final Path frame in frames.skip(1)) {
    bounds = bounds.expandToInclude(frame.getBounds());
  }
  return ExerciseArtData(frames, bounds);
}

Future<ExerciseArtData> loadExerciseArt(String slug) {
  final ExerciseArtData? hit = _cache.remove(slug);
  if (hit != null) return Future<ExerciseArtData>.value(_cache[slug] = hit);
  return _pending.putIfAbsent(slug, () async {
    try {
      final String raw = await rootBundle.loadString('assets/art/$slug.txt');
      final ExerciseArtData data = _parseArt(raw);
      _cache[slug] = data;
      if (_cache.length > _cacheLimit) _cache.remove(_cache.keys.first);
      return data;
    } finally {
      _pending.remove(slug);
    }
  });
}

class ExerciseArt extends StatefulWidget {
  const ExerciseArt({
    super.key,
    required this.slug,
    this.height = 170,
    this.radius = 20,
    this.live = false,
    this.icon,
  });

  final String slug;
  final double height;
  final double radius;
  final bool live;
  final IconData? icon;

  @override
  State<ExerciseArt> createState() => _ExerciseArtState();
}

class _ExerciseArtState extends State<ExerciseArt> with SingleTickerProviderStateMixin {
  static const Duration _cycle = Duration(milliseconds: 1560);

  AnimationController? _controller;
  ExerciseArtData? _art;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void didUpdateWidget(ExerciseArt old) {
    super.didUpdateWidget(old);
    if (old.slug != widget.slug) {
      _art = null;
      _failed = false;
      _fetch();
    }
    if (old.live != widget.live) _sync();
  }

  Future<void> _fetch() async {
    if (widget.slug.isEmpty) return;
    final String slug = widget.slug;
    try {
      final ExerciseArtData data = await loadExerciseArt(slug);
      if (!mounted || slug != widget.slug) return;
      setState(() {
        _art = data;
        _sync();
      });
    } catch (_) {
      if (mounted && slug == widget.slug) setState(() => _failed = true);
    }
  }

  void _sync() {
    if (widget.live && (_art?.frames.length ?? 0) > 1) {
      final AnimationController controller =
          _controller ??= AnimationController(vsync: this, duration: _cycle);
      if (!controller.isAnimating) controller.repeat();
    } else {
      _controller?.stop();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final ExerciseArtData? art = _art;
    final AnimationController? controller = _controller;

    Widget child;
    if (widget.slug.isEmpty || _failed) {
      child = _fallback(p);
    } else if (art == null || art.frames.isEmpty) {
      child = Center(
        child: SizedBox(
          width: widget.height * 0.22,
          height: widget.height * 0.22,
          child: CircularProgressIndicator(strokeWidth: 2, color: p.hairline),
        ),
      );
    } else if (widget.live && art.frames.length > 1 && controller != null) {
      // The controller exists only after the first live sync; a live build can
      // reach here before it does, so the still frame covers that frame.
      child = RepaintBoundary(
        child: CustomPaint(
          painter: _ArtPainter(art, p.foreground.withValues(alpha: 0.82), controller),
          size: Size.infinite,
        ),
      );
    } else {
      child = RepaintBoundary(
        child: CustomPaint(
          painter: _ArtPainter(art, p.foreground.withValues(alpha: 0.82), null),
          size: Size.infinite,
        ),
      );
    }

    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        color: p.subCard,
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border.all(color: p.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }

  Widget _fallback(AppColors p) => Center(
        child: Icon(
          widget.icon ?? Icons.fitness_center_rounded,
          size: widget.height * 0.32,
          color: p.foreground.withValues(alpha: 0.12),
        ),
      );
}

class _ArtPainter extends CustomPainter {
  _ArtPainter(this.art, this.color, this.animation) : super(repaint: animation);

  final ExerciseArtData art;
  final Color color;
  final Animation<double>? animation;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect bounds = art.bounds;
    if (bounds.isEmpty || size.isEmpty) return;
    final double pad = size.shortestSide * 0.08;
    final double scale = math.min(
      (size.width - pad * 2) / bounds.width,
      (size.height - pad * 2) / bounds.height,
    );
    if (scale <= 0) return;

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    canvas.translate(-bounds.center.dx, -bounds.center.dy);

    final int count = art.frames.length;
    final Animation<double>? animation = this.animation;
    if (count < 2 || animation == null) {
      _draw(canvas, art.frames.first, 1);
      canvas.restore();
      return;
    }

    final double t = animation.value;
    final int steps = (count - 1) * 2;
    final double pos = t * steps;
    final int step = pos.floor() % steps;
    final double f = pos - pos.floor();
    final bool ascending = step < count - 1;
    final int from = ascending ? step : steps - step;
    final int to = ascending ? from + 1 : from - 1;
    final double blend = f < 0.72
        ? 0
        : Curves.easeInOut.transform(((f - 0.72) / 0.28).clamp(0.0, 1.0));

    _draw(canvas, art.frames[from], 1 - blend);
    if (blend > 0) _draw(canvas, art.frames[to], blend);
    canvas.restore();
  }

  void _draw(Canvas canvas, Path path, double opacity) {
    if (opacity <= 0.01) return;
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: opacity)
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(_ArtPainter old) =>
      old.art != art || old.color != color || old.animation != animation;
}
