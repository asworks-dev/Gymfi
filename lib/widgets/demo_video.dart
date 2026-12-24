// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import 'demo_source_io.dart' if (dart.library.js_interop) 'demo_source_web.dart';

/// Plays the video the user attached to a custom exercise, muted and looping
/// like the library animations. Tapping the clip pauses and resumes it.
class DemoVideo extends StatefulWidget {
  const DemoVideo({
    super.key,
    required this.src,
    this.height = 200,
    this.radius = 18,
  });

  final String src;
  final double height;
  final double radius;

  @override
  State<DemoVideo> createState() => _DemoVideoState();
}

class _DemoVideoState extends State<DemoVideo> {
  VideoPlayerController? _controller;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final VideoPlayerController controller = demoVideoController(widget.src);
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(0);
      if (!mounted) {
        await controller.dispose();
        return;
      }
      await controller.play();
      setState(() => _controller = controller);
    } catch (_) {
      await controller.dispose();
      if (mounted) setState(() => _failed = true);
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
    final VideoPlayerController? controller = _controller;
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: SizedBox(
        width: double.infinity,
        height: widget.height,
        child: controller == null
            ? Container(
                color: p.isDark ? p.subCard : const Color(0xFF0F172A),
                alignment: Alignment.center,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      _failed
                          ? Icons.videocam_off_rounded
                          : Icons.play_circle_outline_rounded,
                      size: 30,
                      color: p.onPrimary,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _failed ? 'VIDEO CANNOT PLAY HERE' : 'LOADING VIDEO',
                      style: T.label(8, p.onPrimary, spacing: 1.2),
                    ),
                  ],
                ),
              )
            : GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (controller.value.isPlaying) {
                    controller.pause();
                  } else {
                    controller.play();
                  }
                  setState(() {});
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    FittedBox(
                      fit: BoxFit.cover,
                      clipBehavior: Clip.hardEdge,
                      child: SizedBox(
                        width: controller.value.size.width,
                        height: controller.value.size.height,
                        child: VideoPlayer(controller),
                      ),
                    ),
                    Positioned(
                      left: 10,
                      top: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: p.overlay,
                          borderRadius: BorderRadius.circular(100),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.videocam_rounded,
                              size: 12,
                              color: p.onPrimary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'DEMO VIDEO',
                              style: T.label(6.5, p.onPrimary, spacing: 1),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (!controller.value.isPlaying)
                      Center(
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: p.overlay,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.play_arrow_rounded,
                            size: 26,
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
