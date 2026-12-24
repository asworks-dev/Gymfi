// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:ui';

/// The bundled body artwork (`lib/data/body_svg*.dart`) stores absolute SVG
/// path data that only uses `M`, `L`, `C` and `Z`. The reference app pulled in
/// `path_drawing` for this; a small parser keeps the port dependency-free
/// while covering every command those assets contain.
final Map<String, Path> _cache = <String, Path>{};

Path svgPath(String data) => _cache.putIfAbsent(data, () => _parse(data));

final RegExp _commands = RegExp(r'([MLCZ])([^MLCZ]*)');
final RegExp _numbers = RegExp(r'-?\d+(?:\.\d+)?(?:[eE][-+]?\d+)?');

Path _parse(String data) {
  final Path path = Path();
  for (final RegExpMatch match in _commands.allMatches(data)) {
    final String command = match.group(1)!;
    final List<double> args = _numbers
        .allMatches(match.group(2)!)
        .map((RegExpMatch number) => double.parse(number.group(0)!))
        .toList(growable: false);
    switch (command) {
      case 'M':
        for (int i = 0; i + 1 < args.length; i += 2) {
          if (i == 0) {
            path.moveTo(args[i], args[i + 1]);
          } else {
            // Extra coordinate pairs after a moveto are implicit linetos.
            path.lineTo(args[i], args[i + 1]);
          }
        }
      case 'L':
        for (int i = 0; i + 1 < args.length; i += 2) {
          path.lineTo(args[i], args[i + 1]);
        }
      case 'C':
        for (int i = 0; i + 5 < args.length; i += 6) {
          path.cubicTo(
            args[i],
            args[i + 1],
            args[i + 2],
            args[i + 3],
            args[i + 4],
            args[i + 5],
          );
        }
      case 'Z':
        path.close();
    }
  }
  return path;
}
