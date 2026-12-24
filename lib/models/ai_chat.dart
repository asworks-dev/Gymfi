// GymFi - nutrition and training tracker.
// Copyright (C) 2026 AsWorks. Licensed under GPL-3.0-only.
// See LICENSE and NOTICE for details.

import 'json_helpers.dart';

/// A panel shown under an assistant message: a snapshot of what a tool found
/// or changed. The data shape follows [kind].
class AiArtifact {
  const AiArtifact({
    required this.kind,
    required this.title,
    this.data = const <String, dynamic>{},
  });

  /// foods, barcode, logged, logs, summary, vault, vault_item, recipes,
  /// recipe, profile.
  final String kind;
  final String title;
  final Map<String, dynamic> data;

  factory AiArtifact.fromJson(Map<String, dynamic> json) => AiArtifact(
    kind: jStr(json['kind']),
    title: jStr(json['title']),
    data: jMap(json['data']),
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'kind': kind,
    'title': title,
    'data': data,
  };
}

class AiChatMessage {
  const AiChatMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.timestamp,
    this.artifact,
  });

  final String id;

  /// `user` or `assistant`.
  final String role;
  final String text;

  /// Milliseconds since epoch.
  final int timestamp;
  final AiArtifact? artifact;

  bool get isUser => role == 'user';

  factory AiChatMessage.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> artifact = jMap(json['artifact']);
    return AiChatMessage(
      id: jStr(json['id']),
      role: jStr(json['role'], 'assistant'),
      text: jStr(json['text']),
      timestamp: jInt(json['timestamp']),
      artifact: artifact.isEmpty ? null : AiArtifact.fromJson(artifact),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'role': role,
    'text': text,
    'timestamp': timestamp,
    if (artifact != null) 'artifact': artifact!.toJson(),
  };
}

/// One conversation. The title is made from the first user message.
class AiChat {
  const AiChat({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    required this.messages,
  });

  final String id;
  final String title;
  final int createdAt;
  final int updatedAt;
  final List<AiChatMessage> messages;

  AiChat copyWith({
    String? title,
    int? updatedAt,
    List<AiChatMessage>? messages,
  }) => AiChat(
    id: id,
    title: title ?? this.title,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    messages: messages ?? this.messages,
  );

  factory AiChat.fromJson(Map<String, dynamic> json) => AiChat(
    id: jStr(json['id']),
    title: jStr(json['title'], 'New chat'),
    createdAt: jInt(json['createdAt']),
    updatedAt: jInt(json['updatedAt']),
    messages: jMapList(
      json['messages'],
    ).map(AiChatMessage.fromJson).toList(growable: false),
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'title': title,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
    'messages': messages.map((AiChatMessage m) => m.toJson()).toList(),
  };
}
