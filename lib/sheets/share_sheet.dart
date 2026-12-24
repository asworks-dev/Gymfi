// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';

import '../app.dart';
import '../services/file_save.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/dates.dart';
import '../util/profile_photo.dart';
import '../widgets/app_sheet.dart';
import '../widgets/common.dart';
import '../widgets/share_cards.dart';

Future<void> showShareSheet(
  BuildContext context, {
  ShareKind initial = ShareKind.streak,
}) => showAppSheet<void>(
  context: context,
  builder: (BuildContext _) => ShareSheet(initialKind: initial),
);

/// Renders a share card to PNG and saves it through the platform picker, so the
/// same button downloads on web and writes a file on a phone.
class ShareSheet extends StatefulWidget {
  const ShareSheet({super.key, this.initialKind = ShareKind.streak});

  final ShareKind initialKind;

  @override
  State<ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<ShareSheet> {
  late ShareKind _kind = widget.initialKind;
  int _days = 7;
  bool _busy = false;
  String? _message;
  final Map<ShareKind, GlobalKey> _keys = <ShareKind, GlobalKey>{
    for (final ShareKind kind in ShareKind.values) kind: GlobalKey(),
  };

  Future<void> _save() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      // The identity row carries the profile photo; decode it first so the
      // captured PNG never shows an empty circle.
      final Uint8List? avatar = decodeProfilePhoto(
        AppScope.read(context).settings.photo,
      );
      if (avatar != null) {
        await precacheImage(MemoryImage(avatar), context);
      }
      final RenderObject? object = _keys[_kind]!.currentContext
          ?.findRenderObject();
      if (object is! RenderRepaintBoundary) {
        setState(() => _message = 'COULD NOT RENDER THE CARD');
        return;
      }
      final ui.Image image = await object.toImage(pixelRatio: 3);
      if (!mounted) {
        image.dispose();
        return;
      }
      final ByteData? data = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      image.dispose();
      if (!mounted) return;
      if (data == null) {
        setState(() => _message = 'COULD NOT RENDER THE CARD');
        return;
      }
      final String window = _kind == ShareKind.food ? '$_days-days-' : '';
      final bool saved = await saveBytes(
        fileName: 'gymfi-${_kind.name}-$window${dateKeyOf(DateTime.now())}.png',
        bytes: data.buffer.asUint8List(),
        mimeType: 'image/png',
        dialogTitle: 'Save GymFi card',
      );
      if (!mounted) return;
      setState(
        () => _message = saved
            ? 'PNG SAVED — CHECK YOUR FILES OR DOWNLOADS'
            : 'EXPORT CANCELLED',
      );
    } catch (_) {
      if (mounted) setState(() => _message = 'COULD NOT SAVE THE PNG');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final AppColors p = context.palette;
    return SheetFrame(
      title: 'Share',
      subtitle: 'Your cards as a PNG',
      onClose: () => Navigator.of(context).pop(),
      footer: PrimaryButton(
        key: const ValueKey<String>('share-save'),
        label: _busy ? 'Saving…' : 'Save PNG',
        onPressed: _busy ? null : _save,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              for (final ShareKind kind in ShareKind.values) ...<Widget>[
                if (kind != ShareKind.values.first) const SizedBox(width: 8),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() {
                      _kind = kind;
                      _message = null;
                    }),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOut,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _kind == kind ? p.primary : p.subCard,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: _kind == kind ? p.primary : p.hairline,
                        ),
                      ),
                      child: Text(
                        shareKindLabel(kind).toUpperCase(),
                        style: T.label(
                          8.5,
                          _kind == kind ? p.onPrimary : p.slateMuted,
                          spacing: 1.1,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (_kind == ShareKind.food) ...<Widget>[
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                for (final int days in <int>[7, 30]) ...<Widget>[
                  if (days != 7) const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() {
                        _days = days;
                        _message = null;
                      }),
                      child: AnimatedContainer(
                        key: ValueKey<String>('share-range-$days'),
                        duration: const Duration(milliseconds: 160),
                        curve: Curves.easeOut,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _days == days ? p.subCard : p.card,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _days == days ? p.primary : p.hairline,
                          ),
                        ),
                        child: Text(
                          '$days DAYS',
                          style: T.label(
                            8,
                            _days == days ? p.foreground : p.slateMuted,
                            spacing: 1.1,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
          const SizedBox(height: 14),
          Center(
            child: FittedBox(
              fit: BoxFit.contain,
              child: RepaintBoundary(
                key: _keys[_kind],
                child: ShareCard(kind: _kind, state: state, days: _days),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _message ?? 'THE CARD USES YOUR CURRENT COLOURS AND UNITS.',
            textAlign: TextAlign.center,
            style: T.label(7.5, p.slateMuted, spacing: 1.1),
          ),
        ],
      ),
    );
  }
}
