// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models/ai_chat.dart';
import '../models/ai_config.dart';
import '../services/ai_service.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import 'app_sheet.dart';
import 'common.dart';

/// The left panel that replaces the old history sheet. It lists saved chats,
/// opens one, starts a new one and deletes one. No logo: the chat header keeps
/// the only mark on this screen.
class AiChatDrawer extends StatelessWidget {
  const AiChatDrawer({
    super.key,
    required this.activeId,
    required this.onPick,
    required this.onNew,
    required this.onDelete,
  });

  final String? activeId;
  final ValueChanged<String?> onPick;
  final VoidCallback onNew;
  final ValueChanged<String> onDelete;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final AppState state = AppScope.of(context);
    final List<AiChat> chats = state.aiChats;

    return Drawer(
      key: const ValueKey<String>('ai-chat-drawer'),
      width: math.min(MediaQuery.sizeOf(context).width * 0.84, 332),
      backgroundColor: p.sheet,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.horizontal(right: Radius.circular(28)),
        side: BorderSide(color: p.hairline),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 10, 4),
              child: Row(
                children: <Widget>[
                  Text('Chats', style: T.title(20, p.foreground)),
                  const Spacer(),
                  if (chats.isNotEmpty) ...<Widget>[
                    RoundIconButton(
                      key: const ValueKey<String>('ai-clear-chats'),
                      icon: Icons.delete_sweep_rounded,
                      tooltip: 'Delete all chats',
                      onTap: () => _confirmClear(context),
                      size: 38,
                      iconSize: 18,
                      radius: 13,
                      background: p.subCard,
                      color: p.slateSecondary,
                      border: false,
                    ),
                    const SizedBox(width: 6),
                  ],
                  RoundIconButton(
                    icon: Icons.close_rounded,
                    tooltip: 'Close',
                    onTap: () => Scaffold.of(context).closeDrawer(),
                    size: 38,
                    iconSize: 18,
                    radius: 13,
                    background: p.subCard,
                    color: p.slateSecondary,
                    border: false,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: PrimaryButton(
                label: 'New chat',
                icon: Icons.add_rounded,
                height: 48,
                radius: 14,
                fontSize: 10,
                onPressed: () {
                  onNew();
                  Scaffold.of(context).closeDrawer();
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 6),
              child: Row(
                children: <Widget>[
                  Text(
                    'RECENT',
                    style: T.label(7.5, p.slateMuted, spacing: 1.5),
                  ),
                  const Spacer(),
                  if (chats.isNotEmpty)
                    Text(
                      '${chats.length}',
                      style: T.body(9, p.slateMuted, weight: FontWeight.w600),
                    ),
                ],
              ),
            ),
            Expanded(
              child: chats.isEmpty
                  ? _empty(p)
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(10, 4, 10, 20),
                      itemCount: chats.length,
                      separatorBuilder: (BuildContext _, int _) =>
                          const SizedBox(height: 2),
                      itemBuilder: (BuildContext context, int index) {
                        final AiChat chat = chats[index];
                        return _row(context, p, chat, chat.id == activeId);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _empty(AppColors p) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.chat_bubble_outline_rounded,
              size: 30,
              color: p.foreground.withValues(alpha: 0.08),
            ),
            const SizedBox(height: 10),
            Text('No chats yet', style: T.title(13, p.foreground)),
            const SizedBox(height: 4),
            Text(
              'Start one above.',
              textAlign: TextAlign.center,
              style: T.body(10, p.slateMuted, weight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, AppColors p, AiChat chat, bool active) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey<String>('ai-chat-${chat.id}'),
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          onPick(chat.id);
          Scaffold.of(context).closeDrawer();
        },
        child: Ink(
          padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
          decoration: BoxDecoration(
            color: active
                ? p.primary.withValues(alpha: 0.08)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: active
                  ? p.primary.withValues(alpha: 0.20)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 3,
                height: 30,
                decoration: BoxDecoration(
                  color: active ? p.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      chat.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.title(11.5, p.foreground),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _when(chat.updatedAt),
                      style: T.body(
                        9,
                        p.slateMuted,
                        weight: FontWeight.w600,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Delete chat',
                iconSize: 16,
                color: p.slateMuted,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 36,
                  height: 36,
                ),
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: () => _confirmDelete(context, chat),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmClear(BuildContext context) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Delete all chats?'),
        content: const Text(
          'Every saved conversation will be removed from this device. Your food and training data will stay.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete all'),
          ),
        ],
      ),
    );
    if (!context.mounted) return;
    if (ok == true) {
      AppScope.read(context).clearAiChats();
      onNew();
      Scaffold.of(context).closeDrawer();
    }
  }

  Future<void> _confirmDelete(BuildContext context, AiChat chat) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Delete chat?'),
        content: Text('“${chat.title}” will be removed from this device.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) onDelete(chat.id);
  }

  String _when(int timestamp) {
    final DateTime date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    final DateTime now = DateTime.now();
    final bool today =
        date.year == now.year && date.month == now.month && date.day == now.day;
    if (today) {
      return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    }
    final DateTime yesterday = now.subtract(const Duration(days: 1));
    if (date.year == yesterday.year &&
        date.month == yesterday.month &&
        date.day == yesterday.day) {
      return 'Yesterday';
    }
    return '${date.day}/${date.month}';
  }
}

/// Provider tabs, a search field and the models the key can use. Groq's list
/// comes from its `/models` endpoint; the built-in free ids are the fallback.
class AiModelSheet extends StatefulWidget {
  const AiModelSheet({
    super.key,
    required this.config,
    required this.onPick,
    this.service,
  });

  final AiConfig config;
  final void Function(String provider, String model) onPick;

  /// Injected by tests; the app uses the live service.
  final AiService? service;

  @override
  State<AiModelSheet> createState() => _AiModelSheetState();
}

class _AiModelSheetState extends State<AiModelSheet> {
  final TextEditingController _query = TextEditingController();
  late String _provider;
  List<GroqModelInfo> _groqModels = const <GroqModelInfo>[];
  bool _loading = false;
  String _note = '';

  @override
  void initState() {
    super.initState();
    _provider = widget.config.primaryProvider;
    _groqModels = <GroqModelInfo>[
      for (final String id in AiConfig.fallbackGroqModels)
        GroqModelInfo(id, free: AiService.knownFreeGroqModels.contains(id)),
    ];
    if (widget.config.hasGroq) _loadGroq();
  }

  bool _isFree(String id) {
    for (final GroqModelInfo model in _groqModels) {
      if (model.id == id) return model.free;
    }
    return false;
  }

  Future<void> _loadGroq() async {
    setState(() => _loading = true);
    final GroqModelCatalog catalog = await (widget.service ?? AiService())
        .groqModels(widget.config.groqKey);
    if (!mounted) return;
    final List<GroqModelInfo> free = catalog.models
        .where((GroqModelInfo model) => model.free)
        .toList(growable: false);
    setState(() {
      _loading = false;
      if (free.isNotEmpty) _groqModels = free;
      _note = catalog.error.isEmpty && free.isEmpty
          ? 'No free-tier model is listed for this key. Showing the built-in free list.'
          : catalog.error;
    });
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    final String query = _query.text.trim().toLowerCase();
    final List<String> ids = _provider == 'gemini'
        ? AiConfig.geminiModels
        : _groqModels.map((GroqModelInfo model) => model.id).toList();
    final List<String> filtered = ids
        .where((String id) => id.toLowerCase().contains(query))
        .toList(growable: false);
    final String selected = _provider == 'gemini'
        ? widget.config.geminiModelOrDefault
        : widget.config.groqModelOrDefault;
    return SheetFrame(
      title: 'Model',
      subtitle: 'Provider and model for new answers',
      onClose: () => Navigator.of(context).pop(),
      bodyPadding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Opacity(
                  opacity: widget.config.hasGemini ? 1 : 0.4,
                  child: ChipButton(
                    key: const ValueKey<String>('ai-provider-gemini'),
                    label: 'Gemini',
                    active: _provider == 'gemini',
                    onTap: widget.config.hasGemini
                        ? () => setState(() => _provider = 'gemini')
                        : () {},
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Opacity(
                  opacity: widget.config.hasGroq ? 1 : 0.4,
                  child: ChipButton(
                    key: const ValueKey<String>('ai-provider-groq'),
                    label: 'Groq',
                    active: _provider == 'groq',
                    onTap: widget.config.hasGroq
                        ? () => setState(() => _provider = 'groq')
                        : () {},
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          AppField(
            key: const ValueKey<String>('ai-model-search'),
            controller: _query,
            hint: 'Search models',
            fontSize: 14,
            onChanged: (_) => setState(() {}),
            prefix: Icon(Icons.search_rounded, size: 18, color: p.slateMuted),
          ),
          if (_provider == 'groq') ...<Widget>[
            const SizedBox(height: 2),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'FREE-TIER MODELS · REFRESH READS YOUR KEY',
                    style: T.label(6.4, p.slateMuted, spacing: 0.8),
                  ),
                ),
                TextButton(
                  key: const ValueKey<String>('ai-model-refresh'),
                  onPressed: _loading ? null : _loadGroq,
                  child: Text(
                    _loading ? 'Reading…' : 'Refresh',
                    style: T.label(6.8, p.primary, spacing: 0.5),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          if (_provider == 'groq' && _loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 22),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.4),
                ),
              ),
            )
          else ...<Widget>[
            if (_provider == 'groq' && _note.isNotEmpty) ...<Widget>[
              Text(
                _note,
                style: T
                    .label(6.8, p.slateMuted, spacing: 0.4)
                    .copyWith(height: 1.4),
              ),
              const SizedBox(height: 6),
            ],
            if (filtered.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'NO MODEL MATCHES "${_query.text.trim().toUpperCase()}".',
                  textAlign: TextAlign.center,
                  style: T.label(7, p.slateMuted, spacing: 0.8),
                ),
              )
            else
              for (final String id in filtered) ...<Widget>[
                _ModelRow(
                  key: ValueKey<String>('ai-model-option-$id'),
                  name: id,
                  maker: _provider == 'gemini' ? 'Google' : 'GroqCloud',
                  icon: _provider == 'gemini'
                      ? Icons.auto_awesome_rounded
                      : Icons.bolt_rounded,
                  tint: _provider == 'gemini' ? p.primary : p.secondary,
                  active: id == selected,
                  free: _provider == 'groq' && _isFree(id),
                  onTap: () {
                    widget.onPick(_provider, id);
                    Navigator.of(context).pop();
                  },
                ),
                const SizedBox(height: 6),
              ],
          ],
        ],
      ),
    );
  }
}

class _ModelRow extends StatelessWidget {
  const _ModelRow({
    super.key,
    required this.name,
    required this.maker,
    required this.icon,
    required this.tint,
    required this.active,
    required this.onTap,
    this.free = false,
  });

  final String name;
  final String maker;
  final IconData icon;
  final Color tint;
  final bool active;
  final bool free;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors p = context.palette;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: active ? tint.withValues(alpha: 0.06) : p.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: active ? tint.withValues(alpha: 0.28) : p.border,
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 17, color: tint),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.title(12.5, p.foreground),
                          ),
                        ),
                        if (free) ...<Widget>[
                          const SizedBox(width: 6),
                          Text(
                            'FREE',
                            style: T.label(6.2, p.chartGreen, spacing: 0.6),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      maker,
                      style: T.body(9, p.slateMuted, weight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              Icon(
                active
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: active ? 20 : 18,
                color: active ? tint : p.slateMuted.withValues(alpha: 0.45),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
