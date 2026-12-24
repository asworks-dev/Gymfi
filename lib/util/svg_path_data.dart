// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:math' as math;
import 'dart:ui';

/// Full SVG path-data parser for the exercise animations.
///
/// The body artwork (`util/svg_path.dart`) only needs `M`, `L`, `C` and `Z`,
/// but the animation files use every command in relative and absolute form
/// (`m l h v c s q t a z`). `path_drawing` covered this in the reference app;
/// this keeps the port dependency-free.
final Map<String, Path> _cache = <String, Path>{};
const int _cacheLimit = 120;

Path svgPathData(String data) {
  final Path? hit = _cache.remove(data);
  if (hit != null) return _cache[data] = hit;
  final Path path = _parse(data);
  _cache[data] = path;
  if (_cache.length > _cacheLimit) _cache.remove(_cache.keys.first);
  return path;
}

final RegExp _token = RegExp(r'[MmLlHhVvCcSsQqTtAaZz]|-?\d*\.?\d+(?:[eE][-+]?\d+)?');

Path _parse(String data) {
  final List<String> tokens = <String>[
    for (final RegExpMatch match in _token.allMatches(data)) match.group(0)!,
  ];
  final Path path = Path();
  int i = 0;
  String command = '';
  double x = 0, y = 0, startX = 0, startY = 0;
  double? cubicX, cubicY, quadX, quadY;

  bool isLetter(String token) => token.length == 1 && RegExp(r'[A-Za-z]').hasMatch(token);
  bool available(int count) => i + count <= tokens.length && !isLetter(tokens[i]);
  double read() => double.parse(tokens[i++]);

  while (i < tokens.length) {
    final int before = i;
    if (isLetter(tokens[i])) {
      command = tokens[i];
      i++;
    } else if (command.isEmpty) {
      i++;
      continue;
    }

    final bool relative = command == command.toLowerCase();
    final String kind = command.toUpperCase();
    final double dx = relative ? x : 0;
    final double dy = relative ? y : 0;

    switch (kind) {
      case 'M':
        if (!available(2)) {
          i = tokens.length;
          break;
        }
        x = read() + dx;
        y = read() + dy;
        path.moveTo(x, y);
        startX = x;
        startY = y;
        // Extra coordinate pairs after a moveto are implicit linetos.
        command = relative ? 'l' : 'L';
        cubicX = cubicY = quadX = quadY = null;
      case 'L':
        if (!available(2)) {
          i = tokens.length;
          break;
        }
        x = read() + dx;
        y = read() + dy;
        path.lineTo(x, y);
        cubicX = cubicY = quadX = quadY = null;
      case 'H':
        if (!available(1)) {
          i = tokens.length;
          break;
        }
        x = read() + (relative ? x : 0);
        path.lineTo(x, y);
        cubicX = cubicY = quadX = quadY = null;
      case 'V':
        if (!available(1)) {
          i = tokens.length;
          break;
        }
        y = read() + (relative ? y : 0);
        path.lineTo(x, y);
        cubicX = cubicY = quadX = quadY = null;
      case 'C':
        if (!available(6)) {
          i = tokens.length;
          break;
        }
        final double x1 = read() + dx, y1 = read() + dy;
        final double x2 = read() + dx, y2 = read() + dy;
        x = read() + dx;
        y = read() + dy;
        path.cubicTo(x1, y1, x2, y2, x, y);
        cubicX = x2;
        cubicY = y2;
        quadX = quadY = null;
      case 'S':
        if (!available(4)) {
          i = tokens.length;
          break;
        }
        final double rx = cubicX == null ? x : 2 * x - cubicX;
        final double ry = cubicY == null ? y : 2 * y - cubicY;
        final double x2 = read() + dx, y2 = read() + dy;
        x = read() + dx;
        y = read() + dy;
        path.cubicTo(rx, ry, x2, y2, x, y);
        cubicX = x2;
        cubicY = y2;
        quadX = quadY = null;
      case 'Q':
        if (!available(4)) {
          i = tokens.length;
          break;
        }
        final double qx = read() + dx, qy = read() + dy;
        x = read() + dx;
        y = read() + dy;
        path.quadraticBezierTo(qx, qy, x, y);
        quadX = qx;
        quadY = qy;
        cubicX = cubicY = null;
      case 'T':
        if (!available(2)) {
          i = tokens.length;
          break;
        }
        final double qx = quadX == null ? x : 2 * x - quadX;
        final double qy = quadY == null ? y : 2 * y - quadY;
        x = read() + dx;
        y = read() + dy;
        path.quadraticBezierTo(qx, qy, x, y);
        quadX = qx;
        quadY = qy;
        cubicX = cubicY = null;
      case 'A':
        if (!available(7)) {
          i = tokens.length;
          break;
        }
        final double rx = read().abs(), ry = read().abs();
        final double rotation = read();
        final bool largeArc = read() != 0;
        final bool clockwise = read() != 0;
        final double ax = read() + dx;
        final double ay = read() + dy;
        if (rx == 0 || ry == 0) {
          path.lineTo(ax, ay);
        } else {
          path.arcToPoint(
            Offset(ax, ay),
            radius: Radius.elliptical(rx, ry),
            rotation: rotation * math.pi / 180,
            largeArc: largeArc,
            clockwise: clockwise,
          );
        }
        x = ax;
        y = ay;
        cubicX = cubicY = quadX = quadY = null;
      case 'Z':
        path.close();
        x = startX;
        y = startY;
        command = '';
        cubicX = cubicY = quadX = quadY = null;
    }

    if (i == before) i++;
  }
  return path;
}
