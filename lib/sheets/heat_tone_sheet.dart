// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/heat_tone.dart';
import '../widgets/app_sheet.dart';

/// Compact "dropdown" for the heat colour. Lives under the activity grid on the
/// Consistency page — the colour belongs with the thing it colours, not in the
/// Progress header.
class HeatTonePicker extends StatelessWidget {
  const HeatTonePicker({super.key, required this.tone, required this.onPick});

  final String tone;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Semantics(
      button: true,
      label: 'Heat colour ${heatToneLabel(tone)}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const ValueKey<String>('heat-tone-picker'),
          borderRadius: BorderRadius.circular(14),
          onTap: () async {
            final String? picked = await showAppSheet<String>(
              context: context,
              builder: (BuildContext _) => HeatToneSheet(tone: tone),
            );
            if (picked != null) onPick(picked);
          },
          child: Ink(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: p.isDark ? p.subCard : Colors.white.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.hairline),
            ),
            child: Row(
              children: <Widget>[
                Icon(Icons.palette_outlined, size: 14, color: p.slateMuted),
                const SizedBox(width: 8),
                Text('HEAT COLOUR', style: T.label(8, p.slateMuted, spacing: 1.2)),
                const Spacer(),
                Container(
                  width: 13,
                  height: 13,
                  decoration: BoxDecoration(
                    color: heatRamp(p, tone)[2],
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  heatToneLabel(tone).toUpperCase(),
                  style: T.label(8, p.foreground, spacing: 0.9),
                ),
                const SizedBox(width: 2),
                Icon(Icons.expand_more_rounded, size: 16, color: p.slateMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class HeatToneSheet extends StatelessWidget {
  const HeatToneSheet({super.key, required this.tone});

  final String tone;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return SheetFrame(
      title: 'Heat colour',
      subtitle: 'Activity grid and muscle map',
      onClose: () => Navigator.of(context).pop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final String option in kHeatTones) ...<Widget>[
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: ValueKey<String>('tone-$option'),
                borderRadius: BorderRadius.circular(20),
                onTap: () => Navigator.of(context).pop(option),
                child: Ink(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: tone == option
                        ? p.primary.withValues(alpha: 0.1)
                        : p.isDark
                            ? p.subCard
                            : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: tone == option ? p.primary : p.hairline,
                      width: tone == option ? 1.6 : 1,
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          for (int step = 1; step <= 4; step++) ...<Widget>[
                            if (step > 1) const SizedBox(width: 3),
                            Container(
                              width: 12,
                              height: 22,
                              decoration: BoxDecoration(
                                color: heatRamp(p, option)[step - 1],
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          heatToneLabel(option).toUpperCase(),
                          style: T.label(
                            9.5,
                            tone == option ? p.primary : p.foreground,
                            spacing: 1.1,
                          ),
                        ),
                      ),
                      if (tone == option)
                        Icon(Icons.check_rounded, size: 17, color: p.primary),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}
