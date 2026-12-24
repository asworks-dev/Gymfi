// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models/progress_photo.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';

/// One photo from the user's progress vault, with the broken-file fallback the
/// rest of the app uses.
///
/// The default fit is [BoxFit.contain]: the whole photo shows inside the frame,
/// so a tall or wide shot is never cropped or stretched. The page shows through
/// the space the photo does not cover — never a coloured letterbox.
class ProgressPhotoImage extends StatelessWidget {
  const ProgressPhotoImage({
    super.key,
    required this.photo,
    this.fit = BoxFit.contain,
    this.radius = 0,
  });

  final ProgressPhoto photo;
  final BoxFit fit;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final AppState state = AppScope.of(context);
    final Widget missing = Center(
      child: Icon(Icons.broken_image_rounded, size: 22, color: p.slateMuted),
    );
    // A restored record can keep its date and note while its image file is
    // gone. FileImage('') would throw before the error builder can run.
    if (photo.imageUrl.trim().isEmpty) {
      return radius <= 0
          ? missing
          : ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: missing,
            );
    }
    final Widget image = Image(
      image: state.imageFor(photo),
      fit: fit,
      gaplessPlayback: true,
      errorBuilder: (BuildContext context, Object error, StackTrace? stack) {
        return Center(
          child: Icon(
            Icons.broken_image_rounded,
            size: 22,
            color: p.slateMuted,
          ),
        );
      },
    );
    if (radius <= 0) return image;
    return ClipRRect(borderRadius: BorderRadius.circular(radius), child: image);
  }
}
