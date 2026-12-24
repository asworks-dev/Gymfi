// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models/ai_config.dart';
import '../models/food_keys.dart';
import '../services/ai_service.dart';
import '../services/food_service.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/app_sheet.dart';
import '../widgets/common.dart';

Future<void> showAiKeySheet(BuildContext context, String provider) =>
    showAppSheet<void>(
      context: context,
      builder: (BuildContext _) => AiKeySheet(provider: provider),
    );

Future<void> showDbKeySheet(BuildContext context, String database) =>
    showAppSheet<void>(
      context: context,
      builder: (BuildContext _) => DbKeySheet(database: database),
    );

Future<void> showProviderPrivacySheet(BuildContext context, String provider) =>
    showAppSheet<void>(
      context: context,
      builder: (BuildContext _) => ProviderPrivacySheet(provider: provider),
    );

Future<void> showWebSearchInfoSheet(BuildContext context) => showAppSheet<void>(
  context: context,
  builder: (BuildContext _) =>
      const ProviderPrivacySheet(data: webSearchPrivacy),
);

/// The exact data-use control for one provider, with the page it was checked
/// against. The app cannot change these settings; it can only explain them.
class ProviderPrivacy {
  const ProviderPrivacy({
    required this.title,
    required this.setting,
    required this.summary,
    required this.steps,
    required this.url,
    required this.checked,
  });

  final String title;
  final String setting;
  final String summary;
  final List<String> steps;
  final String url;
  final String checked;
}

const ProviderPrivacy geminiPrivacy = ProviderPrivacy(
  title: 'Google AI Studio',
  setting: 'Paid Services / Cloud billing',
  summary:
      'On the free tier, Google uses your prompts and answers to improve its '
      'products. There is no free-tier toggle. Enable Cloud billing on the '
      "key's project to move to Paid Services; then prompts are not used to "
      'improve Google products.',
  steps: <String>[
    'Open AI Studio → API keys and find this key.',
    'Read the Plan column for its project.',
    'If it says Free, open Google Cloud billing for that project and enable billing.',
    'Return here and test the key again.',
  ],
  url: 'https://ai.google.dev/gemini-api/terms',
  checked: '2026-12-13',
);

const ProviderPrivacy groqPrivacy = ProviderPrivacy(
  title: 'GroqCloud',
  setting: 'Data Controls → Zero Data Retention',
  summary:
      'Groq does not train on API inputs or outputs by default. It can keep '
      'requests for reliability checks for up to 30 days. Zero Data Retention '
      'stops that retention; it also turns off features that need stored data.',
  steps: <String>[
    'Open console.groq.com and sign in.',
    'Open Settings → Data Controls.',
    'Turn on Zero Data Retention (ZDR).',
    'Return here and test the key again.',
  ],
  url: 'https://console.groq.com/settings/data-controls',
  checked: '2026-12-13',
);

ProviderPrivacy privacyFor(String provider) =>
    provider == 'groq' ? groqPrivacy : geminiPrivacy;

const ProviderPrivacy webSearchPrivacy = ProviderPrivacy(
  title: 'Free web search',
  setting: 'FreeSerp · no key needed',
  summary:
      'No account, key or setup is needed. GymFi sends the search words to '
      'FreeSerp, a free public web index. The results are public pages. '
      'FreeSerp may rate-limit the free service, and the search words leave '
      'this device. The assistant still uses your own data for your diary, '
      'Vault, recipes and training.',
  steps: <String>[
    'Nothing to add: the app connects on its own when web search is on.',
    'Ask the assistant a question about a current fact, product or research.',
    'The answer names the source it used.',
    'Turn this row off to stop all web searches for both providers.',
  ],
  url: 'https://freeserp.ai/',
  checked: '2026-12-13',
);

class ProviderPrivacySheet extends StatelessWidget {
  const ProviderPrivacySheet({super.key, this.provider, this.data});

  /// `gemini` or `groq` when [data] is not supplied.
  final String? provider;
  final ProviderPrivacy? data;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final ProviderPrivacy data = this.data ?? privacyFor(provider ?? 'gemini');
    return SheetFrame(
      title: data.title,
      subtitle: 'Privacy & data use',
      onClose: () => Navigator.of(context).pop(),
      bodyPadding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.verified_user_outlined, size: 15, color: p.primary),
              const SizedBox(width: 7),
              Text(
                'CHECKED ${data.checked}',
                style: T.label(7, p.primary, spacing: 1.2),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: p.primary.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: p.primary.withValues(alpha: 0.16)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('SETTING', style: T.label(7, p.slateMuted, spacing: 1.1)),
                const SizedBox(height: 4),
                Text(
                  data.setting,
                  style: T.body(13, p.foreground, weight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  data.summary,
                  style: T.body(11.5, p.slateSecondary).copyWith(height: 1.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const FieldLabel('Steps'),
          const SizedBox(height: 7),
          for (int i = 0; i < data.steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 20,
                    height: 20,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: p.primary.withValues(alpha: 0.10),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${i + 1}',
                      style: T.label(7, p.primary, spacing: 0),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      data.steps[i],
                      style: T
                          .body(11.5, p.slateSecondary)
                          .copyWith(height: 1.45),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          InkWell(
            key: const ValueKey<String>('privacy-link'),
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: data.url));
              if (context.mounted) showToast(context, 'Link copied');
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: <Widget>[
                  Icon(Icons.link_rounded, size: 15, color: p.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      data.url,
                      style: T
                          .label(7.5, p.primary, spacing: 0.2)
                          .copyWith(height: 1.4),
                    ),
                  ),
                  Icon(Icons.copy_rounded, size: 14, color: p.slateMuted),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'This is a summary of the provider page on the checked date, not '
            'legal advice. The provider can change the setting or its wording.',
            style: T
                .label(6.8, p.slateMuted, spacing: 0.5)
                .copyWith(height: 1.5),
          ),
        ],
      ),
    );
  }
}

class AiKeySheet extends StatefulWidget {
  const AiKeySheet({super.key, required this.provider, this.aiService});

  /// `gemini` or `groq`.
  final String provider;

  /// Injected by tests; the app uses the live service.
  final AiService? aiService;

  @override
  State<AiKeySheet> createState() => _AiKeySheetState();
}

class _AiKeySheetState extends State<AiKeySheet> {
  final TextEditingController _key = TextEditingController();
  final TextEditingController _model = TextEditingController();
  late final AiService _ai = widget.aiService ?? AiService();

  bool _ready = false;
  bool _reveal = false;
  bool _testing = false;
  bool _saving = false;
  bool _testOk = false;
  bool _loadingModels = false;
  Timer? _modelDebounce;
  List<GroqModelInfo> _models = const <GroqModelInfo>[];
  String _modelNote = '';
  String? _message;

  String get _title => widget.provider == 'groq' ? 'Groq' : 'Google AI Studio';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    final AiConfig config = AppScope.read(context).aiConfig;
    _key.text = widget.provider == 'groq' ? config.groqKey : config.geminiKey;
    _model.text = widget.provider == 'groq'
        ? config.groqModel
        : config.geminiModel;
    _ready = true;
  }

  @override
  void dispose() {
    _modelDebounce?.cancel();
    _key.dispose();
    _model.dispose();
    super.dispose();
  }

  AiConfig _config(AppState state) {
    final String key = _key.text.trim();
    final String model = _model.text.trim();
    return widget.provider == 'groq'
        ? state.aiConfig.copyWith(groqKey: key, groqModel: model)
        : state.aiConfig.copyWith(geminiKey: key, geminiModel: model);
  }

  Future<void> _test() async {
    FocusScope.of(context).unfocus();
    final AppState state = AppScope.read(context);
    setState(() {
      _testing = true;
      _message = null;
    });
    try {
      final String message = await _ai.testConnection(
        _config(state),
        widget.provider,
      );
      if (!mounted) return;
      setState(() {
        _message = message;
        _testOk = true;
      });
      if (widget.provider == 'groq') await _loadModels();
    } on AiException catch (error) {
      if (!mounted) return;
      setState(() {
        _message = error.message;
        _testOk = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _message = 'Could not reach the provider. Check your connection.';
        _testOk = false;
      });
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  /// A real Groq key is long. Wait for a pause, then read the free ids so the
  /// user does not have to press a button.
  void _onKeyChanged() {
    if (widget.provider != 'groq') return;
    _modelDebounce?.cancel();
    if (_key.text.trim().length < 10) return;
    _modelDebounce = Timer(const Duration(milliseconds: 650), _loadModels);
  }

  Future<void> _loadModels() async {
    final String key = _key.text.trim();
    if (key.isEmpty) {
      setState(() {
        _modelNote = 'Enter a Groq key first.';
        _models = const <GroqModelInfo>[];
      });
      return;
    }
    setState(() {
      _loadingModels = true;
      _modelNote = '';
    });
    final GroqModelCatalog catalog = await _ai.groqModels(key);
    if (!mounted) return;
    final List<GroqModelInfo> free = catalog.models
        .where((GroqModelInfo model) => model.free)
        .toList(growable: false);
    final List<GroqModelInfo> shown = free.isNotEmpty
        ? free
        : <GroqModelInfo>[
            for (final String id in AiConfig.fallbackGroqModels)
              GroqModelInfo(
                id,
                free: AiService.knownFreeGroqModels.contains(id),
              ),
          ];
    setState(() {
      _loadingModels = false;
      _models = shown;
      _modelNote = catalog.error.isNotEmpty
          ? catalog.error
          : free.isEmpty
          ? 'No free-tier model is listed for this key. Showing the built-in free list.'
          : '';
      if (_models.isNotEmpty &&
          !_models.any(
            (GroqModelInfo model) => model.id == _model.text.trim(),
          )) {
        _model.text = _models.first.id;
      }
    });
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final String model = _model.text.trim().isEmpty
        ? (widget.provider == 'groq'
              ? AiConfig.defaultGroqModel
              : AiConfig.defaultGeminiModel)
        : _model.text.trim();
    _model.text = model;
    if (!RegExp(r'^[A-Za-z0-9][A-Za-z0-9._/-]{1,99}$').hasMatch(model)) {
      setState(() {
        _message = 'The model name can use letters, numbers, dots, dashes, underscores and slashes.';
        _testOk = false;
      });
      return;
    }
    setState(() => _saving = true);
    final AppState state = AppScope.read(context);
    final bool saved = await state.saveAiConfig(_config(state));
    if (!mounted) return;
    setState(() => _saving = false);
    if (!saved) {
      setState(() {
        _message = 'Saved for this session only. The system secure store is unavailable.';
        _testOk = false;
      });
      return;
    }
    showToast(context, '$_title key saved');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final String link = widget.provider == 'groq'
        ? 'console.groq.com/keys'
        : 'aistudio.google.com/apikey';
    return SheetFrame(
      title: _title,
      subtitle: widget.provider == 'groq'
          ? 'GroqCloud · fast automatic fallback'
          : 'Gemini · primary assistant',
      onClose: () => Navigator.of(context).pop(),
      bodyPadding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      footer: PrimaryButton(
        key: const ValueKey<String>('save-key'),
        label: _saving ? 'Saving…' : 'Save key',
        height: 52,
        onPressed: _saving || _testing ? null : _save,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const FieldLabel('API key'),
          const SizedBox(height: 6),
          AppField(
            key: const ValueKey<String>('ai-key-field'),
            controller: _key,
            hint: widget.provider == 'groq' ? 'gsk_…' : 'AIza…',
            obscureText: !_reveal,
            onChanged: (_) {
              setState(() {});
              _onKeyChanged();
            },
            suffix: _EyeButton(
              revealed: _reveal,
              onTap: () => setState(() => _reveal = !_reveal),
            ),
          ),
          const SizedBox(height: 12),
          const FieldLabel('Model'),
          const SizedBox(height: 6),
          AppField(
            key: const ValueKey<String>('ai-model-field'),
            controller: _model,
            fontSize: 14,
            hint: widget.provider == 'groq'
                ? AiConfig.defaultGroqModel
                : AiConfig.defaultGeminiModel,
          ),
          if (widget.provider == 'groq') ...<Widget>[
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'FREE-TIER MODELS FROM YOUR KEY',
                    style: T.label(6.8, p.slateMuted, spacing: 0.8),
                  ),
                ),
                TextButton(
                  key: const ValueKey<String>('groq-find-models'),
                  onPressed: _loadingModels ? null : _loadModels,
                  child: Text(
                    _loadingModels ? 'Finding…' : 'Find models',
                    style: T.label(7.2, p.primary, spacing: 0.6),
                  ),
                ),
              ],
            ),
            if (_models.isNotEmpty)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final GroqModelInfo model in _models)
                    ChipButton(
                      key: ValueKey<String>('groq-model-${model.id}'),
                      label: model.free ? '${model.id} · free' : model.id,
                      active: _model.text.trim() == model.id,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      onTap: () => setState(() => _model.text = model.id),
                    ),
                ],
              ),
            if (_modelNote.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                _modelNote,
                style: T
                    .label(6.8, p.danger, spacing: 0.4)
                    .copyWith(height: 1.4),
              ),
            ],
          ],
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: GlassButton(
                  label: _testing ? 'Testing…' : 'Test key',
                  icon: Icons.bolt_rounded,
                  height: 42,
                  radius: 16,
                  onPressed: _testing ? null : _test,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  link,
                  textAlign: TextAlign.right,
                  style: T.label(7, p.slateMuted, spacing: 0.2),
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey<String>('provider-privacy'),
              onPressed: () =>
                  showProviderPrivacySheet(context, widget.provider),
              icon: Icon(
                Icons.verified_user_outlined,
                size: 14,
                color: p.primary,
              ),
              label: Text(
                'Privacy & data use',
                style: T.label(7.2, p.primary, spacing: 0.4),
              ),
            ),
          ),
          if (_message != null) ...<Widget>[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  _testOk ? Icons.check_circle_rounded : Icons.error_rounded,
                  size: 14,
                  color: _testOk ? p.chartGreen : p.danger,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    _message!,
                    style: T
                        .label(
                          7.5,
                          _testOk ? p.chartGreen : p.danger,
                          spacing: 0.5,
                        )
                        .copyWith(height: 1.4),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: p.primary.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: p.primary.withValues(alpha: 0.16)),
            ),
            child: Text(
              widget.provider == 'groq'
                  ? 'GROQ HAS NO BUILT-IN WEB SEARCH. GYMFI ADDS A FREE, KEYLESS WEB SEARCH TOOL FOR BOTH PROVIDERS, SO GROQ CAN LOOK UP CURRENT FACTS TOO.'
                  : _key.text.trim().isEmpty
                  ? 'NO KEY SAVED FOR THIS PROVIDER. ADD A KEY TO USE THE ASSISTANT.'
                  : 'BOTH KEYS? GEMINI RUNS FIRST AND GROQ TAKES OVER AUTOMATICALLY IF GEMINI FAILS.',
              style: T
                  .label(7.2, p.primary, spacing: 0.8)
                  .copyWith(height: 1.55),
            ),
          ),
        ],
      ),
    );
  }
}

class DbKeySheet extends StatefulWidget {
  const DbKeySheet({super.key, required this.database});

  /// `usda` or `spoonacular`.
  final String database;

  @override
  State<DbKeySheet> createState() => _DbKeySheetState();
}

class _DbKeySheetState extends State<DbKeySheet> {
  final TextEditingController _key = TextEditingController();
  bool _ready = false;
  bool _reveal = false;
  bool _testing = false;
  bool _saving = false;
  String? _error;
  String? _testMessage;
  bool _testOk = false;

  String get _title =>
      widget.database == 'usda' ? 'USDA FoodData Central' : 'Spoonacular';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    final FoodKeys keys = AppScope.read(context).foodKeys;
    _key.text = widget.database == 'usda' ? keys.usda : keys.spoonacular;
    _ready = true;
  }

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _test() async {
    setState(() {
      _testing = true;
      _testMessage = null;
    });
    final String? error = await FoodService().testKey(
      widget.database,
      _key.text,
    );
    if (!mounted) return;
    setState(() {
      _testing = false;
      _testOk = error == null;
      _testMessage = error ?? '$_title key works.';
    });
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    final AppState state = AppScope.read(context);
    final String value = _key.text.trim();
    final bool saved = await state.saveFoodKeys(
      widget.database == 'usda'
          ? state.foodKeys.copyWith(usda: value)
          : state.foodKeys.copyWith(spoonacular: value),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (!saved) {
      setState(() {
        _error = 'Saved for this session only. The system secure store is unavailable.';
      });
      return;
    }
    showToast(context, '$_title key saved');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final bool usda = widget.database == 'usda';
    return SheetFrame(
      title: _title,
      subtitle: usda ? 'Nutrition search database' : 'Product search database',
      onClose: () => Navigator.of(context).pop(),
      bodyPadding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          OutlinedButton.icon(
            key: const ValueKey<String>('test-key'),
            onPressed: _testing || _saving ? null : _test,
            icon: _testing
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.wifi_tethering_rounded, size: 16),
            label: Text(_testing ? 'Testing…' : 'Test key'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
              foregroundColor: p.foreground,
              side: BorderSide(color: p.border),
            ),
          ),
          const SizedBox(height: 8),
          PrimaryButton(
            key: const ValueKey<String>('save-key'),
            label: _saving ? 'Saving…' : 'Save key',
            height: 46,
            onPressed: _testing || _saving ? null : _save,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const FieldLabel('API key'),
          const SizedBox(height: 6),
          AppField(
            key: const ValueKey<String>('db-key-field'),
            controller: _key,
            hint: usda ? 'USDA key' : 'Spoonacular key',
            obscureText: !_reveal,
            suffix: _EyeButton(
              revealed: _reveal,
              onTap: () => setState(() => _reveal = !_reveal),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            usda
                ? 'fdc.nal.usda.gov/api-key-signup'
                : 'spoonacular.com/food-api',
            style: T.label(7, p.slateMuted, spacing: 0.2),
          ),
          const SizedBox(height: 16),
          Text(
            'LEAVE THIS EMPTY TO USE THE BUILT-IN KEY. A SAVED KEY STAYS ON THIS DEVICE AND IS NEVER PART OF A BACKUP.',
            style: T
                .label(7.2, p.slateMuted, spacing: 0.8)
                .copyWith(height: 1.55),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: T.label(7.5, p.danger, spacing: 0.5).copyWith(height: 1.4),
            ),
          ],
          if (_testMessage != null) ...<Widget>[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  _testOk ? Icons.check_circle_rounded : Icons.error_rounded,
                  size: 14,
                  color: _testOk ? p.chartGreen : p.danger,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    _testMessage!,
                    style: T
                        .label(
                          7.5,
                          _testOk ? p.chartGreen : p.danger,
                          spacing: 0.5,
                        )
                        .copyWith(height: 1.4),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _EyeButton extends StatelessWidget {
  const _EyeButton({required this.revealed, required this.onTap});

  final bool revealed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return IconButton(
      onPressed: onTap,
      iconSize: 18,
      color: p.slateMuted,
      tooltip: revealed ? 'Hide key' : 'Show key',
      icon: Icon(
        revealed ? Icons.visibility_off_rounded : Icons.visibility_rounded,
      ),
    );
  }
}
