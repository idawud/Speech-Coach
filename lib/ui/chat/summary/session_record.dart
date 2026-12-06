/// Turns a finished conversation into what is saved: measured text, never audio.
library;

import 'dart:convert';

import '../../../data/chat/chat_records.dart';
import '../../../engine/chat/analysis/bands.dart';
import '../../../engine/chat/analysis/metrics.dart';
import '../../../engine/chat/analysis/metrics_calculator.dart';
import '../../../engine/chat/analysis/speech_patterns.dart';
import '../../../engine/chat/analysis/tokens.dart';
import '../../../engine/chat/asr/sherpa_speech_transcriber.dart'
    show asrModelId;
import '../../../engine/chat/asr/speech_transcriber.dart';
import '../../../engine/chat/llm/conversation_model.dart';
import '../../coach/record/pace_stats.dart' show speechRegions;
import '../session/chat_session_controller.dart';

/// What the analysis needs of one answer.
///
/// [extraFillers] are filler sounds the recogniser wrote nothing for.
TurnInput turnInput(SessionTurn turn, {int extraFillers = 0}) {
  final speech = speechRegions(turn.speech);
  return TurnInput(
    transcript: Transcript(turn.regions),
    speech: speech,
    openingLatency: speech.isEmpty ? Duration.zero : speech.first.start,
    extraFillers: extraFillers,
  );
}

/// The speech-pattern findings of an answer, or null when its sounds were not
/// analysed.
TurnPatterns? turnPatterns(SessionTurn turn) {
  final events = turn.phonemes;
  if (events == null) return null;
  return analyseTurnPatterns(
    events: events,
    speech: speechRegions(turn.speech),
    transcript: Transcript(turn.regions),
  );
}

/// Key, in an answer's saved figures, of its speech-pattern counts
/// (`repeatedSounds`, `extraFillers`). Absent when the sounds were not analysed.
const String turnPatternsKey = 'patterns';

/// The saved speech-pattern counts of an answer: (repeated sounds, extra filler
/// sounds), or null when it has none.
({int repeatedSounds, int extraFillers})? decodeTurnPatterns(
  String? metricsJson,
) {
  if (metricsJson == null) return null;
  try {
    final map = jsonDecode(metricsJson);
    final found = map is Map ? map[turnPatternsKey] : null;
    if (found is! Map) return null;
    final repeated = found['repeatedSounds'], extra = found['extraFillers'];
    if (repeated is! int || extra is! int) return null;
    return (repeatedSounds: repeated, extraFillers: extra);
  } on Object {
    return null;
  }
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
  List<FluencyFlags> earlierFlags = const [],
}) {
  final answers = [
    for (final t in turns)
      if (t.role == ChatRole.user) t,
  ];
  final patterns = [for (final t in answers) turnPatterns(t)];
  final found = [for (final p in patterns) ?p];
  var flags = found.isEmpty ? null : sessionFlags(found);
  if (flags != null) {
    flags = flags.copyWith(shown: showPatternCard(flags, earlierFlags));
  }
  final analysis = analyseSession(
    [
      for (var i = 0; i < answers.length; i++)
        turnInput(answers[i], extraFillers: patterns[i]?.fillers.missed ?? 0),
    ],
    partnerWords: [
      for (final t in turns)
        if (t.role == ChatRole.partner) tokenize(t.text).length,
    ].fold(0, (sum, words) => sum + words),
  );
  var count = 0;
  final answerAt = [
    for (final t in turns) t.role == ChatRole.user ? count++ : -1,
  ];
  final records = [
    for (final (i, t) in turns.indexed)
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
            ? jsonEncode({
                ...analysis.turns[answerAt[i]].toJson(),
                // Only when this answer's sounds were analysed (detection on).
                if (patterns[answerAt[i]] case final found?)
                  turnPatternsKey: {
                    'repeatedSounds': found.soundRepetitions,
                    'extraFillers': found.fillers.missed,
                  },
              })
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
      flagsJson: flags == null ? null : encodeFlags(flags),
      analysisVersion: analysisVersion,
    ),
    records,
  );
}
