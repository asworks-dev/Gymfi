// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/app_backup.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/settings_ui.dart';

/// Legal notices and credits for the two projects GymFi is built from.
///
/// GymFi combines the original GymFi app with GymMane by InlitX. The GymMane
/// license (GPL-3.0 with an additional term under section 7(b)) requires the
/// notice "Based on GymMane by InlitX" wherever the app shows its legal
/// notices. This screen keeps that notice and gives the original GymFi app its
/// own copyright and license note.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final Color action = p.isDark ? p.primary : p.primaryHover;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: p.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        key: const ValueKey<String>('about-page'),
        backgroundColor: p.background,
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 576),
              child: ListView(
                padding: EdgeInsets.only(
                  top: MediaQuery.paddingOf(context).top,
                  bottom: 32 + MediaQuery.paddingOf(context).bottom,
                ),
                children: <Widget>[
                  SettingsSubpageHeader(
                    eyebrow: 'Settings',
                    title: 'About',
                    onBack: () => Navigator.of(context).pop(),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        SettingsGlowCard(
                          icon: Icons.fitness_center_rounded,
                          eyebrow: 'About GymFi',
                          title: 'GymFi',
                          body:
                              'Version ${AppBackup.currentAppVersion} '
                              '(build ${AppBackup.currentBuild}). GymFi '
                              'combines the original GymFi app with GymMane by '
                              'InlitX. Your food, training and progress stay on '
                              'this device.',
                          footer: const Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: <Widget>[
                              _HeroPill(text: 'GPL-3.0 ONLY'),
                              _HeroPill(text: 'GYMFI + GYMMANE'),
                            ],
                          ),
                        ),
                        const SettingsSectionLabel('Credits'),
                        const _CreditCard(
                          icon: Icons.favorite_rounded,
                          tag: 'Original app',
                          title: 'GymFi',
                          body:
                              'The original GymFi app: food diary, training '
                              'log, strength ranks, progress stats, AI '
                              'assistant, backup and the Flutter code.',
                          footer:
                              'Copyright (C) 2026 AsWorks\n'
                              'GNU GPL-3.0-only',
                        ),
                        const SizedBox(height: 10),
                        const _CreditCard(
                          icon: Icons.fitness_center_rounded,
                          tag: 'Exercise library & pages',
                          title: 'GymMane by InlitX',
                          body:
                              'GymFi uses GymMane 2.7.0\'s exercise library, '
                              'exercise illustrations, body drawings and '
                              'workout flow. The Consistency page and progress '
                              'views are adapted from GymMane 2.7.0\'s home and '
                              'progress pages.',
                          footer:
                              'Based on GymMane by InlitX\n'
                              'Copyright (C) 2026 InlitX\n'
                              'GPL-3.0-only + attribution term\n'
                              'github.com/InlitX/GymMane',
                        ),
                        const SizedBox(height: 10),
                        const _CreditCard(
                          icon: Icons.brush_rounded,
                          tag: 'Art',
                          title: 'Exercise illustrations',
                          body:
                              'Workout Guide by Bryl Lim, based on '
                              'Everkinetic, and Open Exercise Art by Alex '
                              'Mollard. Changes: frames are stored as path data '
                              'and tinted for the app.',
                          footer:
                              'CC BY-SA 4.0\n'
                              'github.com/bryllim/workout-guide\n'
                              'github.com/everkinetic/data\n'
                              'github.com/AlexMollard/Open-Exercise-Art',
                        ),
                        const SizedBox(height: 10),
                        const _CreditCard(
                          icon: Icons.text_fields_rounded,
                          tag: 'Font',
                          title: 'Plus Jakarta Sans',
                          body:
                              'By The Plus Jakarta Sans Project Authors.\n'
                              'SIL Open Font License 1.1.',
                          footer: null,
                        ),
                        const SettingsSectionLabel('License'),
                        const _CreditCard(
                          icon: Icons.gavel_rounded,
                          tag: 'Free software',
                          title: 'GPL-3.0-only',
                          body:
                              'GymFi is free software: you can redistribute it '
                              'and/or modify it under the terms of the GNU '
                              'General Public License version 3 only, as '
                              'published by the Free Software Foundation. It '
                              'comes with no warranty.',
                          footer:
                              'Original GymFi app: Copyright (C) 2026 AsWorks '
                              '· GPL-3.0-only\n'
                              'GymMane parts: Copyright (C) 2026 InlitX · '
                              'GPL-3.0-only + attribution term\n'
                              'Based on GymMane by InlitX',
                        ),
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: OutlinedButton.icon(
                            key: const ValueKey<String>('about-licenses'),
                            onPressed: () => showLicensePage(
                              context: context,
                              applicationName: 'GymFi',
                              applicationVersion:
                                  '${AppBackup.currentAppVersion} '
                                  '(build ${AppBackup.currentBuild})',
                              applicationLegalese:
                                  'Original GymFi app: Copyright (C) 2026 '
                                  'AsWorks\n'
                                  'Based on GymMane by InlitX\n'
                                  'GNU GPL v3.0 only. No warranty.',
                              applicationIcon: Image.asset(
                                'assets/icon.png',
                                width: 48,
                                height: 48,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: action,
                              side: BorderSide(
                                color: action.withValues(alpha: 0.32),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              minimumSize: const Size(0, 44),
                              shape: const StadiumBorder(),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: const Icon(
                              Icons.description_outlined,
                              size: 17,
                            ),
                            label: Text(
                              'Open-source licenses',
                              style: T.body(
                                12.5,
                                action,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 26),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Text(
                              'GYM',
                              style: T.display(16, p.foreground, spacing: -1.0),
                            ),
                            Text(
                              'FI',
                              style: T.display(16, p.primary, spacing: -1.0),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'FREE SOFTWARE · GPL-3.0 ONLY',
                          textAlign: TextAlign.center,
                          style: T.label(8, p.slateMuted, spacing: 1.2),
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
    );
  }
}

class _CreditCard extends StatelessWidget {
  const _CreditCard({
    required this.icon,
    required this.tag,
    required this.title,
    required this.body,
    required this.footer,
  });

  final IconData icon;
  final String tag;
  final String title;
  final String body;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.isDark ? p.subCard : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: p.border),
        boxShadow: p.isDark
            ? null
            : const <BoxShadow>[
                BoxShadow(
                  color: Color(0x080F172A),
                  blurRadius: 14,
                  offset: Offset(0, 5),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: p.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 18, color: p.primary),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      tag.toUpperCase(),
                      style: T.label(8.5, p.slateMuted, spacing: 1.1),
                    ),
                    const SizedBox(height: 2),
                    Text(title, style: T.title(15, p.foreground)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            body,
            style: T.body(12.5, p.slateSecondary, height: 1.5),
          ),
          if (footer != null) ...<Widget>[
            const SizedBox(height: 10),
            Container(height: 1, color: p.hairline),
            const SizedBox(height: 9),
            Text(
              footer!,
              style: T.body(
                11.5,
                p.slateMuted,
                height: 1.5,
                weight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Text(text, style: T.label(8.5, Colors.white, spacing: 0.6)),
    );
  }
}
