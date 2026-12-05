/// Turns a finished conversation into what is saved: measured text, never audio.
library;

import 'dart:convert';

import '../../../data/chat/chat_records.dart';
import '../../../engine/chat/analysis/bands.dart';
import '../../../engine/chat/analysis/metrics_calculator.dart';
import '../../../engine/chat/analysis/tokens.dart';
import '../../../engine/chat/asr/sherpa_speech_transcriber.dart'
    show asrModelId;
import '../../../engine/chat/asr/speech_transcriber.dart';
import '../../../engine/chat/llm/conversation_model.dart';
import '../../coach/record/pace_stats.dart' show speechRegions;
import '../session/chat_session_controller.dart';

/// What the analysis needs of one answer.
TurnInput turnInput(SessionTurn turn) {
  final speech = speechRegions(turn.speech);
  return TurnInput(
    transcript: Transcript(turn.regions),
    speech: speech,
    openingLatency: speech.isEmpty ? Duration.zero : speech.first.start,
  );
}

/// The records of a conversation that finished.
(ChatSessionRecord, List<ChatTurnRecord>) buildSessionRecord({
  required String? topicId,
  required String topicTitle,
  required Persona persona,
  required ChatMode mode,
  required String? llmModelId,
  required DateTime startedAt,
  required DateTime endedAt,
  required List<SessionTurn> turns,
}) {
  final analysis = analyseSession(
    [
      for (final t in turns)
        if (t.role == ChatRole.user) turnInput(t),
    ],
    partnerWords: [
      for (final t in turns)
        if (t.role == ChatRole.partner) tokenize(t.text).length,
    ].fold(0, (sum, words) => sum + words),
  );
  var answer = 0;
  final records = [
    for (final t in turns)
      ChatTurnRecord(
        role: t.role,
        body: t.text,
        offsetMs: t.offset.inMilliseconds,
        durationMs: t.duration.inMilliseconds,
        regionsJson: t.role == ChatRole.user
            ? jsonEncode([
                for (final r in t.regions)
                  {
                    'startMs': r.region.start.inMilliseconds,
                    'endMs': r.region.end.inMilliseconds,
                    'text': r.text,
                  },
              ])
            : null,
        metricsJson: t.role == ChatRole.user
            ? jsonEncode(analysis.turns[answer++].toJson())
            : null,
      ),
  ];
  return (
    ChatSessionRecord(
      startedAt: startedAt,
      endedAt: endedAt,
      topicId: topicId,
      topicTitle: topicTitle,
      persona: persona,
      mode: mode,
      llmModelId: llmModelId,
      asrModelId: asrModelId,
      metricsJson: jsonEncode(analysis.session.toJson()),
      analysisVersion: analysisVersion,
    ),
    records,
  );
}
