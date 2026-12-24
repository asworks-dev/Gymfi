// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../ai/ai_agent.dart';
import '../ai/ai_prompt.dart';
import '../ai/dictation.dart';
import '../ai/ai_toolbox.dart';
import '../app.dart';
import '../models/ai_chat.dart';
import '../models/ai_config.dart';
import '../models/food_entry.dart';
import '../models/json_helpers.dart';
import '../services/ai_service.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/ai_artifact_card.dart';
import '../widgets/ai_mark.dart';
import '../widgets/ai_chat_drawer.dart';
import '../widgets/app_sheet.dart';
import '../widgets/common.dart';
import '../widgets/confirm_sheet.dart';
import '../widgets/stats_ui.dart';
import 'api_keys_screen.dart';

/// The full-screen assistant. It keeps the conversation in [AppState], so a
/// saved chat survives a restart, and it drives the tool loop in [AiAgent].
class AiChatScreen extends StatefulWidget {
  const AiChatScreen({
    super.key,
    this.client,
    this.chatId,
    this.initialMessage,
  });

  /// Injectable for tests; production uses the real provider client.
  final AiChatClient? client;

  /// A saved chat to reopen. Null starts a new chat on the first message.
  final String? chatId;

  /// A message to send as soon as the screen opens, used by the scanner when
  /// no food database knows a barcode.
  final String? initialMessage;

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen>
    with WidgetsBindingObserver {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final stt.SpeechToText _speech = stt.SpeechToText();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late final AiService _service = AiService();

  String? _chatId;
  bool _busy = false;
  String _streamingText = '';
  int _streamTicks = 0;
  bool _listening = false;
  bool _speechReady = false;
  int _dictationRestarts = 0;
  Timer? _dictationRestart;
  final DictationSession _dictation = DictationSession();
  int _answerSession = 0;
  String? _error;
  final Set<String> _loggedProposalIds = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _chatId = widget.chatId;
    _scrollToEnd();
    final String? first = widget.initialMessage?.trim();
    if (first != null && first.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _send(first);
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dictationRestart?.cancel();
    _input.dispose();
    _scroll.dispose();
    _speech.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // A permission dialog or a call can pause the recognizer while the user
    // still wants the microphone. Reopen it when the app comes back.
    if (!_dictation.wanted || _speech.isListening) return;
    _scheduleDictationResume(_dictation.session);
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _toggleListening() async {
    if (_dictation.wanted) {
      await _stopListening();
      return;
    }
    FocusScope.of(context).unfocus();
    _dictationRestarts = 0;
    await _startRecognition();
  }

  /// Starts one recognizer session. The text that is already in the field is
  /// the base, so a resumed recording adds to the words that are already there.
  Future<void> _startRecognition() async {
    if (!mounted) return;
    final int session = _dictation.start(_input.text);
    try {
      if (!_speechReady) {
        final bool available = await _speech.initialize(
          onStatus: (String status) {
            if (!mounted || !_dictation.accepts(session)) return;
            // The operating system can end a session after a pause. Keep the
            // words and open a new session instead of leaving the user with a
            // dead microphone and a half sentence.
            if (status == 'done' || status == 'notListening') {
              if (_dictation.shouldResume(session)) {
                _scheduleDictationResume(session);
              }
            }
          },
        );
        if (!available) {
          _dictation.stop();
          setState(() {
            _listening = false;
            _error = 'Speech recognition is not available here. On Android, grant microphone permission or type instead.';
          });
          return;
        }
        _speechReady = true;
      }
      setState(() {
        _error = null;
        _listening = true;
      });
      await _speech.listen(
        onResult: (SpeechRecognitionResult result) {
          // The DictationSession accepts the final result even after the stop
          // button. Only send, a new chat or a chat switch drops it.
          if (!mounted) return;
          final String? combined = _dictation.merge(
            session,
            result.recognizedWords,
          );
          if (combined == null) return;
          setState(() => _input.text = combined);
        },
        listenOptions: stt.SpeechListenOptions(
          listenFor: const Duration(minutes: 5),
          // A mid-sentence pause must not cut the recording. The session ends
          // on the visible stop button or when the five-minute cap is reached.
          pauseFor: const Duration(minutes: 5),
          partialResults: true,
          cancelOnError: false,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      _dictation.stop();
      _speechReady = false;
      setState(() {
        _listening = false;
        _error = 'Could not start the microphone. Try again.';
      });
    }
  }

  /// Reopens the microphone after the system ends a session without the user
  /// asking. Forty restarts is far above a normal talk; the guard only stops a
  /// broken recognizer from looping forever.
  void _scheduleDictationResume(int session) {
    if (!mounted || !_dictation.shouldResume(session)) return;
    _dictationRestart?.cancel();
    // Android can deliver the final words of the old session just after the
    // status callback. Give them time to land before the new session starts,
    // so the last word is not dropped.
    _dictationRestart = Timer(const Duration(milliseconds: 600), () {
      if (!mounted || !_dictation.shouldResume(session)) return;
      if (_dictationRestarts >= 40) {
        _dictation.stop();
        setState(() {
          _listening = false;
          _error = 'The microphone kept stopping. Tap the mic to continue.';
        });
        return;
      }
      _dictationRestarts++;
      unawaited(_startRecognition());
    });
  }

  Future<void> _stopListening() async {
    // Do not invalidate the session here. The final result arrives after stop
    // and must be allowed to write its last words into the field.
    _dictation.stop();
    _dictationRestart?.cancel();
    await _speech.stop();
    if (mounted) setState(() => _listening = false);
  }

  /// Drops a late recognition callback. The old transcript cannot return after
  /// send, a new chat or a chat switch.
  void _cancelSpeech() {
    _dictation.cancel();
    _dictationRestart?.cancel();
    if (_listening) {
      _listening = false;
    }
    unawaited(_speech.cancel());
  }

  /// Stops waiting for the current answer. A late reply from the provider is
  /// ignored, so it cannot land in a newer chat or overwrite a newer answer.
  void _stopAnswer() {
    _answerSession++;
    if (!mounted) return;
    setState(() {
      _busy = false;
      _streamingText = '';
      _error = 'Answer stopped.';
    });
  }

  Future<void> _send([String? preset]) async {
    final String text = (preset ?? _input.text).trim();
    if (text.isEmpty || _busy) return;
    final int answerSession = ++_answerSession;
    final AppState state = AppScope.read(context);
    final AiConfig config = state.aiConfig;
    if (!config.hasAny) {
      setState(() {
        _input.text = text;
        _error = 'Add a Gemini or Groq key in API keys to start.';
      });
      return;
    }

    AiChat? chat = state.aiChatById(_chatId);
    if (chat == null) {
      chat = state.startAiChat();
      _chatId = chat.id;
    }
    final List<AiChatMessage> history = List<AiChatMessage>.of(chat.messages);
    final int now = DateTime.now().millisecondsSinceEpoch;
    state.addAiChatMessage(
      chat.id,
      AiChatMessage(
        id: state.uuid.v4(),
        role: 'user',
        text: text,
        timestamp: now,
      ),
    );
    _cancelSpeech();
    _input.clear();
    setState(() {
      _busy = true;
      _streamingText = '';
      _streamTicks = 0;
      _error = null;
    });
    _scrollToEnd();

    try {
      final AiAgent agent = AiAgent(
        client: widget.client ?? _service,
        toolbox: AiToolbox(
          state: state,
          confirmVaultWrite: (String title, String message) => showConfirmSheet(
            context,
            title: title,
            message: message,
            confirmLabel: 'Allow Vault change',
            icon: Icons.storage_rounded,
          ),
        ),
        config: config,
        system: buildAiSystemPrompt(state, text),
      );
      final AiExchange exchange = await agent.ask(
        history: history,
        userText: text,
        onText: (String chunk) {
          if (!mounted || answerSession != _answerSession) return;
          setState(() {
            _streamingText = chunk.isEmpty ? '' : '$_streamingText$chunk';
          });
          _streamTicks++;
          if (_streamTicks % 8 == 0) _scrollToEnd();
        },
      );
      if (!mounted || answerSession != _answerSession) return;
      setState(() => _streamingText = '');
      state.addAiChatMessage(
        chat.id,
        AiChatMessage(
          id: state.uuid.v4(),
          role: 'assistant',
          text: exchange.text,
          timestamp: DateTime.now().millisecondsSinceEpoch,
          artifact: exchange.artifact,
        ),
      );
    } on AiException catch (error) {
      if (mounted && answerSession == _answerSession) {
        setState(() {
          _streamingText = '';
          _error = error.message;
        });
      }
    } catch (_) {
      if (mounted && answerSession == _answerSession) {
        setState(() {
          _streamingText = '';
          _error = 'The assistant could not answer. Check your connection and try again.';
        });
      }
    } finally {
      if (mounted && answerSession == _answerSession) {
        setState(() {
          _busy = false;
          _streamingText = '';
        });
        _scrollToEnd();
      }
    }
  }

  void _logProposal(AiChatMessage message) {
    final AiArtifact? artifact = message.artifact;
    final String? chatId = _chatId;
    if (artifact == null || artifact.kind != 'proposed' || chatId == null) {
      return;
    }
    if (!_loggedProposalIds.add(message.id)) return;
    final List<FoodDraft> drafts = <FoodDraft>[
      for (final Map<String, dynamic> item in jMapList(artifact.data['items']))
        FoodDraft(
          name: jStr(item['name'], 'Food'),
          amount: jNum(item['amount'], 1),
          amountType: jStr(item['amountType'], 'serving'),
          calories: jNum(item['calories']),
          protein: jNum(item['protein']),
          carbs: jNum(item['carbs']),
          fats: jNum(item['fats']),
          sodium: jNum(item['sodium']),
        ),
    ];
    if (drafts.isEmpty) {
      showToast(context, 'This meal has no foods to log');
      return;
    }
    final AppState state = AppScope.read(context);
    state.addLogs(drafts);
    final Map<String, dynamic> logged = <String, dynamic>{
      'logged': drafts.length,
      'items': jMapList(artifact.data['items']),
      'today_totals': <String, dynamic>{
        'calories': state.todayTotals.calories.round(),
        'protein': state.todayTotals.protein.round(),
        'carbs': state.todayTotals.carbs.round(),
        'fats': state.todayTotals.fats.round(),
      },
    };
    state.updateAiChatMessage(
      chatId,
      AiChatMessage(
        id: message.id,
        role: message.role,
        text: message.text,
        timestamp: message.timestamp,
        artifact: AiArtifact(
          kind: 'logged',
          title: 'Diary updated',
          data: logged,
        ),
      ),
    );
    showToast(
      context,
      '${drafts.length} item${drafts.length == 1 ? '' : 's'} logged',
    );
  }

  void _newChat() {
    setState(() {
      _cancelSpeech();
      _chatId = null;
      _error = null;
      _input.clear();
    });
  }

  void _openChats() {
    FocusScope.of(context).unfocus();
    _scaffoldKey.currentState?.openDrawer();
  }

  /// Copies the newest user prompt in this chat. The toolbar action is always
  /// visible; with no user message it says so instead of failing silently.
  Future<void> _copyLastPrompt() async {
    final AppState state = AppScope.read(context);
    final AiChat? chat = state.aiChatById(_chatId);
    AiChatMessage? last;
    for (final AiChatMessage message
        in chat?.messages ?? const <AiChatMessage>[]) {
      if (message.isUser) last = message;
    }
    if (last == null) {
      showToast(context, 'No prompt to copy yet');
      return;
    }
    await Clipboard.setData(ClipboardData(text: last.text));
    if (mounted) showToast(context, 'Last prompt copied');
  }

  void _openChat(String? id) {
    setState(() {
      _cancelSpeech();
      _chatId = id;
      _error = null;
    });
    _scrollToEnd();
  }

  void _deleteChat(String id) {
    AppScope.read(context).deleteAiChat(id);
    if (_chatId == id) {
      setState(() {
        _chatId = null;
        _error = null;
      });
    }
  }

  void _chooseModel(String provider, String model) {
    final AppState state = AppScope.read(context);
    state.saveAiConfig(
      state.aiConfig.copyWith(
        preferredProvider: provider,
        geminiModel: provider == 'gemini' ? model : null,
        groqModel: provider == 'groq' ? model : null,
      ),
    );
  }

  Future<void> _openModelSheet() async {
    final AppState state = AppScope.read(context);
    await showAppSheet<void>(
      context: context,
      builder: (BuildContext _) =>
          AiModelSheet(config: state.aiConfig, onPick: _chooseModel),
    );
  }

  void _openApiKeys() {
    Navigator.of(context).push(statsPageRoute<void>(const ApiKeysScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final AppState state = AppScope.of(context);
    final AiConfig config = state.aiConfig;
    final AiChat? chat = state.aiChatById(_chatId);
    final List<AiChatMessage> messages =
        chat?.messages ?? const <AiChatMessage>[];

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: p.background,
      resizeToAvoidBottomInset: true,
      drawerScrimColor: p.overlay,
      drawerEdgeDragWidth: 26,
      drawer: AiChatDrawer(
        activeId: _chatId,
        onPick: _openChat,
        onNew: _newChat,
        onDelete: _deleteChat,
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const <double>[0, 0.32],
            colors: <Color>[
              p.primary.withValues(alpha: p.isDark ? 0.05 : 0.035),
              p.background.withValues(alpha: 0),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: <Widget>[
              _header(context, p),
              Divider(height: 1, color: p.hairline),
              _toolbar(p),
              Expanded(
                child: messages.isEmpty
                    ? _empty(context, p, config)
                    : ListView.separated(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                        itemCount: messages.length + (_busy ? 1 : 0),
                        separatorBuilder: (BuildContext _, int _) =>
                            const SizedBox(height: 14),
                        itemBuilder: (BuildContext context, int index) {
                          if (index >= messages.length) {
                            return _TypingBubble(p: p, text: _streamingText);
                          }
                          return _MessageBubble(
                            message: messages[index],
                            p: p,
                            onLogProposal: _logProposal,
                          );
                        },
                      ),
              ),
              _composer(context, p, config),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, AppColors p) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
      child: Row(
        children: <Widget>[
          RoundIconButton(
            key: const ValueKey<String>('ai-close'),
            icon: Icons.arrow_back_rounded,
            tooltip: 'Back',
            onTap: () => Navigator.of(context).pop(),
            size: 44,
            iconSize: 19,
            radius: 15,
            background: Colors.transparent,
            color: p.slateSecondary,
            border: false,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'GymFi AI',
              key: const ValueKey<String>('ai-title'),
              style: T.title(16, p.foreground),
            ),
          ),
        ],
      ),
    );
  }

  /// The two chat actions live under the back arrow, at the top left.
  Widget _toolbar(AppColors p) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 2, 10, 2),
      child: Row(
        children: <Widget>[
          RoundIconButton(
            key: const ValueKey<String>('ai-menu'),
            icon: Icons.menu_open_rounded,
            tooltip: 'Chats',
            onTap: _openChats,
            size: 40,
            iconSize: 20,
            radius: 14,
            background: Colors.transparent,
            color: p.slateSecondary,
            border: false,
          ),
          const SizedBox(width: 2),
          RoundIconButton(
            key: const ValueKey<String>('ai-new-chat'),
            icon: Icons.add_rounded,
            tooltip: 'New chat',
            onTap: _newChat,
            size: 40,
            iconSize: 20,
            radius: 14,
            background: Colors.transparent,
            color: p.slateSecondary,
            border: false,
          ),
          const SizedBox(width: 2),
          RoundIconButton(
            key: const ValueKey<String>('ai-copy-last'),
            icon: Icons.copy_rounded,
            tooltip: 'Copy last prompt',
            onTap: _copyLastPrompt,
            size: 40,
            iconSize: 18,
            radius: 14,
            background: Colors.transparent,
            color: p.slateSecondary,
            border: false,
          ),
        ],
      ),
    );
  }

  Widget _empty(BuildContext context, AppColors p, AiConfig config) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: <Color>[
                    p.primary.withValues(alpha: 0.14),
                    p.primary.withValues(alpha: 0.01),
                  ],
                ),
              ),
              child: Center(child: AiMark(size: 40, color: p.primary)),
            ),
            const SizedBox(height: 18),
            Text(
              'How can I help?',
              textAlign: TextAlign.center,
              style: T.title(26, p.foreground),
            ),
            const SizedBox(height: 8),
            Text(
              'Log food, update your Vault, build a recipe, scan a barcode or ask about training.',
              textAlign: TextAlign.center,
              style: T.body(12, p.slateMuted, height: 1.5),
            ),
            if (!config.hasAny) ...<Widget>[
              const SizedBox(height: 20),
              _keyBanner(context, p),
            ],
            const SizedBox(height: 24),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: <Widget>[
                _suggestion(
                  p,
                  'What’s left today?',
                  Icons.pie_chart_rounded,
                  () => _send('What is left for me to eat today?'),
                ),
                _suggestion(
                  p,
                  'Log a meal',
                  Icons.restaurant_rounded,
                  () => _send('Log 2 eggs and 40 g of oats for me.'),
                ),
                _suggestion(
                  p,
                  'Build a recipe',
                  Icons.restaurant_menu_rounded,
                  () => _send('Build me a 40 g protein dinner recipe.'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _keyBanner(BuildContext context, AppColors p) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const ValueKey<String>('ai-key-banner'),
        borderRadius: BorderRadius.circular(18),
        onTap: _openApiKeys,
        child: Ink(
          padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
          decoration: BoxDecoration(
            color: p.primary.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: p.primary.withValues(alpha: 0.16)),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: p.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.key_rounded, size: 16, color: p.primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Connect a key', style: T.title(11.5, p.foreground)),
                    const SizedBox(height: 3),
                    Text(
                      'Gemini or Groq · stored on this device',
                      style: T.body(9.5, p.slateMuted, weight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 17, color: p.slateMuted),
            ],
          ),
        ),
      ),
    );
  }

  Widget _suggestion(
    AppColors p,
    String label,
    IconData icon,
    VoidCallback onTap,
  ) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: p.isDark ? p.subCard : Colors.white.withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: p.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 12, color: p.primary),
              const SizedBox(width: 6),
              Text(
                label,
                style: T.body(10.5, p.slateSecondary, weight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _composer(BuildContext context, AppColors p, AiConfig config) {
    final bool canSend = !_busy && _input.text.trim().isNotEmpty;
    return Container(
      decoration: BoxDecoration(
        color: p.background,
        border: Border(top: BorderSide(color: p.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 9, 12, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (_error != null) ...<Widget>[
                _errorCard(p),
                const SizedBox(height: 8),
              ],
              Container(
                padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
                decoration: BoxDecoration(
                  color: p.isDark ? p.subCard : Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: _listening
                        ? p.primary.withValues(alpha: 0.45)
                        : p.border,
                    width: 1,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (_listening)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 4, 10, 0),
                        child: Row(
                          children: <Widget>[
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: p.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Listening · keeps going if it pauses · tap stop when done',
                                maxLines: 2,
                                style: T.label(7.5, p.slateMuted, spacing: 0.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                    AppField(
                      key: const ValueKey<String>('ai-input'),
                      controller: _input,
                      hint: _listening ? 'Listening…' : 'Message GymFi AI…',
                      // Start with three full lines. The old single line felt
                      // cramped and hid the start of a longer meal description.
                      keyboardType: TextInputType.multiline,
                      minLines: 3,
                      maxLines: 8,
                      fontSize: 15.5,
                      radius: 20,
                      fillColor: Colors.transparent,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    Row(
                      children: <Widget>[
                        _modelPill(p, config),
                        const Spacer(),
                        RoundIconButton(
                          key: const ValueKey<String>('ai-mic'),
                          icon: _listening
                              ? Icons.stop_rounded
                              : Icons.mic_rounded,
                          tooltip: _listening ? 'Stop listening' : 'Speak',
                          onTap: _toggleListening,
                          size: 40,
                          radius: 14,
                          background: _listening ? p.danger : p.subCard,
                          color: _listening ? Colors.white : p.slateSecondary,
                          border: false,
                        ),
                        if (_busy) ...<Widget>[
                          const SizedBox(width: 8),
                          RoundIconButton(
                            key: const ValueKey<String>('ai-stop'),
                            icon: Icons.stop_rounded,
                            tooltip: 'Stop answer',
                            onTap: _stopAnswer,
                            size: 40,
                            radius: 14,
                            background: p.danger,
                            color: Colors.white,
                            border: false,
                          ),
                        ],
                        const SizedBox(width: 10),
                        _sendButton(p, canSend),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'AI can make mistakes. Check important numbers.',
                textAlign: TextAlign.center,
                style: T.body(
                  7.8,
                  p.slateMuted,
                  weight: FontWeight.w600,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _modelPill(AppColors p, AiConfig config) {
    if (!config.hasAny) {
      return _pill(
        p,
        key: const ValueKey<String>('ai-model'),
        onTap: _openApiKeys,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.key_rounded, size: 12, color: p.primary),
            const SizedBox(width: 5),
            Text(
              'Add a key',
              style: T.body(9.5, p.primary, weight: FontWeight.w700),
            ),
          ],
        ),
      );
    }
    final bool groq = config.primaryProvider == 'groq';
    final String name = groq ? 'Groq' : 'Gemini';
    final String model = groq
        ? config.groqModelOrDefault
        : config.geminiModelOrDefault;
    final String short = model.split('/').last;
    return _pill(
      p,
      key: const ValueKey<String>('ai-model'),
      onTap: _openModelSheet,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(color: p.primary, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          ConstrainedBox(
            // A compact chip leaves room for the mic and send buttons at
            // 320 px. The model name is the only part that truncates.
            constraints: const BoxConstraints(maxWidth: 92),
            child: Text(
              '$name · $short',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: T.body(8.8, p.foreground, weight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 1),
          Icon(Icons.expand_more_rounded, size: 13, color: p.slateMuted),
        ],
      ),
    );
  }

  Widget _pill(
    AppColors p, {
    required Key key,
    required Widget child,
    VoidCallback? onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(left: 2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 1),
            child: Container(
              height: 30,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              decoration: BoxDecoration(
                color: p.subCard,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: p.hairline),
              ),
              child: Center(child: child),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sendButton(AppColors p, bool enabled) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const ValueKey<String>('ai-send'),
        borderRadius: BorderRadius.circular(15),
        onTap: enabled ? () => _send() : null,
        child: Ink(
          width: 42,
          height: 38,
          decoration: BoxDecoration(
            color: enabled ? p.primary : p.hairline,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Center(
            child: _busy
                ? SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(p.onPrimary),
                    ),
                  )
                : Icon(
                    Icons.arrow_upward_rounded,
                    size: 19,
                    color: enabled ? p.onPrimary : p.slateMuted,
                  ),
          ),
        ),
      ),
    );
  }

  Widget _errorCard(AppColors p) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: p.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.danger.withValues(alpha: 0.24)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.error_outline_rounded, size: 15, color: p.danger),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _error!,
              style: T.body(10, p.danger, weight: FontWeight.w600, height: 1.4),
            ),
          ),
          InkWell(
            onTap: () => setState(() => _error = null),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(Icons.close_rounded, size: 14, color: p.danger),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.p,
    required this.onLogProposal,
  });

  final AiChatMessage message;
  final AppColors p;
  final void Function(AiChatMessage message) onLogProposal;

  @override
  Widget build(BuildContext context) {
    if (message.isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.82,
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
            decoration: BoxDecoration(
              color: p.primary,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(5),
              ),
            ),
            child: Text(
              message.text,
              style: T.body(
                13,
                p.onPrimary,
                weight: FontWeight.w600,
                height: 1.45,
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.9,
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color: p.isDark ? p.subCard : Colors.white,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(5),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(18),
              ),
              border: Border.all(color: p.border),
            ),
            child: Text(
              message.text,
              style: T.body(13, p.foreground, height: 1.55),
            ),
          ),
        ),
        if (message.artifact != null) ...<Widget>[
          const SizedBox(height: 8),
          AiArtifactCard(
            artifact: message.artifact!,
            onLogProposal: message.artifact!.kind == 'proposed'
                ? () => onLogProposal(message)
                : null,
          ),
        ],
      ],
    );
  }
}

class _TypingBubble extends StatefulWidget {
  const _TypingBubble({required this.p, this.text = ''});

  final AppColors p;
  final String text;

  @override
  State<_TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<_TypingBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _dots = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _dots.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = widget.p;
    final bool streaming = widget.text.trim().isNotEmpty;
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 300),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: p.isDark ? p.subCard : Colors.white,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(5),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(18),
              bottomRight: Radius.circular(18),
            ),
            border: Border.all(color: p.border),
          ),
          child: streaming
              ? Text(
                  '${widget.text}▍',
                  style: T.body(13, p.foreground, height: 1.4),
                )
              : AnimatedBuilder(
                  animation: _dots,
                  builder: (BuildContext context, Widget? _) {
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        for (int i = 0; i < 3; i++) ...<Widget>[
                          Opacity(
                            opacity:
                                0.35 +
                                0.65 *
                                    (0.5 +
                                        0.5 *
                                            math.sin(
                                              (_dots.value * 2 * math.pi) -
                                                  i * 0.9,
                                            )),
                            child: Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                color: p.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                          if (i < 2) const SizedBox(width: 5),
                        ],
                      ],
                    );
                  },
                ),
        ),
      ),
    );
  }
}
