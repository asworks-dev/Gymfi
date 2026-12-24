// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models/progress_photo.dart';
import '../models/weight_entry.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/dates.dart';
import '../util/units.dart';
import '../widgets/app_sheet.dart';
import '../widgets/common.dart';

class DayDetailSheet extends StatefulWidget {
  const DayDetailSheet({super.key, required this.dateKey, required this.unit});

  final String dateKey;
  final String unit;

  @override
  State<DayDetailSheet> createState() => _DayDetailSheetState();
}

class _DayDetailSheetState extends State<DayDetailSheet> {
  bool _editing = false;
  final TextEditingController _weight = TextEditingController();

  @override
  void dispose() {
    _weight.dispose();
    super.dispose();
  }

  void _startEditing(WeightEntry entry) {
    _weight.text = trimNumber(
      fromKg(toKg(entry.weight, entry.unit), widget.unit),
    );
    setState(() => _editing = true);
  }

  void _saveWeight(WeightEntry entry) {
    final double? value = double.tryParse(_weight.text.trim().replaceAll(',', '.'));
    if (value == null || !value.isFinite || value <= 0) {
      showToast(context, 'Enter a weight above zero');
      return;
    }
    AppScope.read(context).updateWeight(entry.id, value, unit: widget.unit);
    setState(() => _editing = false);
  }

  Future<void> _addWeight() async {
    final TextEditingController controller = TextEditingController();
    final String? result = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: context.palette.sheet,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: Text('ENTER WEIGHT', style: T.title(17, context.palette.foreground)),
        content: AppField(
          controller: controller,
          hint: '00.0',
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text('CANCEL', style: T.label(9, context.palette.slateMuted, spacing: 1.2)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: Text('SAVE', style: T.label(9, context.palette.primary, spacing: 1.2)),
          ),
        ],
      ),
    );
    controller.dispose();
    if (!mounted || result == null) return;
    final double? value = double.tryParse(result.trim().replaceAll(',', '.'));
    if (value == null || !value.isFinite || value <= 0) {
      showToast(context, 'Enter a weight above zero');
      return;
    }
    AppScope.read(context).addWeightForDate(widget.dateKey, value, widget.unit);
  }

  void _closeIfEmpty() {
    final AppState state = AppScope.read(context);
    if (state.weightForDateKey(widget.dateKey) == null &&
        state.photosForDateKey(widget.dateKey).isEmpty &&
        mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _deletePhoto(ProgressPhoto photo) async {
    await AppScope.read(context).deletePhoto(photo.id);
    if (!mounted) return;
    _closeIfEmpty();
  }

  void _deleteWeight(WeightEntry entry) {
    AppScope.read(context).deleteWeight(entry.id);
    _closeIfEmpty();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final AppState state = AppScope.of(context);
    final DateTime date = parseDateKey(widget.dateKey);
    final WeightEntry? entry = state.weightForDateKey(widget.dateKey);
    final List<ProgressPhoto> photos = state.photosForDateKey(widget.dateKey);

    return SheetFrame(
      title: longDate(date),
      subtitle: weekdayName(date),
      onClose: () => Navigator.of(context).pop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: p.isDark ? p.subCard : p.subCard,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: p.hairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(Icons.monitor_weight_outlined, size: 18, color: p.primary),
                    const SizedBox(width: 8),
                    Text('WEIGHT DATA', style: T.label(9, p.foreground, spacing: 1.5)),
                  ],
                ),
                const SizedBox(height: 16),
                if (entry == null)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      Text(
                        'NO WEIGHT LOGGED FOR THIS DAY',
                        style: T.label(8, p.slateMuted, spacing: 1.3),
                      ),
                      const SizedBox(height: 12),
                      PillTag(
                        text: '+ Add weight',
                        icon: Icons.add_rounded,
                        color: p.primary,
                        fontSize: 9,
                      ),
                      const SizedBox(height: 4),
                      TextButton(
                        onPressed: _addWeight,
                        child: Text(
                          'ADD WEIGHT',
                          style: T.label(9, p.primary, spacing: 1.4),
                        ),
                      ),
                    ],
                  )
                else if (_editing)
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: AppField(
                          controller: _weight,
                          autofocus: true,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          fontSize: 20,
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(width: 10),
                      RoundIconButton(
                        icon: Icons.check_rounded,
                        onTap: () => _saveWeight(entry),
                        background: p.primary,
                        color: p.onPrimary,
                        border: false,
                        size: 48,
                        radius: 15,
                      ),
                    ],
                  )
                else
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: <Widget>[
                            Text(
                              trimNumber(fromKg(toKg(entry.weight, entry.unit), widget.unit)),
                              style: T.number(30, p.foreground),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              widget.unit.toUpperCase(),
                              style: T.label(9, p.slateMuted, spacing: 1.2),
                            ),
                          ],
                        ),
                      ),
                      RoundIconButton(
                        icon: Icons.edit_rounded,
                        onTap: () => _startEditing(entry),
                        size: 42,
                        iconSize: 17,
                        background: p.isDark ? p.field : Colors.white,
                        border: false,
                      ),
                      const SizedBox(width: 8),
                      RoundIconButton(
                        icon: Icons.delete_outline_rounded,
                        onTap: () => _deleteWeight(entry),
                        size: 42,
                        iconSize: 17,
                        background: p.danger.withValues(alpha: 0.1),
                        color: p.danger,
                        border: false,
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: <Widget>[
              Icon(Icons.photo_camera_rounded, size: 18, color: p.primary),
              const SizedBox(width: 8),
              Text('VISUAL LOG', style: T.label(9, p.foreground, spacing: 1.5)),
              const Spacer(),
              PillTag(text: '${photos.length} shots'),
            ],
          ),
          const SizedBox(height: 14),
          if (photos.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 34),
              decoration: BoxDecoration(
                color: p.subCard,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: p.hairline),
              ),
              child: Column(
                children: <Widget>[
                  Icon(
                    Icons.image_rounded,
                    size: 32,
                    color: p.foreground.withValues(alpha: 0.08),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'NO PHOTOS FOR THIS DAY',
                    style: T.label(8, p.slateMuted, spacing: 1.3),
                  ),
                ],
              ),
            )
          else
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 0.72,
              children: <Widget>[
                for (final ProgressPhoto photo in photos)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        Image(
                          image: state.imageFor(photo),
                          fit: BoxFit.cover,
                          errorBuilder: (BuildContext _, Object _, StackTrace? _) {
                            return Container(
                              color: p.subCard,
                              child: Icon(Icons.broken_image_rounded, color: p.slateMuted),
                            );
                          },
                        ),
                        Positioned(
                          top: 6,
                          right: 6,
                          child: RoundIconButton(
                            icon: Icons.delete_outline_rounded,
                            onTap: () => _deletePhoto(photo),
                            size: 30,
                            iconSize: 14,
                            radius: 10,
                            background: Colors.black.withValues(alpha: 0.45),
                            color: Colors.white,
                            border: false,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
