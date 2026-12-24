// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymfi_flutter/app.dart';
import 'package:gymfi_flutter/models/ai_config.dart';
import 'package:gymfi_flutter/screens/api_keys_screen.dart';
import 'package:gymfi_flutter/services/ai_service.dart';
import 'package:gymfi_flutter/sheets/api_key_sheets.dart';
import 'package:gymfi_flutter/state/app_state.dart';
import 'package:gymfi_flutter/theme/app_colors.dart';
import 'package:gymfi_flutter/theme/app_theme.dart';
import 'package:gymfi_flutter/widgets/ai_chat_drawer.dart';
import 'package:gymfi_flutter/widgets/app_sheet.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  return AppState.bootstrap();
}

Widget _host(AppState state, Widget child) => AppScope(
  state: state,
  child: MaterialApp(theme: buildAppTheme(AppColors.light), home: child),
);

Widget _sheetHost(AppState state, Widget Function(BuildContext) sheet) => _host(
  state,
  Scaffold(
    body: Builder(
      builder: (BuildContext context) => Center(
        child: ElevatedButton(
          key: const ValueKey<String>('open-sheet'),
          onPressed: () => showAppSheet<void>(context: context, builder: sheet),
          child: const Text('Open'),
        ),
      ),
    ),
  ),
);

http.Response _json(Object body) => http.Response(
  jsonEncode(body),
  200,
  headers: <String, String>{'content-type': 'application/json'},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(AiService.clearModelCache);

  testWidgets('model picker has provider tabs, search and Groq free ids', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    state.saveAiConfig(const AiConfig(geminiKey: 'g', groqKey: 'k'));
    String? pickedProvider;
    String? pickedModel;
    final AiService service = AiService(
      client: MockClient((http.Request request) async {
        expect(request.url.path, endsWith('/models'));
        return _json(<String, dynamic>{
          'data': <Map<String, dynamic>>[
            <String, dynamic>{'id': 'openai/gpt-oss-120b', 'active': true},
            <String, dynamic>{'id': 'qwen/qwen3.8-27b', 'active': true},
            <String, dynamic>{
              'id': 'moonshotai/kimi-k2-instruct',
              'active': true,
            },
          ],
        });
      }),
    );

    await tester.pumpWidget(
      _sheetHost(
        state,
        (BuildContext _) => AiModelSheet(
          config: state.aiConfig,
          service: service,
          onPick: (String provider, String model) {
            pickedProvider = provider;
            pickedModel = model;
          },
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey<String>('open-sheet')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('ai-provider-gemini')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('ai-provider-groq')),
      findsOneWidget,
    );
    expect(
      find.byKey(
        const ValueKey<String>('ai-model-option-gemini-flash-lite-latest'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey<String>('ai-provider-groq')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('ai-model-option-openai/gpt-oss-120b')),
      findsOneWidget,
    );
    expect(find.text('FREE'), findsWidgets);
    // Paid or unclassified live ids are not in the free-only list.
    expect(
      find.byKey(
        const ValueKey<String>('ai-model-option-moonshotai/kimi-k2-instruct'),
      ),
      findsNothing,
    );

    final Finder search = find.descendant(
      of: find.byKey(const ValueKey<String>('ai-model-search')),
      matching: find.byType(TextField),
    );
    await tester.enterText(search, 'qwen');
    await tester.pump();

    expect(
      find.byKey(const ValueKey<String>('ai-model-option-qwen/qwen3.8-27b')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('ai-model-option-openai/gpt-oss-120b')),
      findsNothing,
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('ai-model-option-qwen/qwen3.8-27b')),
    );
    await tester.pumpAndSettle();

    expect(pickedProvider, 'groq');
    expect(pickedModel, 'qwen/qwen3.8-27b');
  });

  testWidgets('the picker reads the key on open and explains a bad key', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    state.saveAiConfig(const AiConfig(groqKey: 'bad-key'));
    final AiService service = AiService(
      client: MockClient((_) async => http.Response('{}', 401)),
    );

    await tester.pumpWidget(
      _sheetHost(
        state,
        (BuildContext _) => AiModelSheet(
          config: state.aiConfig,
          service: service,
          onPick: (String provider, String model) {},
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey<String>('open-sheet')));
    await tester.pumpAndSettle();

    expect(find.textContaining('rejected that key'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('ai-model-option-openai/gpt-oss-120b')),
      findsOneWidget,
    );
  });

  testWidgets('a Groq key finds models and saves one with a slash', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    final MockClient client = MockClient((http.Request request) async {
      if (request.url.path.endsWith('/models')) {
        return _json(<String, dynamic>{
          'data': <Map<String, dynamic>>[
            <String, dynamic>{'id': 'openai/gpt-oss-120b', 'active': true},
            <String, dynamic>{'id': 'qwen/qwen3.8-27b', 'active': true},
            <String, dynamic>{'id': 'whisper-large-v3', 'active': true},
          ],
        });
      }
      return _json(<String, dynamic>{
        'choices': <Map<String, dynamic>>[
          <String, dynamic>{
            'message': <String, dynamic>{'content': 'OK'},
          },
        ],
      });
    });

    await tester.pumpWidget(
      _sheetHost(
        state,
        (BuildContext _) => AiKeySheet(
          provider: 'groq',
          aiService: AiService(client: client),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey<String>('open-sheet')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('ai-key-field')),
        matching: find.byType(TextField),
      ),
      'gsk_test',
    );
    await tester.tap(find.byKey(const ValueKey<String>('groq-find-models')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      find.byKey(const ValueKey<String>('groq-model-openai/gpt-oss-120b')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('groq-model-qwen/qwen3.8-27b')),
      findsOneWidget,
    );
    // Audio models are not chat models.
    expect(
      find.byKey(const ValueKey<String>('groq-model-whisper-large-v3')),
      findsNothing,
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('groq-model-qwen/qwen3.8-27b')),
    );
    await tester.pump();

    final TextField modelField = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const ValueKey<String>('ai-model-field')),
        matching: find.byType(TextField),
      ),
    );
    expect(modelField.controller!.text, 'qwen/qwen3.8-27b');

    await tester.tap(find.byKey(const ValueKey<String>('save-key')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(state.aiConfig.groqKey, 'gsk_test');
    expect(state.aiConfig.groqModel, 'qwen/qwen3.8-27b');
    expect(state.aiConfig.preferredProvider, isEmpty);
  });

  testWidgets('the Groq privacy sheet names the exact setting and date', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await tester.pumpWidget(
      _sheetHost(
        state,
        (BuildContext _) => const ProviderPrivacySheet(provider: 'groq'),
      ),
    );
    await tester.tap(find.byKey(const ValueKey<String>('open-sheet')));
    await tester.pumpAndSettle();

    expect(find.text('GROQCLOUD'), findsOneWidget);
    expect(find.text('Data Controls → Zero Data Retention'), findsOneWidget);
    expect(find.text('CHECKED 2026-12-13'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('privacy-link')), findsOneWidget);
    expect(
      find.textContaining('console.groq.com/settings/data-controls'),
      findsOneWidget,
    );
    expect(find.textContaining('does not train'), findsOneWidget);
  });

  testWidgets('web search help says no key is needed', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await tester.pumpWidget(
      _sheetHost(
        state,
        (BuildContext _) => const ProviderPrivacySheet(data: webSearchPrivacy),
      ),
    );
    await tester.tap(find.byKey(const ValueKey<String>('open-sheet')));
    await tester.pumpAndSettle();

    expect(find.text('FreeSerp · no key needed'), findsOneWidget);
    expect(find.textContaining('Nothing to add'), findsOneWidget);
    expect(find.textContaining('No account, key or setup'), findsOneWidget);
    expect(find.text('CHECKED 2026-12-13'), findsOneWidget);
  });

  testWidgets('the API keys list opens Gemini and Groq privacy help', (
    WidgetTester tester,
  ) async {
    final AppState state = await _state();
    await tester.pumpWidget(_host(state, const ApiKeysScreen()));
    await tester.pump();

    expect(
      find.byKey(const ValueKey<String>('settings-key-groq')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('settings-privacy-groq')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('settings-privacy-web-search')),
      findsOneWidget,
    );
    expect(find.text('FREE · NO KEY · BOTH ASSISTANTS'), findsOneWidget);
    expect(find.textContaining('Add at least one key'), findsOneWidget);

    await state.saveAiConfig(const AiConfig(groqKey: 'x'));
    await tester.pump();
    expect(
      find.textContaining('Groq is the only assistant key'),
      findsOneWidget,
    );
    expect(find.text('FREE · NO KEY · BOTH ASSISTANTS'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey<String>('settings-privacy-groq')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Data Controls → Zero Data Retention'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('privacy-link')), findsOneWidget);
  });
}
