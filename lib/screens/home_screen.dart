// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models/food_entry.dart';
import 'ai_chat_screen.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/dates.dart';
import '../util/units.dart';
import '../widgets/app_sheet.dart';
import '../widgets/circle_progress.dart';
import '../widgets/common.dart';
import '../widgets/ai_mark.dart';
import '../sheets/edit_log_sheet.dart';
import '../sheets/search_sheet.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final AppColors p = context.palette;
    final MacroTotals totals = state.todayTotals;
    final List<FoodEntry> recent = state.recentLogs;
    final double? bodyweight = state.latestWeightKg ??
        (state.settings.weightKg > 0 ? state.settings.weightKg : null);
    final bool largeText = MediaQuery.textScalerOf(context).scale(10) >= 16;
    final Widget heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'CURRENT PROGRESS',
          style: T.label(9, p.slateSecondary, spacing: 2),
        ),
        const SizedBox(height: 5),
        Text(shortDate(DateTime.now()), style: T.title(18, p.foreground)),
      ],
    );
    final Widget live = Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: p.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: p.primary.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          PulsingDot(color: p.primary, size: 5),
          const SizedBox(width: 6),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'LIVE TRACKING',
                style: T.label(8, p.primary, spacing: 0.9),
              ),
            ),
          ),
        ],
      ),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 32),
      child: CenteredBody(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            GymCard(
              radius: 24,
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (largeText)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        heading,
                        const SizedBox(height: 8),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: live,
                        ),
                      ],
                    )
                  else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Expanded(child: heading),
                        const SizedBox(width: 8),
                        live,
                      ],
                    ),
                  const SizedBox(height: 18),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: CircleProgress(
                          current: totals.calories,
                          target: state.settings.dailyCalories.toDouble(),
                          label: 'Calories',
                          color: p.chartOrange,
                          unit: 'kcal',
                        ),
                      ),
                      Expanded(
                        child: CircleProgress(
                          current: totals.protein,
                          target: state.settings.dailyProtein.toDouble(),
                          label: 'Protein',
                          color: p.primary,
                          unit: 'g',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Divider(height: 1, color: p.hairline),
                  const SizedBox(height: 16),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: MacroTile(
                          label: 'Carbs',
                          value: '${totals.carbs.round()}g',
                        ),
                      ),
                      Expanded(
                        child: MacroTile(
                          label: 'Fats',
                          value: '${totals.fats.round()}g',
                        ),
                      ),
                      Expanded(
                        child: MacroTile(
                          label: 'Sodium',
                          value: '${totals.sodium.round()}mg',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Divider(height: 1, color: p.hairline),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.monitor_weight_outlined,
                        size: 16,
                        color: p.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'BODYWEIGHT',
                          maxLines: 2,
                          style: T.label(8, p.slateMuted, spacing: 1.4),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          bodyweight == null
                              ? '—'
                              : '${trimNumber(fromKg(bodyweight, state.settings.unit))} '
                                    '${state.settings.unit.toUpperCase()}',
                          maxLines: 1,
                          textAlign: TextAlign.end,
                          style: T.number(14, p.foreground),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            _QuickSearchCard(
              onTap: () => showAppSheet<void>(
                context: context,
                builder: (BuildContext _) => const SearchSheet(),
              ),
            ),
            const SizedBox(height: 14),
            _AiCard(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  fullscreenDialog: true,
                  builder: (BuildContext _) => const AiChatScreen(),
                ),
              ),
            ),
            const SizedBox(height: 28),
            const SectionLabel(
              'Recent meals',
              icon: Icons.history_rounded,
              fontSize: 12,
              spacing: 1.4,
            ),
            const SizedBox(height: 12),
            if (recent.isEmpty)
              EmptyState(
                icon: Icons.restaurant_rounded,
                text: 'Awaiting first fuel...',
                padding: const EdgeInsets.symmetric(vertical: 52),
              )
            else
              for (final FoodEntry entry in recent) ...<Widget>[
                _MealTile(
                  entry: entry,
                  onTap: () => showAppSheet<void>(
                    context: context,
                    builder: (BuildContext _) => EditLogSheet(entry: entry),
                  ),
                  onDelete: () => _confirmDelete(context, entry),
                ),
                const SizedBox(height: 8),
              ],
          ],
        ),
      ),
    );
  }
}

class _QuickSearchCard extends StatelessWidget {
  const _QuickSearchCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Ink(
          key: const ValueKey<String>('quick-search-card'),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: p.primary,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: p.onPrimary.withValues(alpha: 0.28),
              width: 1.5,
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: p.onPrimary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(Icons.search_rounded, size: 24, color: p.onPrimary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'LOG ENTRY',
                      style: T.label(
                        8,
                        p.onPrimary.withValues(alpha: 0.8),
                        spacing: 1.7,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text('Quick Search Food', style: T.title(16, p.onPrimary)),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: p.onPrimary.withValues(alpha: 0.7),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AiCard extends StatelessWidget {
  const _AiCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: GymCard(
          radius: 24,
          padding: const EdgeInsets.all(16),
          borderWidth: 1.5,
          borderColor: p.isDark
              ? Colors.white.withValues(alpha: 0.16)
              : p.foreground.withValues(alpha: 0.10),
          child: Row(
            children: <Widget>[
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: p.primary,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Center(child: AiMark(size: 24, color: p.onPrimary)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'SMART LOG',
                      style: T.label(8, p.primary, spacing: 1.7),
                    ),
                    const SizedBox(height: 3),
                    Text('AI Assistant', style: T.title(16, p.foreground)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(Icons.chevron_right_rounded, color: p.slateMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MealTile extends StatelessWidget {
  const _MealTile({
    required this.entry,
    required this.onTap,
    required this.onDelete,
  });

  final FoodEntry entry;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
          decoration: BoxDecoration(
            color: p.card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: p.border),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: p.isDark
                      ? p.subCard
                      : Colors.white.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: p.border),
                ),
                child: Icon(
                  Icons.restaurant_rounded,
                  size: 19,
                  color: p.slateMuted,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      entry.name.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.title(13, p.foreground),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: <Widget>[
                        Text(
                          dateKeyOf(entry.dateTime) ==
                                  dateKeyOf(DateTime.now())
                              ? clockTime(entry.dateTime)
                              : '${shortDate(entry.dateTime)} · '
                                    '${clockTime(entry.dateTime)}',
                          style: T.body(
                            9,
                            p.slateMuted,
                            weight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          width: 3,
                          height: 3,
                          decoration: BoxDecoration(
                            color: p.slateMuted.withValues(alpha: 0.5),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${entry.amount.toString().replaceAll(RegExp(r'\.0$'), '')} ${entry.amountType}'
                                .toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.label(9, p.primary, spacing: 0.6),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.only(left: 12),
                decoration: BoxDecoration(
                  border: Border(left: BorderSide(color: p.hairline)),
                ),
                child: Row(
                  children: <Widget>[
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Text(
                          '${entry.calories.round()}',
                          style: T.number(14, p.foreground),
                        ),
                        Text(
                          'KCALS',
                          style: T.label(7, p.chartOrange, spacing: 0.4),
                        ),
                      ],
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Text(
                          '${entry.protein.round()}g',
                          style: T.number(14, p.primary),
                        ),
                        Text(
                          'PROT',
                          style: T.label(7, p.slateMuted, spacing: 0.4),
                        ),
                      ],
                    ),
                    const SizedBox(width: 6),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: onDelete,
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Icon(
                            Icons.delete_outline_rounded,
                            size: 16,
                            color: p.slateMuted,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The pulsing "Live Tracking" dot.
class PulsingDot extends StatefulWidget {
  const PulsingDot({super.key, required this.color, this.size = 6});

  final Color color;
  final double size;

  @override
  State<PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<PulsingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(
        begin: 0.35,
        end: 1,
      ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut)),
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
      ),
    );
  }
}

Future<void> _confirmDelete(BuildContext context, FoodEntry entry) async {
  final bool? remove = await showDialog<bool>(
    context: context,
    builder: (BuildContext dialog) => AlertDialog(
      title: Text('Delete ${entry.name}?'),
      content: const Text('This meal will be removed from your diary.'),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(dialog).pop(false),
          child: const Text('KEEP'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialog).pop(true),
          child: const Text('DELETE'),
        ),
      ],
    ),
  );
  if (remove != true || !context.mounted) return;
  AppScope.read(context).deleteLog(entry.id);
}
