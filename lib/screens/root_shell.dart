// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:async';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/app_sheet.dart';
import '../widgets/common.dart';
import '../widgets/glyph_icon.dart';
import 'home_screen.dart';
import 'consistency_screen.dart';
import 'onboarding_screen.dart';
import 'progress_screen.dart';
import 'strength_screen.dart';
import '../sheets/custom_db_sheet.dart';
import '../sheets/recipes_sheet.dart';
import '../sheets/scanner_sheet.dart';
import 'settings_screen.dart';
import 'workout_screen.dart';

class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  /// The page swap: a short fade and a small rise. Long enough to read as a
  /// change, short enough that the tap still feels immediate.
  static const Duration _swap = Duration(milliseconds: 170);

  Timer? _dayCloseTimer;
  int _tab = 0;
  final ValueNotifier<bool> _ranksVisible = ValueNotifier<bool>(false);

  late final AnimationController _swapper = AnimationController(
    vsync: this,
    duration: _swap,
    value: 1,
  );
  late final Animation<double> _swapCurve = CurvedAnimation(
    parent: _swapper,
    curve: Curves.easeOutCubic,
  );

  /// Built once. The five pages keep their own state and their own scroll, and
  /// a tap on the bar does not rebuild the ones you are not looking at.
  late final List<Widget> _pages = <Widget>[
    const HomeScreen(),
    ConsistencyScreen(onOpenTrain: () => _select(2)),
    const WorkoutScreen(),
    StrengthScreen(active: _ranksVisible),
    const ProgressScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(AppScope.read(context).closePastDays());
      _scheduleDayClose();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;
    unawaited(AppScope.read(context).closePastDays());
    _scheduleDayClose();
  }

  /// Closes the day in the app, from local data only. The timer runs while the
  /// app is open; a later open fills any missed day in [AppState.bootstrap].
  void _scheduleDayClose() {
    _dayCloseTimer?.cancel();
    final DateTime now = DateTime.now();
    final DateTime next = DateTime(now.year, now.month, now.day + 1);
    _dayCloseTimer = Timer(next.difference(now) + const Duration(seconds: 1), () {
      if (!mounted) return;
      unawaited(AppScope.read(context).closePastDays());
      _scheduleDayClose();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dayCloseTimer?.cancel();
    _swapper.dispose();
    _ranksVisible.dispose();
    super.dispose();
  }

  void _select(int index) {
    if (index == _tab) return;
    setState(() => _tab = index);
    _ranksVisible.value = index == 3;
    if (MediaQuery.of(context).disableAnimations) {
      _swapper.value = 1;
    } else {
      _swapper.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    if (!state.settings.isConfigured) {
      return OnboardingScreen(draft: state.onboardingDraft);
    }

    final String? storageError = state.storageError.value;
    if (storageError != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        state.clearStorageError();
        showToast(context, storageError);
      });
    }

    final AppColors p = context.palette;
    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            const AppHeader(),
            Expanded(
              child: Stack(
                children: <Widget>[
                  FadeTransition(
                    key: const ValueKey<String>('page-swap'),
                    opacity: _swapCurve,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.012),
                        end: Offset.zero,
                      ).animate(_swapCurve),
                      child: IndexedStack(index: _tab, children: _pages),
                    ),
                  ),
                  // The dock floats, so the last rows of a page fade into the
                  // page instead of ending in a hard cut beside its corners.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 26,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: <Color>[
                              p.background.withValues(alpha: 0),
                              p.background,
                            ],
                          ),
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
      bottomNavigationBar: BottomNavBar(index: _tab, onChanged: _select),
    );
  }
}

class AppHeader extends StatelessWidget {
  const AppHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final bool backupDue = AppScope.of(context).backupIsStale;
    final bool showWordmark =
        MediaQuery.textScalerOf(context).scale(10) < 16;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          decoration: BoxDecoration(
            color: p.isDark
                ? Colors.black.withValues(alpha: 0.2)
                : Colors.white.withValues(alpha: 0.25),
            border: Border(bottom: BorderSide(color: p.hairline)),
          ),
          child: CenteredBody(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SizedBox(
              height: 64,
              child: Row(
                children: <Widget>[
                  if (showWordmark) ...<Widget>[
                    const _Wordmark(),
                    const Spacer(),
                  ] else
                    const Spacer(),
                  RoundIconButton(
                    icon: Icons.qr_code_scanner_rounded,
                    iconSize: 20,
                    size: 44,
                    radius: 18,
                    tooltip: 'Scan barcode',
                    color: p.primary,
                    onTap: () => showAppSheet<void>(
                      context: context,
                      builder: (BuildContext _) => const ScannerSheet(),
                    ),
                  ),
                  const SizedBox(width: 4),
                  RoundIconButton(
                    icon: Icons.restaurant_menu_rounded,
                    iconSize: 20,
                    size: 44,
                    radius: 18,
                    tooltip: 'Recipes',
                    onTap: () => showAppSheet<void>(
                      context: context,
                      builder: (BuildContext _) => const RecipesSheet(),
                    ),
                  ),
                  const SizedBox(width: 4),
                  RoundIconButton(
                    icon: Icons.storage_rounded,
                    iconSize: 20,
                    size: 44,
                    radius: 18,
                    tooltip: 'Vault',
                    onTap: () => showAppSheet<void>(
                      context: context,
                      builder: (BuildContext _) => const CustomDbSheet(),
                    ),
                  ),
                  const SizedBox(width: 4),
                  RoundIconButton(
                    icon: Icons.settings_rounded,
                    iconSize: 20,
                    size: 44,
                    radius: 18,
                    tooltip: 'Settings',
                    dot: backupDue,
                    onTap: () =>
                        Navigator.of(context).push(settingsPageRoute()),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Row(
      children: <Widget>[
        Text('GYM', style: T.display(20, p.foreground, spacing: -1.0)),
        Text('FI', style: T.display(20, p.primary, spacing: -1.0)),
      ],
    );
  }
}

/// The floating page pill, taken from the supplied reference: one white
/// capsule with a hairline and a soft shadow. The page you are on opens into an
/// indigo pill that carries its name; the other four stay a bare mark.
class BottomNavBar extends StatelessWidget {
  const BottomNavBar({super.key, required this.index, required this.onChanged});

  /// The reference bar: 68 px tall, 34 px corners, 16 px side inset, 14 px off
  /// the bottom edge, 10 px inner padding.
  static const double _height = 68;

  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return SafeArea(
      top: false,
      child: CenteredBody(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: Container(
          height: _height,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: p.isDark ? p.subCard : Colors.white,
            borderRadius: BorderRadius.circular(_height / 2),
            border: Border.all(
              color: p.isDark ? p.border : const Color(0xFFE2E8F0),
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                // The reference shadow: 0 10px 28px rgba(15,23,42,.10).
                color: const Color(0xFF0F172A)
                    .withValues(alpha: p.isDark ? 0.38 : 0.10),
                blurRadius: 28,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              // Four resting marks at 44 px plus the open pill's own padding
              // and mark leave this much room for the open name. A narrow phone
              // eases the type down instead of overflowing the capsule.
              const double resting = 44 * 4;
              const double pillChrome = (16 + 22 + 8 + 16) + 6;
              final double labelWidth =
                  (constraints.maxWidth - resting - pillChrome).clamp(
                    0.0,
                    200.0,
                  );
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: <Widget>[
                  _DockItem(
                    key: const ValueKey<String>('nav-fuel'),
                    active: index == 0,
                    label: 'Fuel',
                    labelMaxWidth: labelWidth,
                    icon: Icons.home_rounded,
                    onTap: () => onChanged(0),
                  ),
                  _DockItem(
                    key: const ValueKey<String>('nav-consistency'),
                    active: index == 1,
                    label: 'Consistency',
                    labelMaxWidth: labelWidth,
                    icon: Icons.calendar_month_rounded,
                    onTap: () => onChanged(1),
                  ),
                  _DockItem(
                    key: const ValueKey<String>('nav-train'),
                    active: index == 2,
                    label: 'Train',
                    labelMaxWidth: labelWidth,
                    icon: Icons.fitness_center_rounded,
                    onTap: () => onChanged(2),
                  ),
                  _DockItem(
                    key: const ValueKey<String>('nav-ranks'),
                    active: index == 3,
                    label: 'Ranks',
                    labelMaxWidth: labelWidth,
                    asset: 'assets/glyphs/ranking.png',
                    onTap: () => onChanged(3),
                  ),
                  _DockItem(
                    key: const ValueKey<String>('nav-stats'),
                    active: index == 4,
                    label: 'Stats',
                    labelMaxWidth: labelWidth,
                    icon: Icons.show_chart_rounded,
                    onTap: () => onChanged(4),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// One page in the pill. A resting page is a 44 x 44 mark; the open page grows
/// into a 48 px pill with its name, and the name is what carries the state
/// together with the indigo fill.
class _DockItem extends StatefulWidget {
  const _DockItem({
    super.key,
    required this.active,
    required this.label,
    required this.labelMaxWidth,
    required this.onTap,
    this.icon,
    this.asset,
  }) : assert(
         icon != null || asset != null,
         'a dock item needs an icon or an asset',
       );

  final bool active;
  final IconData? icon;
  final String? asset;
  final String label;

  /// How wide the open name may grow before the type eases down to fit.
  final double labelMaxWidth;

  final VoidCallback onTap;

  @override
  State<_DockItem> createState() => _DockItemState();
}

class _DockItemState extends State<_DockItem> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final Color tint = widget.active ? p.onPrimary : p.slateMuted;
    return Semantics(
      button: true,
      selected: widget.active,
      label: widget.label,
      child: Tooltip(
        message: widget.label,
        excludeFromSemantics: true,
        waitDuration: const Duration(milliseconds: 500),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (TapDownDetails _) => setState(() => _down = true),
          onTapCancel: () => setState(() => _down = false),
          onTapUp: (TapUpDetails _) {
            setState(() => _down = false);
            widget.onTap();
          },
          child: AnimatedScale(
            scale: _down ? 0.94 : 1.0,
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOut,
            child: AnimatedSize(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              alignment: Alignment.center,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 48,
                padding: EdgeInsets.symmetric(
                  horizontal: widget.active ? 16 : 11,
                ),
                decoration: BoxDecoration(
                  color: widget.active ? p.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SizedBox(
                      width: 22,
                      height: 22,
                      child: widget.icon != null
                          ? Icon(widget.icon, size: 22, color: tint)
                          : AssetGlyph(
                              asset: widget.asset!,
                              size: 24,
                              color: tint,
                            ),
                    ),
                    if (widget.active) ...<Widget>[
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: widget.labelMaxWidth,
                        ),
                        // A narrow phone keeps the whole name and eases the type
                        // down a little instead of cutting it off.
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            style: T.label(
                              13,
                              p.onPrimary,
                              spacing: 0,
                              weight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
