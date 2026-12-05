/// What is kept about a conversation. Text only: audio is never kept.
library;

import 'package:freezed_annotation/freezed_annotation.dart';

import '../../engine/chat/llm/conversation_model.dart';

part 'chat_records.freezed.dart';

/// How the partner's questions were produced.
enum ChatMode {
  /// By the conversation model.
  llm,

  /// From the topic's prepared questions (guided mode).
  scripted,
}

/// One finished conversation.
@freezed
abstract class ChatSessionRecord with _$ChatSessionRecord {
  /// [id] is null until saved. [topicId] is null for the user's own topic.
  /// [metricsJson] and [flagsJson] are the analysis results as JSON text, produced
  /// by version [analysisVersion] of the analysis.
  const factory ChatSessionRecord({
    int? id,
    required DateTime startedAt,
    required DateTime endedAt,
    String? topicId,
    required String topicTitle,
    required Persona persona,
    required ChatMode mode,
    String? llmModelId,
    required String asrModelId,
    required String metricsJson,
    String? flagsJson,
    required int analysisVersion,
  }) = _ChatSessionRecord;
}

/// One turn of a conversation; its position in the list is its order.
@freezed
abstract class ChatTurnRecord with _$ChatTurnRecord {
  /// [offsetMs] is from the start of the session.
  const factory ChatTurnRecord({
    required ChatRole role,
    required String body,
    required int offsetMs,
    required int durationMs,
    String? regionsJson,
    String? metricsJson,
  }) = _ChatTurnRecord;
}
