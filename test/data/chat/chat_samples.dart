// Sample Chat records for tests.
import 'package:speech_coach/data/chat/chat_records.dart';
import 'package:speech_coach/engine/chat/llm/conversation_model.dart';

/// A guided session that started at [at].
ChatSessionRecord sampleSession({
  DateTime? at,
  String title = 'Rewrite or refactor',
  String metricsJson = '{}',
  String? flagsJson,
  int analysisVersion = 1,
}) {
  final start = at ?? DateTime(2026, 12, 1, 9);
  return ChatSessionRecord(
    startedAt: start,
    endedAt: start.add(const Duration(minutes: 6)),
    topicId: 'sw-rewrite-or-refactor',
    topicTitle: title,
    persona: Persona.hiringManager,
    mode: ChatMode.scripted,
    asrModelId: 'fake-asr',
    metricsJson: metricsJson,
    flagsJson: flagsJson,
    analysisVersion: analysisVersion,
  );
}

/// A question and an answer.
const List<ChatTurnRecord> sampleTurns = [
  ChatTurnRecord(
    role: ChatRole.partner,
    body: 'Would you back it?',
    offsetMs: 0,
    durationMs: 1500,
  ),
  ChatTurnRecord(
    role: ChatRole.user,
    body: 'um I would not',
    offsetMs: 2000,
    durationMs: 3000,
    regionsJson: '[]',
    metricsJson: '{"words":4}',
  ),
];
