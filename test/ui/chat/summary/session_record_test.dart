// What is saved from a finished conversation.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/core/models/segment.dart';
import 'package:speech_coach/data/chat/chat_records.dart';
import 'package:speech_coach/engine/chat/analysis/metrics.dart';
import 'package:speech_coach/engine/chat/analysis/phoneme_events.dart';
import 'package:speech_coach/engine/chat/asr/speech_transcriber.dart';
import 'package:speech_coach/engine/chat/llm/conversation_model.dart';
import 'package:speech_coach/engine/chat/models/chat_manifest.dart';
import 'package:speech_coach/engine/chat/models/chat_model_store.dart';
import 'package:speech_coach/ui/chat/session/chat_session_controller.dart';
import 'package:speech_coach/ui/chat/summary/session_record.dart';

Segment _segment(int from, int to) => Segment(
  start: Duration(milliseconds: from),
  end: Duration(milliseconds: to),
);

final _turns = [
  const SessionTurn(
    role: ChatRole.partner,
    text: 'What would you do?',
    offset: Duration.zero,
  ),
  SessionTurn(
    role: ChatRole.user,
    text: 'um I recommend we wait',
    offset: const Duration(seconds: 3),
    duration: const Duration(seconds: 6),
    regions: [
      TranscribedRegion(
        region: _segment(850, 3150),
        text: 'um I recommend we wait',
      ),
    ],
    // The recorder pads speech by 150 ms.
    speech: [_segment(850, 3150)],
  ),
];

void main() {
  test('measures the answers and keeps text only', () {
    final start = DateTime(2026, 12, 5, 9);
    final (record, turns) = buildSessionRecord(
      topicId: 'a-topic',
      topicTitle: 'A topic',
      persona: Persona.hiringManager,
      mode: ChatMode.scripted,
      llmModelId: null,
      startedAt: start,
      endedAt: start.add(const Duration(minutes: 1)),
      turns: _turns,
    );
    expect(record.topicId, 'a-topic');
    expect(record.analysisVersion, 2);
    expect(record.flagsJson, isNull);
    final session = SessionMetrics.fromJson(
      jsonDecode(record.metricsJson) as Map<String, dynamic>,
    );
    expect(session.words, 5);
    expect(session.turns, 1);
    expect(session.fillersPer100, 20);
    expect(session.leadWithPointRate, 1);
    expect(session.talkShare, closeTo(5 / 9, 1e-9));
    // 2 s of speech once the padding is gone.
    expect(session.speakingMs, 2000);

    expect(turns, hasLength(2));
    expect(turns[0].role, ChatRole.partner);
    expect(turns[0].metricsJson, isNull);
    expect(turns[0].regionsJson, isNull);
    expect(turns[1].body, 'um I recommend we wait');
    expect(turns[1].offsetMs, 3000);
    expect(turns[1].durationMs, 6000);
    expect(jsonDecode(turns[1].regionsJson!), [
      {'startMs': 850, 'endMs': 3150, 'text': 'um I recommend we wait'},
    ]);
    final answer = TurnMetrics.fromJson(
      jsonDecode(turns[1].metricsJson!) as Map<String, dynamic>,
    );
    expect(answer.vocalFillers, 1);
    expect(answer.openingLatencyMs, 1000);
  });

  test('keeps per-answer sound counts only when the sounds were analysed', () {
    // "b" three times in a row inside 1.5 s, each short, then a lone filler region.
    final events = [
      for (var i = 0; i < 3; i++)
        PhonemeEvent('b', 900 + i * 200, 960 + i * 200),
      const PhonemeEvent('a', 1600, 1700),
    ];
    final analysed = [
      _turns.first,
      SessionTurn(
        role: ChatRole.user,
        text: 'um I recommend we wait',
        offset: const Duration(seconds: 3),
        duration: const Duration(seconds: 6),
        regions: _turns.last.regions,
        speech: _turns.last.speech,
        phonemes: events,
      ),
    ];
    (ChatSessionRecord, List<ChatTurnRecord>) build(List<SessionTurn> t) =>
        buildSessionRecord(
          topicId: null,
          topicTitle: 't',
          persona: Persona.boardMember,
          mode: ChatMode.scripted,
          llmModelId: null,
          startedAt: DateTime(2026),
          endedAt: DateTime(2026),
          turns: t,
        );
    final found = decodeTurnPatterns(build(analysed).$2.last.metricsJson);
    expect(found, isNotNull);
    expect(found!.repeatedSounds, 1);
    expect(decodeTurnPatterns(build(_turns).$2.last.metricsJson), isNull);
    // The extra key does not disturb the answer's own figures.
    TurnMetrics.fromJson(
      jsonDecode(build(analysed).$2.last.metricsJson!) as Map<String, dynamic>,
    );
  });

  test('an answer with no timed speech has no opening latency', () {
    final input = turnInput(
      const SessionTurn(
        role: ChatRole.user,
        text: 'yes',
        offset: Duration.zero,
      ),
    );
    expect(input.speech, isEmpty);
    expect(input.openingLatency, Duration.zero);
  });

  test('names the speech model the manifest lists', () {
    final manifest = ChatManifest.parse(
      File('assets/models/chat_manifest.json').readAsStringSync(),
    );
    final (record, _) = buildSessionRecord(
      topicId: null,
      topicTitle: 't',
      persona: Persona.boardMember,
      mode: ChatMode.scripted,
      llmModelId: null,
      startedAt: DateTime(2026),
      endedAt: DateTime(2026),
      turns: const [],
    );
    expect(record.asrModelId, manifest.models[ChatModelKind.asr]!.model);
  });
}
