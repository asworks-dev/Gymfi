// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/units.dart';
import 'common.dart';

/// Number dialogs shared by onboarding and Settings. Each returns a canonical
/// value (`cm` for height, `kg` for weight) or null when cancelled.
Future<int?> showIntDialog(
  BuildContext context, {
  required String title,
  required int value,
  required int min,
  required int max,
  String? suffix,
}) {
  return showDialog<int>(
    context: context,
    builder: (BuildContext dialogContext) => _ControllerHost(
      initial: <String>['$value'],
      builder:
          (BuildContext dialogContext, List<TextEditingController> fields) {
            final AppColors p = dialogContext.palette;
            final TextEditingController controller = fields.first;
            return AlertDialog(
              backgroundColor: p.sheet,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
              title: Text(title.toUpperCase(), style: T.title(17, p.foreground)),
              content: AppField(
                controller: controller,
                autofocus: true,
                keyboardType: TextInputType.number,
                suffix: suffix == null
                    ? null
                    : Padding(
                        padding: const EdgeInsets.only(right: 14),
                        // heightFactor keeps the chip one line tall. Without
                        // it, a dialog gives the slot all the height and the
                        // field grows to the whole screen.
                        child: Center(
                          widthFactor: 1,
                          heightFactor: 1,
                          child: Text(
                            suffix.toUpperCase(),
                            style: T.label(9, p.slateMuted, spacing: 1.2),
                          ),
                        ),
                      ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(
                    'CANCEL',
                    style: T.label(9, p.slateMuted, spacing: 1.2),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    final int? parsed = int.tryParse(controller.text.trim());
                    if (parsed != null) {
                      Navigator.of(
                        dialogContext,
                      ).pop(parsed.clamp(min, max).toInt());
                    }
                  },
                  child: Text('SAVE', style: T.label(9, p.primary, spacing: 1.2)),
                ),
              ],
            );
          },
    ),
  );
}

Future<double?> showHeightDialog(
  BuildContext context, {
  required double heightCm,
  required String unit,
}) {
  final bool metric = normaliseUnit(unit) == 'kg';
  return showDialog<double>(
    context: context,
    builder: (BuildContext dialogContext) => _ControllerHost(
      initial: metric
          ? <String>[heightCm.round().toString()]
          : <String>[
              (heightCm / 2.54 ~/ 12).toString(),
              ((heightCm / 2.54) % 12).round().toString(),
            ],
      builder:
          (BuildContext dialogContext, List<TextEditingController> fields) {
            final AppColors p = dialogContext.palette;
            final TextEditingController first = fields.first;
            final TextEditingController second = fields.last;
            return AlertDialog(
              backgroundColor: p.sheet,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
              title: Text('HEIGHT', style: T.title(17, p.foreground)),
              content: metric
                  ? AppField(
                      controller: first,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      hint: '175',
                      suffix: Padding(
                        padding: const EdgeInsets.only(right: 14),
                        child: Center(
                          widthFactor: 1,
                          heightFactor: 1,
                          child: Text(
                            'CM',
                            style: T.label(9, p.slateMuted, spacing: 1.2),
                          ),
                        ),
                      ),
                    )
                  : Row(
                      children: <Widget>[
                        Expanded(
                          child: AppField(
                            controller: first,
                            autofocus: true,
                            keyboardType: TextInputType.number,
                            hint: '5',
                            suffix: Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: Center(
                                widthFactor: 1,
                                heightFactor: 1,
                                child: Text(
                                  'FT',
                                  style: T.label(
                                    9,
                                    p.slateMuted,
                                    spacing: 1.2,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: AppField(
                            controller: second,
                            keyboardType: TextInputType.number,
                            hint: '9',
                            suffix: Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: Center(
                                widthFactor: 1,
                                heightFactor: 1,
                                child: Text(
                                  'IN',
                                  style: T.label(
                                    9,
                                    p.slateMuted,
                                    spacing: 1.2,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(
                    'CANCEL',
                    style: T.label(9, p.slateMuted, spacing: 1.2),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    if (metric) {
                      final double? cm = double.tryParse(first.text.trim());
                      if (cm != null && cm >= 100 && cm <= 250) {
                        Navigator.of(dialogContext).pop(cm);
                      }
                      return;
                    }
                    final int? feet = int.tryParse(first.text.trim());
                    final int? inches = int.tryParse(second.text.trim());
                    if (feet == null || inches == null) return;
                    final double cm = (feet * 12 + inches) * 2.54;
                    if (cm >= 100 && cm <= 250) {
                      Navigator.of(dialogContext).pop(cm);
                    }
                  },
                  child: Text('SAVE', style: T.label(9, p.primary, spacing: 1.2)),
                ),
              ],
            );
          },
    ),
  );
}

Future<double?> showWeightDialog(
  BuildContext context, {
  required double weightKg,
  required String unit,
}) {
  final String displayUnit = unitLabel(unit);
  return showDialog<double>(
    context: context,
    builder: (BuildContext dialogContext) => _ControllerHost(
      initial: <String>[trimNumber(fromKg(weightKg, displayUnit))],
      builder:
          (BuildContext dialogContext, List<TextEditingController> fields) {
            final AppColors p = dialogContext.palette;
            final TextEditingController controller = fields.first;
            return AlertDialog(
              backgroundColor: p.sheet,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
              title: Text('WEIGHT', style: T.title(17, p.foreground)),
              content: AppField(
                controller: controller,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                hint: '00.0',
                suffix: Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: Text(
                      displayUnit.toUpperCase(),
                      style: T.label(9, p.slateMuted, spacing: 1.2),
                    ),
                  ),
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(
                    'CANCEL',
                    style: T.label(9, p.slateMuted, spacing: 1.2),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    final double? value = double.tryParse(
                      controller.text.trim(),
                    );
                    if (value == null) return;
                    final double kg = toKg(value, displayUnit);
                    if (kg >= 30 && kg <= 300) {
                      Navigator.of(dialogContext).pop(kg);
                    }
                  },
                  child: Text('SAVE', style: T.label(9, p.primary, spacing: 1.2)),
                ),
              ],
            );
          },
    ),
  );
}

/// Owns the text controllers of one number dialog.
///
/// The dialog route keeps building its field during the close animation, so a
/// controller disposed right after `showDialog` returns is used after dispose
/// and throws. This widget disposes them only when the route removes it.
class _ControllerHost extends StatefulWidget {
  const _ControllerHost({required this.initial, required this.builder});

  final List<String> initial;
  final Widget Function(
    BuildContext context,
    List<TextEditingController> controllers,
  )
  builder;

  @override
  State<_ControllerHost> createState() => _ControllerHostState();
}

class _ControllerHostState extends State<_ControllerHost> {
  late final List<TextEditingController> _controllers =
      <TextEditingController>[
        for (final String text in widget.initial) TextEditingController(text: text),
      ];

  @override
  void dispose() {
    for (final TextEditingController controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _controllers);
}

/// Lets the user take a photo or choose one from the gallery, then returns the
/// picked JPEG bytes (downscaled to `maxWidth` x `maxHeight`) or null. The
/// defaults suit an avatar; the cover banner asks for a wider frame.
///
/// When [removeLabel] is set and [onRemove] has something to clear, the sheet
/// also offers a removal row (the profile photo and the banner use it).
Future<Uint8List?> pickProfilePhoto(
  BuildContext context, {
  int maxWidth = 512,
  int maxHeight = 512,
  int quality = 78,
  String? removeLabel,
  VoidCallback? onRemove,
}) async {
  final ImageSource? source = await showModalBottomSheet<ImageSource>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: context.palette.overlay,
    builder: (BuildContext sheetContext) {
      final AppColors p = sheetContext.palette;
      return SafeArea(
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: p.sheet,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: p.border),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: p.isDark ? 0.5 : 0.12),
                blurRadius: 30,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _PhotoSourceRow(
                icon: Icons.photo_camera_rounded,
                label: 'Take a photo',
                onTap: () => Navigator.of(sheetContext).pop(ImageSource.camera),
              ),
              Divider(height: 1, color: p.hairline, indent: 18, endIndent: 18),
              _PhotoSourceRow(
                icon: Icons.photo_library_rounded,
                label: 'Choose from gallery',
                onTap: () =>
                    Navigator.of(sheetContext).pop(ImageSource.gallery),
              ),
              if (removeLabel != null) ...<Widget>[
                Divider(height: 1, color: p.hairline, indent: 18, endIndent: 18),
                _PhotoSourceRow(
                  key: const ValueKey<String>('photo-remove'),
                  icon: Icons.delete_outline_rounded,
                  label: removeLabel,
                  iconColor: p.danger,
                  onTap: () {
                    // Close first, then clear, so the sheet never rebuilds
                    // against a parent that has already changed.
                    Navigator.of(sheetContext).pop();
                    onRemove?.call();
                  },
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
  if (source == null) return null;
  try {
    final XFile? file = await ImagePicker().pickImage(
      source: source,
      maxWidth: maxWidth.toDouble(),
      maxHeight: maxHeight.toDouble(),
      imageQuality: quality,
    );
    if (file == null) return null;
    final Uint8List bytes = await file.readAsBytes();
    return bytes.isEmpty ? null : bytes;
  } catch (_) {
    if (context.mounted) {
      showToast(
        context,
        source == ImageSource.camera
            ? 'Could not open the camera'
            : 'Could not open the gallery',
      );
    }
    return null;
  }
}

class _PhotoSourceRow extends StatelessWidget {
  const _PhotoSourceRow({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 20, color: iconColor ?? p.primary),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: T.body(14.5, p.foreground, weight: FontWeight.w600),
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 18, color: p.slateMuted),
          ],
        ),
      ),
    );
  }
}
