import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/core/models/segment.dart';
import 'package:speech_coach/engine/chat/analysis/bands.dart';
import 'package:speech_coach/engine/chat/analysis/metrics.dart';
import 'package:speech_coach/engine/chat/analysis/metrics_calculator.dart';
import 'package:speech_coach/engine/chat/analysis/tokens.dart';
import 'package:speech_coach/engine/chat/asr/speech_transcriber.dart';

import 'turns.dart';

void main() {
  group('one answer', () {
    test('counts words, fillers, hedges, repetitions and region sizes', () {
      final m = measureTurn(
        turn(
          ['Um I think I think we should, erm, wait', 'you know, basically'],
          speech: [(0, 3000), (3500, 5000)],
          latencyMs: 800,
        ),
      );
      expect(m.words, 12);
      expect(m.vocalFillers, 2);
      expect(m.lexicalFillers, 2);
      expect(m.hedges, 2);
      expect(m.repetitions, 1);
      expect(m.regionWordCounts, [9, 3]);
      expect(m.openingLatencyMs, 800);
      expect(m.speakingMs, 4500);
      expect(m.spanMs, 5000);
      expect(m.pauses, [500]);
      expect(m.pointFirst, isTrue);
      expect(m.usedExample, isFalse);
    });

    test('pauses start at 400 ms; regions may be unsorted', () {
      final m = measureTurn(
        turn(
          ['one'],
          speech: [(5000, 6000), (1000, 2000), (2399, 3000), (3400, 3500)],
        ),
      );
      expect(m.pauses, [400, 1500]);
      expect(m.spanMs, 5000);
    });

    test('overlapping and empty regions are counted once or not at all', () {
      final m = measureTurn(
        turn(['one'], speech: [(0, 2000), (1500, 2500), (3000, 3000)]),
      );
      expect(m.speakingMs, 2500);
      expect(m.spanMs, 2500);
      expect(m.pauses, isEmpty);
    });

    test('an empty answer has no point and no timing', () {
      final m = measureTurn(turn([''], speech: []));
      expect(m.words, 0);
      expect(m.pointFirst, isNull);
      expect(m.speakingMs, 0);
      expect(m.spanMs, 0);
      expect(m.regionWordCounts, [0]);
    });
  });

  // A second answer with words but no timed speech must not move any rate over
  // time.
  group('an untimed answer', () {
    final timed = turn(
      ['one two three four five six'],
      speech: [(0, 1000), (2500, 3000)],
    );
    final untimed = turn(['seven eight nine ten'], speech: []);
    final session = analyseSession([timed, untimed]).session;

    for (final (name, value, expected) in [
      ('words', session.words, 10),
      ('turns', session.turns, 2),
      ('wpm', session.wpm, 120),
      ('pauses a minute', session.pausesPerMin, 20),
      ('long pauses a minute', session.longPausesPerMin, 20),
      ('mean answer seconds', session.meanAnswerSec, 3),
    ]) {
      test(name, () => expect(value, closeTo(expected, 1e-9)));
    }
  });

  test('apostrophes used as quotation marks are not part of a word', () {
    expect(tokenize("'basically' ' i'm done '' ’so’"), [
      'basically',
      "i'm",
      'done',
      'so',
    ]);
    expect(
      measureTurn(turn(["It is 'basically' done"], speech: [(0, 1000)]))
          .lexicalFillers,
      1,
    );
  });

  group('type-token ratio', () {
    test('no words', () => expect(movingTypeTokenRatio([]), 0));

    test('under 50 words is the plain ratio', () {
      expect(movingTypeTokenRatio(['a', 'a', 'b', 'c']), 0.75);
      expect(movingTypeTokenRatio(List.filled(49, 'a')), closeTo(1 / 49, 1e-9));
    });

    test('exactly 50 words is one window', () {
      final tokens = [for (var i = 0; i < 50; i++) 'w${i % 25}'];
      expect(movingTypeTokenRatio(tokens), 0.5);
    });

    test('longer text averages every window', () {
      // 51 words: two windows, the first with 50 different words, the second 49.
      final tokens = [for (var i = 0; i < 50; i++) 'w$i', 'w5'];
      expect(movingTypeTokenRatio(tokens), closeTo((1 + 0.98) / 2, 1e-9));
    });

    test('matches a window-by-window calculation', () {
      final tokens = [
        for (var i = 0; i < 300; i++) 'w${(i * 7 + i ~/ 9) % 61}',
      ];
      var sum = 0.0;
      for (var i = 0; i + 50 <= tokens.length; i++) {
        sum += tokens.sublist(i, i + 50).toSet().length / 50;
      }
      expect(movingTypeTokenRatio(tokens), closeTo(sum / 251, 1e-9));
    });
  });

  group('a session', () {
    final inputs = [
      // 20 words over 10 s, one long pause, leads with the point, an example.
      turn(
        [
          'we should wait for example the very last test failed',
          'and the team is um really quite busy this week sorry',
        ],
        speech: [(0, 4000), (6000, 10000)],
      ),
      // Nothing recognised: not counted.
      turn([''], speech: [(0, 5000)]),
      // 10 words over 5 s.
      turn(['it is just fine and I think it will pass'], speech: [(0, 5000)]),
    ];

    test('aggregates only the answers with words', () {
      final analysis = analyseSession(inputs, partnerWords: 10);
      expect(analysis.turns, hasLength(3));
      expect(analysis.turns[1].words, 0);
      final s = analysis.session;
      expect(s.turns, 2);
      expect(s.words, 31);
      expect(s.speakingMs, 13000);
      expect(s.wpm, closeTo(31 / (15000 / 60000), 1e-9));
      expect(s.pausesPerMin, closeTo(4, 1e-9));
      expect(s.longPausesPerMin, closeTo(4, 1e-9));
      expect(s.fillersPer100, closeTo(100 / 31, 1e-9));
      expect(s.hedgesPer100, closeTo(200 / 31, 1e-9));
      expect(s.repetitionsPer100, 0);
      expect(s.meanAnswerSec, 7.5);
      expect(s.maxRegionWords, 11);
      expect(s.leadWithPointRate, 0.5);
      expect(s.exampleRate, 0.5);
      expect(s.intensifiersPer100, closeTo(300 / 31, 1e-9));
      expect(s.talkShare, closeTo(31 / 41, 1e-9));
      expect(s.mattr, inExclusiveRange(0, 1));
    });

    test('nothing said gives zeros, not NaN', () {
      for (final analysis in [
        analyseSession([]),
        analyseSession([
          turn([''], speech: []),
        ]),
      ]) {
        final s = analysis.session;
        expect(s.turns, 0);
        expect(s.words, 0);
        for (final value in s.toJson().values) {
          expect(value, 0);
        }
      }
    });

    test('words without timed speech give no rate', () {
      final s = analyseSession([
        turn(['hello there'], speech: []),
      ]).session;
      expect(s.words, 2);
      expect(s.wpm, 0);
      expect(s.pausesPerMin, 0);
      expect(s.meanAnswerSec, 0);
      expect(s.talkShare, 1);
    });

    test('metrics survive JSON', () {
      final analysis = analyseSession(inputs);
      final session = analysis.session;
      expect(SessionMetrics.fromJson(session.toJson()), session);
      for (final t in analysis.turns) {
        expect(TurnMetrics.fromJson(t.toJson()), t);
      }
      const flags = FluencyFlags(
        syllables: 320,
        soundRepetitionsPer100Syll: 1.5,
        acousticFillers: 2,
        shown: false,
      );
      expect(FluencyFlags.fromJson(flags.toJson()), flags);
      const priority = Priority(
        metric: MetricId.pace,
        band: Band.ok,
        value: 120,
        tipId: 'tip-pace',
      );
      expect(Priority.fromJson(priority.toJson()), priority);
    });
  });

  test('the analysis does not import Flutter', () {
    final files = Directory('lib/engine/chat/analysis')
        .listSync()
        .whereType<File>()
        .followedBy([File('lib/engine/chat/asr/speech_transcriber.dart')]);
    for (final file in files) {
      for (final line in file.readAsLinesSync()) {
        if (!line.startsWith('import ')) continue;
        expect(line, isNot(contains('package:flutter')), reason: file.path);
        expect(line, isNot(contains('dart:ui')), reason: file.path);
        expect(line, isNot(contains('/ui/')), reason: file.path);
      }
    }
  });

  test('a transcript region carries its time', () {
    const region = TranscribedRegion(
      region: Segment(start: Duration.zero, end: Duration(seconds: 2)),
      text: 'x',
    );
    expect(region.region.duration, const Duration(seconds: 2));
  });
}
