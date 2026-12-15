import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/app_backup.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/settings_ui.dart';

/// Legal notices and credits for the parts GymFi is built from.
///
/// The GymMane license (GPL-3.0 with an additional term under section 7(b))
/// requires the notice "Based on GymMane by InlitX" wherever the app shows
/// its legal notices. This screen is that place.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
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
                          icon: Icons.balance_rounded,
                          eyebrow: 'About & licenses',
                          title: 'GymFi',
                          body:
                              'Version ${AppBackup.currentAppVersion} '
                              '(build ${AppBackup.currentBuild}). Your food, '
                              'training and progress stay on this device.',
                          footer: const Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: <Widget>[
                              _HeroPill(text: 'GPL-3.0 ONLY'),
                              _HeroPill(text: 'BASED ON GYMMANE'),
                            ],
                          ),
                        ),
                        const SettingsSectionLabel('Credits'),
                        const SettingsInfoNote(
                          icon: Icons.fitness_center_rounded,
                          text:
                              'Based on GymMane by InlitX\n'
                              'GymFi uses the GymMane exercise library, '
                              'exercise illustrations, body drawings and '
                              'workout flow. GymMane is Copyright (C) 2026 '
                              'InlitX and licensed under GPL-3.0-only with an '
                              'additional attribution term.\n'
                              'https://github.com/InlitX/GymMane',
                        ),
                        const SizedBox(height: 10),
                        const SettingsInfoNote(
                          icon: Icons.brush_rounded,
                          text:
                              'Exercise illustrations\n'
                              'From Workout Guide by Bryl Lim '
                              '(https://github.com/bryllim/workout-guide), '
                              'which builds on Everkinetic '
                              '(https://github.com/everkinetic/data), and from '
                              'Open Exercise Art by Alex Mollard '
                              '(https://github.com/AlexMollard/Open-Exercise-Art). '
                              'All under CC BY-SA 4.0 '
                              '(https://creativecommons.org/licenses/by-sa/4.0/). '
                              'Changes: frames are stored as path data and '
                              'tinted for the app.',
                        ),
                        const SizedBox(height: 10),
                        const SettingsInfoNote(
                          icon: Icons.text_fields_rounded,
                          text:
                              'Font\n'
                              'Plus Jakarta Sans, by The Plus Jakarta Sans '
                              'Project Authors, under the SIL Open Font '
                              'License 1.1.',
                        ),
                        const SettingsSectionLabel('License'),
                        const SettingsInfoNote(
                          icon: Icons.gavel_rounded,
                          text:
                              'GymFi is free software: you can redistribute it '
                              'and/or modify it under the terms of the GNU '
                              'General Public License version 3 only, as '
                              'published by the Free Software Foundation. It '
                              'comes with no warranty. The full license, '
                              'credits and source code ship with the project.',
                        ),
                        const SizedBox(height: 10),
                        SettingsStrip(
                          key: const ValueKey<String>('about-licenses'),
                          icon: Icons.description_outlined,
                          title: 'Open-source licenses',
                          subtitle: 'Flutter packages and bundled notices',
                          onTap: () => showLicensePage(
                            context: context,
                            applicationName: 'GymFi',
                            applicationVersion:
                                '${AppBackup.currentAppVersion} '
                                '(build ${AppBackup.currentBuild})',
                            applicationLegalese:
                                'Based on GymMane by InlitX\n'
                                'GNU GPL v3.0 only. No warranty.',
                            applicationIcon: Image.asset(
                              'assets/icon.png',
                              width: 48,
                              height: 48,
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
                          style: T.label(7, p.slateMuted, spacing: 1.3),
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

class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Text(text, style: T.label(6.6, Colors.white, spacing: 0.9)),
    );
  }
}
