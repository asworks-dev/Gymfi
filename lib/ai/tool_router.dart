// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'ai_tools.dart';

/// Every tool is sent on every request.
///
/// The previous keyword router hid the Vault, recipe, diary and barcode tools
/// from a message like "what can you do?" or "remove that food". The model
/// then answered that it had no access, even though the app could do the work.
/// A complete schema costs more tokens, but the assistant is now always aware
/// of every action it can take. `web` stays an explicit user privacy switch.
List<AiToolSpec> selectAiTools(String text, {bool web = true}) {
  return <AiToolSpec>[
    for (final AiToolSpec tool in kAiTools)
      if (web || tool.name != 'web_search') tool,
  ];
}
