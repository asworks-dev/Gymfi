// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.
// Contains parts adapted from GymMane 2.7.0 (Copyright (C) 2026 InlitX,
// GPL-3.0-only with its section 7(b) attribution term). See CREDITS.md.

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../models/user_settings.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/profile_identity.dart';
import '../util/profile_photo.dart';

/// The identity line at the foot of a share card: profile photo, `@handle` and
/// badge. GymMane 2.7.0 ends its cards with the handle instead of the display
/// name, and the handle keeps the exact case the user typed.
class ShareProfileRow extends StatelessWidget {
  const ShareProfileRow({
    super.key,
    required this.settings,
    this.avatarSize = 26,
    this.handleSize = 9,
    this.trailing,
  });

  final UserSettings settings;
  final double avatarSize;
  final double handleSize;

  /// Optional right-hand note, such as the "Made with GymFi" line.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final Uint8List? photo = decodeProfilePhoto(settings.photo);
    final String handle = profileHandleOf(settings);
    return Row(
      children: <Widget>[
        Container(
          width: avatarSize,
          height: avatarSize,
          padding: EdgeInsets.all(avatarSize * 0.05),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: p.subCard,
            border: Border.all(color: p.border),
          ),
          child: ClipOval(
            child: photo == null
                ? Icon(
                    Icons.person_rounded,
                    size: avatarSize * 0.62,
                    color: p.slateMuted,
                  )
                : Image.memory(photo, fit: BoxFit.cover, gaplessPlayback: true),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Row(
            children: <Widget>[
              Flexible(
                child: Text(
                  '@$handle',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.label(handleSize, p.foreground, spacing: 0.4),
                ),
              ),
              if (settings.badge.isNotEmpty) ...<Widget>[
                const SizedBox(width: 5),
                Icon(
                  Icons.verified_rounded,
                  size: handleSize + 3,
                  color: profileBadgeColor(settings.badge),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...<Widget>[
          const SizedBox(width: 8),
          trailing!,
        ],
      ],
    );
  }
}
