// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.
// Contains parts adapted from GymMane 2.7.0 (Copyright (C) 2026 InlitX,
// GPL-3.0-only with its section 7(b) attribution term). See CREDITS.md.

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models/user_settings.dart';
import '../sheets/daily_fuel_sheet.dart';
import '../sheets/edit_profile_sheet.dart';
import '../sheets/goal_sheet.dart';
import '../sheets/progress_share_sheet.dart';
import '../sheets/share_sheet.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../util/profile_identity.dart';
import '../util/profile_photo.dart';
import '../strength/profile_adapter.dart';
import '../strength/ranking.dart';
import '../util/training_stats.dart';
import '../util/units.dart';
import '../widgets/settings_ui.dart';
import '../widgets/stats_ui.dart';
import '../widgets/tier_medal.dart';
import 'about_screen.dart';
import 'activity_screen.dart';
import 'api_keys_screen.dart';
import 'data_screen.dart';
import 'history_screen.dart';
import 'report_screen.dart';

Route<void> settingsPageRoute() => statsPageRoute<void>(const SettingsPage());

/// The profile page: cover, avatar, identity and lifetime totals, followed by
/// one independent strip per setting. Photos and body numbers change only in
/// the edit sheet; keys and backups have their own pages.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  Future<void> _editProfile() => showEditProfileSheet(context);

  Future<void> _openFuel() => showDailyFuelSheet(context);

  Future<void> _pickGoal() async {
    final AppState state = AppScope.read(context);
    final String? goal = await showGoalSheet(
      context,
      selected: state.settings.goal,
    );
    if (goal != null && mounted) {
      state.changeGoal(goal);
    }
  }

  void _openApiKeys() =>
      Navigator.of(context).push(statsPageRoute<void>(const ApiKeysScreen()));

  void _openData() =>
      Navigator.of(context).push(statsPageRoute<void>(const DataScreen()));

  void _openAbout() =>
      Navigator.of(context).push(statsPageRoute<void>(const AboutScreen()));

  void _openProgress() =>
      Navigator.of(context).push(statsPageRoute<void>(const ActivityScreen()));

  void _openHistory() =>
      Navigator.of(context).push(statsPageRoute<void>(const HistoryScreen()));

  void _openReport() =>
      Navigator.of(context).push(statsPageRoute<void>(const ReportScreen()));

  void _openShare() => showShareSheet(context);

  void _openShareProgress() => showProgressShareSheet(context);

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final AppState state = AppScope.of(context);
    final UserSettings settings = state.settings;
    final String unit = settings.unit;
    final Uint8List? avatar = decodeProfilePhoto(settings.photo);
    final Uint8List? banner = decodeProfilePhoto(settings.banner);
    final String handle = profileHandleOf(settings);
    final String name = settings.name.trim().isEmpty
        ? 'Your profile'
        : settings.name.trim();
    final bool dark = state.theme.value == ThemeMode.dark;
    final bool systemTheme = state.theme.value == ThemeMode.system;

    double liftedKg = 0;
    for (final log in state.workoutLogs) {
      liftedKg += sessionVolumeKg(log);
    }
    // The same report the Ranks page reads, so the pill and the page agree.
    final StrengthReport ranking = buildStrengthReport(
      profile: strengthProfileFrom(settings),
      logs: state.workoutLogs,
      manualLifts: state.manualLifts,
    );
    final double bodyWeightKg = state.latestWeightKg ?? settings.weightKg;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: p.background,
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 576),
              child: SingleChildScrollView(
                padding: EdgeInsets.only(
                  bottom: 30 + MediaQuery.paddingOf(context).bottom,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _hero(
                      context,
                      p: p,
                      name: name,
                      handle: handle,
                      badge: settings.badge,
                      avatar: avatar,
                      banner: banner,
                    ),
                    const SizedBox(height: 6),
                    _stats(
                      p: p,
                      workouts: state.workoutLogs.length,
                      lifted: '${compactNumber(fromKg(liftedKg, unit))} $unit',
                      weight: formatWeight(bodyWeightKg, unit),
                      ranking: ranking,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          const SizedBox(height: 14),
                          SettingsStrip(
                            key: const ValueKey<String>('settings-units'),
                            icon: Icons.straighten_rounded,
                            title: 'Units',
                            subtitle: 'Weight, height and workouts',
                            trailing: SettingsSegmented(
                              value: unit,
                              options: const <String, String>{
                                'kg': 'KG',
                                'lb': 'LB',
                              },
                              onChanged: (String value) => state.saveSettings(
                                state.settings.copyWith(unitSystem: value),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          SettingsStrip(
                            key: const ValueKey<String>('settings-goal'),
                            icon: Icons.flag_rounded,
                            title: 'Goal',
                            subtitle: 'Training focus',
                            value: goalLabel(settings.goal),
                            onTap: _pickGoal,
                          ),
                          const SizedBox(height: 10),
                          SettingsStrip(
                            key: const ValueKey<String>('settings-daily-fuel'),
                            icon: Icons.local_fire_department_rounded,
                            title: 'Daily calories & protein',
                            subtitle:
                                '${settings.dailyCalories} kcal · ${settings.dailyProtein} g',
                            onTap: _openFuel,
                          ),
                          const SizedBox(height: 10),
                          SettingsStrip(
                            key: const ValueKey<String>('settings-theme'),
                            icon: dark
                                ? Icons.dark_mode_rounded
                                : Icons.light_mode_rounded,
                            title: 'Appearance',
                            subtitle: systemTheme
                                ? 'System'
                                : dark
                                ? 'Dark mode'
                                : 'Light mode',
                            trailing: SettingsThemeSwitch(
                              dark: dark,
                              onChanged: (bool value) => state.setThemeMode(
                                value ? ThemeMode.dark : ThemeMode.light,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          SettingsStrip(
                            key: const ValueKey<String>(
                              'settings-theme-system',
                            ),
                            icon: Icons.brightness_auto_rounded,
                            title: 'Follow system',
                            subtitle: systemTheme
                                ? 'Using the phone setting'
                                : 'Use the phone light or dark setting',
                            trailing: Switch(
                              value: systemTheme,
                              activeThumbColor: p.primary,
                              onChanged: (bool value) => state.setThemeMode(
                                value
                                    ? ThemeMode.system
                                    : (dark ? ThemeMode.dark : ThemeMode.light),
                              ),
                            ),
                          ),
                          const SettingsSectionLabel('Progress & sharing'),
                          SettingsStrip(
                            key: const ValueKey<String>('settings-progress'),
                            icon: Icons.insights_rounded,
                            title: 'Progress',
                            subtitle: 'Consistency, volume and muscles',
                            onTap: _openProgress,
                          ),
                          const SizedBox(height: 10),
                          SettingsStrip(
                            key: const ValueKey<String>('settings-share-progress'),
                            icon: Icons.show_chart_rounded,
                            title: 'Share progress',
                            subtitle: 'Weight trend and photos',
                            onTap: _openShareProgress,
                          ),
                          const SizedBox(height: 10),
                          SettingsStrip(
                            key: const ValueKey<String>('settings-share-cards'),
                            icon: Icons.ios_share_rounded,
                            title: 'Share cards',
                            subtitle: 'Streak, muscles and rank',
                            onTap: _openShare,
                          ),
                          const SizedBox(height: 10),
                          SettingsStrip(
                            key: const ValueKey<String>('settings-history'),
                            icon: Icons.history_rounded,
                            title: 'History',
                            subtitle: 'Month by month sessions',
                            onTap: _openHistory,
                          ),
                          const SizedBox(height: 10),
                          SettingsStrip(
                            key: const ValueKey<String>('settings-report'),
                            icon: Icons.description_outlined,
                            title: 'Report',
                            subtitle: 'PDF, CSV and Markdown',
                            onTap: _openReport,
                          ),
                          const SettingsSectionLabel('Data & keys'),
                          SettingsStrip(
                            key: const ValueKey<String>('settings-api-keys'),
                            icon: Icons.key_rounded,
                            title: 'API keys',
                            subtitle: 'AI assistant and food databases',
                            onTap: _openApiKeys,
                          ),
                          const SizedBox(height: 10),
                          SettingsStrip(
                            key: const ValueKey<String>('settings-data'),
                            icon: Icons.storage_rounded,
                            tint: p.secondary,
                            title: 'Data',
                            subtitle: 'Backup, export and restore',
                            onTap: _openData,
                          ),
                          const SettingsSectionLabel('About'),
                          SettingsStrip(
                            key: const ValueKey<String>('settings-about'),
                            icon: Icons.info_outline_rounded,
                            title: 'About GymFi',
                            subtitle: 'Credits, licenses and version',
                            onTap: _openAbout,
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(0, 28, 0, 22),
                            child: _footer(p),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _hero(
    BuildContext context, {
    required AppColors p,
    required String name,
    required String handle,
    required String badge,
    required Uint8List? avatar,
    required Uint8List? banner,
  }) {
    const double bannerHeight = 214;
    final double topInset = MediaQuery.paddingOf(context).top;
    return SizedBox(
      height: bannerHeight + 142,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: bannerHeight,
            child: SettingsCover(
              image: banner,
              height: bannerHeight,
              // The stamp is for the empty gradient only: with a banner photo
              // the wordmark would sit on top of the user's own image.
              watermark: banner == null,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(30),
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            top: topInset + 8,
            child: Row(
              children: <Widget>[
                _GlassCircle(
                  key: const ValueKey<String>('settings-back'),
                  icon: Icons.chevron_left_rounded,
                  tooltip: 'Back',
                  onTap: () => Navigator.of(context).pop(),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.20),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.18),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        'GYM',
                        style: T
                            .label(9, Colors.white, spacing: 1.4)
                            .copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'FI',
                        style: T
                            .label(9, const Color(0xFF67E8F9), spacing: 1.4)
                            .copyWith(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 18,
            top: bannerHeight - 48,
            child: SettingsAvatar(image: avatar, size: 96),
          ),
          Positioned(
            right: 18,
            top: bannerHeight - 30,
            child: GestureDetector(
              key: const ValueKey<String>('edit-profile'),
              onTap: _editProfile,
              child: Container(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.30),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.30),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Icon(
                      Icons.edit_rounded,
                      size: 12,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'EDIT PROFILE',
                      style: T.label(7.5, Colors.white, spacing: 0.9),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            top: bannerHeight + 56,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        name,
                        key: const ValueKey<String>('profile-name'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.display(26, p.foreground, spacing: -0.8),
                      ),
                    ),
                    if (badge.isNotEmpty) ...<Widget>[
                      const SizedBox(width: 7),
                      Icon(
                        Icons.verified_rounded,
                        key: const ValueKey<String>('profile-badge'),
                        size: 20,
                        color: profileBadgeColor(badge),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '@$handle',
                  key: const ValueKey<String>('profile-handle'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.body(
                    13.5,
                    p.slateSecondary,
                    weight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stats({
    required AppColors p,
    required int workouts,
    required String lifted,
    required String weight,
    required StrengthReport ranking,
  }) {
    final bool ranked = ranking.hasValidProfile;
    final List<Widget> pills = <Widget>[
      _StatPill(
        key: const ValueKey<String>('profile-stat-workouts'),
        p: p,
        icon: Icons.fitness_center_rounded,
        value: '$workouts',
        label: 'workouts',
      ),
      _StatPill(
        key: const ValueKey<String>('profile-stat-rank'),
        p: p,
        leading: TierMedal(
          tierId: ranking.overall.tier.id,
          size: 18,
          dim: !ranked,
        ),
        value: ranked ? ranking.overall.tier.label : '—',
        label: 'rank',
      ),
      _StatPill(
        key: const ValueKey<String>('profile-stat-lifted'),
        p: p,
        icon: Icons.trending_up_rounded,
        value: lifted,
        label: 'lifted',
      ),
      _StatPill(
        key: const ValueKey<String>('profile-stat-weight'),
        p: p,
        icon: Icons.monitor_weight_outlined,
        value: weight,
        label: 'weight',
      ),
    ];
    // One strip that scrolls left and right, with the rank in place of the
    // estimated training time. The mouse can drag it on the web too.
    return SizedBox(
      height: 52,
      child: ScrollConfiguration(
        behavior: const StatsDragScrollBehavior(),
        child: SingleChildScrollView(
          key: const ValueKey<String>('profile-stats'),
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < pills.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 8),
                SizedBox(width: 138, child: pills[i]),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _footer(AppColors p) => Column(
    children: <Widget>[
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text('GYM', style: T.display(17, p.foreground, spacing: -1.0)),
          Text('FI', style: T.display(17, p.primary, spacing: -1.0)),
        ],
      ),
      const SizedBox(height: 5),
      Text(
        'YOUR DATA STAYS ON THIS DEVICE',
        style: T.label(7, p.slateMuted, spacing: 1.3),
      ),
    ],
  );
}

class _GlassCircle extends StatelessWidget {
  const _GlassCircle({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final Widget button = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.28),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        ),
        child: Icon(icon, size: 20, color: Colors.white),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    super.key,
    required this.p,
    required this.value,
    required this.label,
    this.icon,
    this.leading,
  }) : assert(icon != null || leading != null, 'a stat pill needs a mark');

  final AppColors p;
  final String value;
  final String label;
  final IconData? icon;

  /// A drawn mark (the tier medal) in place of an icon.
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final Widget mark =
        leading ?? Icon(icon!, size: 14, color: p.slateSecondary);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: p.isDark ? p.subCard : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: <Widget>[
          SizedBox(width: 20, child: Center(child: mark)),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: T.number(12.5, p.foreground),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.label(6.2, p.slateMuted, spacing: 0.8),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
