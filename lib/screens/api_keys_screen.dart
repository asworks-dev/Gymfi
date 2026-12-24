// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../config/keys.dart';
import '../models/ai_config.dart';
import '../models/food_keys.dart';
import '../sheets/api_key_sheets.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/settings_ui.dart';

/// The full API keys surface: assistant credentials first, then the food
/// databases. Keys stay local unless the user explicitly exports them in a
/// separate plain-text `.env` inside a ZIP backup.
class ApiKeysScreen extends StatelessWidget {
  const ApiKeysScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final AppState state = AppScope.of(context);
    final AiConfig ai = state.aiConfig;
    final FoodKeys food = state.foodKeys;
    final int configured = <bool>[
      ai.hasGemini,
      ai.hasGroq,
      food.usda.trim().isNotEmpty,
      food.spoonacular.trim().isNotEmpty,
    ].where((bool value) => value).length;
    final bool anyAi = ai.hasAny;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: p.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        key: const ValueKey<String>('api-keys-page'),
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
                    title: 'API keys',
                    onBack: () => Navigator.of(context).pop(),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        SettingsGlowCard(
                          icon: Icons.key_rounded,
                          eyebrow: 'Local only',
                          title: 'Connect your sources',
                          body: 'Use your own quota for the assistant and the food databases. Keys stay on this device unless you explicitly add them to a ZIP export.',
                          footer: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: <Widget>[
                              _HeroPill(text: '$configured OF 4 KEYS SAVED'),
                              const _HeroPill(text: 'OPTIONAL .ENV EXPORT'),
                            ],
                          ),
                        ),
                        const SettingsSectionLabel('AI assistant'),
                        SettingsStrip(
                          key: const ValueKey<String>('settings-key-gemini'),
                          icon: Icons.auto_awesome_rounded,
                          tint: p.primary,
                          title: 'Gemini',
                          subtitle: 'Google AI Studio · primary',
                          trailing: _KeyTrailing(
                            text: ai.hasGemini ? 'set' : 'no key',
                            color: ai.hasGemini ? p.chartGreen : p.slateMuted,
                            p: p,
                          ),
                          onTap: () => showAiKeySheet(context, 'gemini'),
                          onInfo: () =>
                              showProviderPrivacySheet(context, 'gemini'),
                          infoKey: const ValueKey<String>(
                            'settings-privacy-gemini',
                          ),
                          infoTooltip: 'Gemini data use',
                        ),
                        const SizedBox(height: 10),
                        SettingsStrip(
                          key: const ValueKey<String>('settings-key-groq'),
                          icon: Icons.bolt_rounded,
                          tint: p.secondary,
                          title: 'Groq',
                          subtitle: 'GroqCloud · fast fallback',
                          trailing: _KeyTrailing(
                            text: ai.hasGroq ? 'set' : 'no key',
                            color: ai.hasGroq ? p.chartGreen : p.slateMuted,
                            p: p,
                          ),
                          onTap: () => showAiKeySheet(context, 'groq'),
                          onInfo: () =>
                              showProviderPrivacySheet(context, 'groq'),
                          infoKey: const ValueKey<String>(
                            'settings-privacy-groq',
                          ),
                          infoTooltip: 'Groq data use',
                        ),
                        const SizedBox(height: 12),
                        SettingsInfoNote(
                          icon: anyAi
                              ? Icons.swap_horiz_rounded
                              : Icons.info_outline_rounded,
                          text: !anyAi
                              ? 'Add at least one key to use the AI assistant. Nothing is sent anywhere until you ask the assistant a question.'
                              : ai.hasGemini && ai.hasGroq
                              ? 'With both keys, Gemini runs first and Groq takes over if Gemini fails.'
                              : '${ai.hasGemini ? 'Gemini' : 'Groq'} is the only assistant key. Add the other provider for automatic fallback.',
                        ),
                        const SizedBox(height: 10),
                        SettingsStrip(
                          key: const ValueKey<String>('settings-ai-web-search'),
                          icon: Icons.public_rounded,
                          tint: p.primary,
                          title: 'Web search',
                          subtitle: 'Free · no key · both assistants',
                          trailing: SettingsStatusPill(
                            text: ai.webSearch ? 'on' : 'off',
                            color: ai.webSearch ? p.chartGreen : p.slateMuted,
                          ),
                          onTap: () => state.saveAiConfig(
                            ai.copyWith(webSearch: !ai.webSearch),
                          ),
                          onInfo: () => showWebSearchInfoSheet(context),
                          infoKey: const ValueKey<String>(
                            'settings-privacy-web-search',
                          ),
                          infoTooltip: 'How free web search works',
                        ),
                        const SizedBox(height: 10),
                        const SettingsInfoNote(
                          icon: Icons.travel_explore_rounded,
                          text:
                              'No key or setup. The assistant can search a free '
                              'public index for current facts and research. Your '
                              'search words leave this device; your diary, Vault, '
                              'recipes and training stay local.',
                        ),
                        const SettingsSectionLabel('Food databases'),
                        SettingsStrip(
                          key: const ValueKey<String>('settings-key-usda'),
                          icon: Icons.restaurant_rounded,
                          tint: p.chartGreen,
                          title: 'USDA',
                          subtitle: 'FoodData Central · nutrition',
                          trailing: _KeyTrailing(
                            text: food.usda.trim().isNotEmpty
                                ? 'your key'
                                : (AppKeys.hasUsda ? 'built-in' : 'no key'),
                            color: food.usda.trim().isNotEmpty
                                ? p.chartGreen
                                : (AppKeys.hasUsda
                                      ? p.slateSecondary
                                      : p.danger),
                            p: p,
                          ),
                          onTap: () => showDbKeySheet(context, 'usda'),
                        ),
                        const SizedBox(height: 10),
                        SettingsStrip(
                          key: const ValueKey<String>(
                            'settings-key-spoonacular',
                          ),
                          icon: Icons.shopping_basket_rounded,
                          tint: p.chartOrange,
                          title: 'Spoonacular',
                          subtitle: 'Product search · 50 calls a day',
                          trailing: _KeyTrailing(
                            text: food.spoonacular.trim().isNotEmpty
                                ? 'your key'
                                : (AppKeys.hasSpoonacular
                                      ? 'built-in'
                                      : 'no key'),
                            color: food.spoonacular.trim().isNotEmpty
                                ? p.chartGreen
                                : (AppKeys.hasSpoonacular
                                      ? p.slateSecondary
                                      : p.danger),
                            p: p,
                          ),
                          onTap: () => showDbKeySheet(context, 'spoonacular'),
                        ),
                        const SizedBox(height: 10),
                        const SettingsStrip(
                          icon: Icons.public_rounded,
                          tint: Color(0xFF2563EB),
                          title: 'Open Food Facts',
                          subtitle: 'Open data · no key needed',
                          trailing: SettingsStatusPill(
                            text: 'open',
                            color: Color(0xFF2563EB),
                          ),
                        ),
                        const SizedBox(height: 10),
                        const SettingsInfoNote(
                          icon: Icons.wifi_off_rounded,
                          text: 'Offline fallback: 10 common foods (chicken, rice, egg, oats, banana, milk, yogurt, tuna, potato, bread) answer when every online source returns nothing.',
                        ),
                        const SizedBox(height: 10),
                        SettingsInfoNote(
                          icon: Icons.vpn_key_outlined,
                          text: kIsWeb
                              ? 'A saved database key replaces the built-in key for every search. On web, keys are encrypted in browser storage; a script on this site could still read them, so use keys you can rotate. A ZIP export can include them only when you choose.'
                              : 'A saved database key replaces the built-in key for every search. Leave the field empty to go back to the built-in key. Keys are kept in the device secure store. A ZIP export can include them only when you choose.',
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
                          'KEYS STAY LOCAL UNLESS YOU EXPORT THEM',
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

class _KeyTrailing extends StatelessWidget {
  const _KeyTrailing({
    required this.text,
    required this.color,
    required this.p,
  });

  final String text;
  final Color color;
  final AppColors p;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SettingsStatusPill(text: text, color: color),
        const SizedBox(width: 2),
        Icon(Icons.chevron_right_rounded, size: 17, color: p.slateMuted),
      ],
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
