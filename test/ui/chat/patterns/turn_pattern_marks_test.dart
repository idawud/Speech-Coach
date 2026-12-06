// Per-answer sound notes in the summary, with detection switched on and off.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:speech_coach/data/chat/chat_records.dart';
import 'package:speech_coach/data/chat/chat_settings.dart';
import 'package:speech_coach/engine/chat/analysis/metrics.dart';
import 'package:speech_coach/engine/chat/analysis/speech_patterns.dart';
import 'package:speech_coach/engine/chat/llm/conversation_model.dart';
import 'package:speech_coach/ui/chat/chat_routes.dart';
import 'package:speech_coach/ui/chat/patterns/turn_pattern_marks.dart';
import 'package:speech_coach/ui/chat/summary/chat_summary_screen.dart';
import 'package:speech_coach/ui/chat/summary/session_record.dart';
import 'package:speech_coach/ui/theme/app_theme.dart';

import '../../../data/chat/chat_samples.dart';
import '../chat_harness.dart';

const _metrics = SessionMetrics(
  turns: 1,
  words: 100,
  speakingMs: 40000,
  wpm: 150,
  pausesPerMin: 1,
  longPausesPerMin: 1,
  fillersPer100: 1,
  hedgesPer100: 1,
  repetitionsPer100: 0,
  meanAnswerSec: 45,
  maxRegionWords: 20,
  leadWithPointRate: 0.9,
  exampleRate: 0,
  mattr: 0.7,
  intensifiersPer100: 0,
  talkShare: 0.8,
);

String _turnMetrics(int repeated, int extra) => jsonEncode({
  'words': 4,
  turnPatternsKey: {'repeatedSounds': repeated, 'extraFillers': extra},
});

final _banned = RegExp(
  r'stammer|stutter|disorder|diagnosis|condition',
  caseSensitive: false,
);

Future<void> _summary(
  WidgetTester tester, {
  required bool detection,
  String? flags,
  bool notesOn = true,
  List<ChatTurnRecord>? turns,
}) async {
  tallView(tester);
  final fakes = ChatFakes(detection: detection);
  if (!notesOn) {
    await ChatSettingsRepository(fakes.store)
        .save(const ChatSettings(fluencyNotes: false));
  }
  await fakes.history.saveSession(
    sampleSession(
      metricsJson: jsonEncode(_metrics.toJson()),
      flagsJson: flags,
      analysisVersion: 2,
    ),
    turns ?? sampleTurns,
  );
  final router = GoRouter(
    initialLocation: chatSummaryPath(1),
    routes: [
      GoRoute(
        path: chatPath,
        builder: (c, s) => const Scaffold(body: Text('chat home')),
      ),
      GoRoute(
        path: chatSummaryRoute,
        builder: (c, s) =>
            ChatSummaryScreen(id: int.parse(s.pathParameters['id']!)),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: fakes.overrides,
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ),
  );
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

String _flags() => encodeFlags(
  const FluencyFlags(
    syllables: 100,
    soundRepetitionsPer100Syll: 1,
    acousticFillers: 1,
    shown: false,
  ),
);

List<ChatTurnRecord> _turns(String metrics) => [
  sampleTurns.first,
  sampleTurns.last.copyWith(metricsJson: metrics),
];

void main() {
  testWidgets('with detection on, an answer shows its marks', (tester) async {
    await _summary(
      tester,
      detection: true,
      flags: _flags(),
      turns: _turns(_turnMetrics(2, 1)),
    );
    expect(find.byKey(const Key('turn-pattern-marks')), findsOneWidget);
    expect(find.text('Repeated sounds heard: 2'), findsOneWidget);
    expect(find.text('Extra filler sound heard: 1'), findsOneWidget);
    expect(find.text(turnPatternMarksNote), findsOneWidget);
    // An icon, not only colour, and a spoken label that says it may be wrong.
    expect(find.byIcon(Icons.graphic_eq), findsWidgets);
    expect(
      find.bySemanticsLabel('Repeated sounds heard: 2. This can be wrong.'),
      findsOneWidget,
    );
    for (final text in [
      repeatedSoundsText(1),
      repeatedSoundsText(3),
      extraFillersText(2),
      turnPatternMarksNote,
    ]) {
      expect(text, isNot(matches(_banned)));
    }
  });

  testWidgets('with detection off nothing shows, even with data', (
    tester,
  ) async {
    await _summary(
      tester,
      detection: false,
      flags: _flags(),
      turns: _turns(_turnMetrics(2, 1)),
    );
    expect(find.byKey(const Key('turn-pattern-marks')), findsNothing);
    expect(find.text(turnPatternMarksNote), findsNothing);
    expect(find.textContaining('Repeated sound'), findsNothing);
  });

  testWidgets('a session without flags shows nothing', (tester) async {
    await _summary(tester, detection: true, turns: _turns(_turnMetrics(2, 1)));
    expect(find.byKey(const Key('turn-pattern-marks')), findsNothing);
    expect(find.text(turnPatternMarksNote), findsNothing);
  });

  testWidgets('the user\'s switch hides them', (tester) async {
    await _summary(
      tester,
      detection: true,
      flags: _flags(),
      notesOn: false,
      turns: _turns(_turnMetrics(2, 1)),
    );
    expect(find.byKey(const Key('turn-pattern-marks')), findsNothing);
  });

  testWidgets('an answer with nothing heard or no data has no marks', (
    tester,
  ) async {
    await _summary(
      tester,
      detection: true,
      flags: _flags(),
      turns: _turns(_turnMetrics(0, 0)),
    );
    expect(find.byKey(const Key('turn-pattern-marks')), findsNothing);
    expect(find.text(turnPatternMarksNote), findsNothing);
  });

  test('saved counts decode, and bad data is no data', () {
    expect(decodeTurnPatterns(_turnMetrics(3, 0)), (
      repeatedSounds: 3,
      extraFillers: 0,
    ));
    expect(decodeTurnPatterns(null), isNull);
    expect(decodeTurnPatterns('{}'), isNull);
    expect(decodeTurnPatterns('not json'), isNull);
    expect(decodeTurnPatterns('{"patterns":{"repeatedSounds":"x"}}'), isNull);
    expect(decodeTurnPatterns('{"patterns":5}'), isNull);
  });

  test('hasTurnMarks only when something was heard', () {
    expect(hasTurnMarks(_turnMetrics(0, 1)), isTrue);
    expect(hasTurnMarks(_turnMetrics(2, 0)), isTrue);
    expect(hasTurnMarks(_turnMetrics(0, 0)), isFalse);
    expect(hasTurnMarks(null), isFalse);
    expect(sampleTurns.last.role, ChatRole.user);
  });
}
