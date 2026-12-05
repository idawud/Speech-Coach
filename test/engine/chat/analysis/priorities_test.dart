import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/engine/chat/analysis/bands.dart';
import 'package:speech_coach/engine/chat/analysis/metrics.dart';
import 'package:speech_coach/engine/chat/analysis/priorities.dart';

/// A session in which every measure is good.
const _good = SessionMetrics(
  turns: 5,
  words: 600,
  speakingMs: 240000,
  wpm: 150,
  pausesPerMin: 6,
  longPausesPerMin: 1,
  fillersPer100: 1,
  hedgesPer100: 1,
  repetitionsPer100: 0.5,
  meanAnswerSec: 50,
  maxRegionWords: 20,
  leadWithPointRate: 0.8,
  exampleRate: 0.4,
  mattr: 0.7,
  intensifiersPer100: 1,
  talkShare: 0.8,
);

void main() {
  group('bands', () {
    const g = Band.good, o = Band.ok, w = Band.workOnIt;
    for (final (metric, cases) in <(MetricId, List<(double, Band)>)>[
      (
        MetricId.pace,
        [
          (0, w),
          (109.9, w),
          (110, o),
          (129.9, o),
          (130, g),
          (165, g),
          (165.1, o),
          (185, o),
          (185.1, w),
        ],
      ),
      (MetricId.fillers, [(0, g), (2, g), (2.1, o), (5, o), (5.1, w)]),
      (MetricId.hedges, [(2, g), (2.1, o), (4, o), (4.1, w)]),
      (MetricId.repetitions, [(1, g), (1.1, o), (3, o), (3.1, w)]),
      (MetricId.longPauses, [(2, g), (2.1, o), (4, o), (4.1, w)]),
      (
        MetricId.answerLength,
        [(9.9, w), (10, o), (19.9, o), (20, g), (120, g), (120.1, w)],
      ),
      (
        MetricId.leadWithPoint,
        [(0, w), (0.29, w), (0.3, o), (0.59, o), (0.6, g), (1, g)],
      ),
      (MetricId.intensifiers, [(2, g), (2.1, o), (4, o), (4.1, w)]),
    ]) {
      test(metric.name, () {
        for (final (value, band) in cases) {
          expect(bandFor(metric, value), band, reason: '$value');
        }
      });
    }
  });

  test('the other constants match the plan', () {
    expect(minPauseMs, 400);
    expect(longPauseMs, 1500);
    expect(mattrWindow, 50);
    expect(runOnWords, 40);
    expect(maxPriorities, 3);
    expect(MetricId.values.map((m) => m.name), [
      'fillers',
      'leadWithPoint',
      'hedges',
      'pace',
      'longPauses',
      'answerLength',
      'repetitions',
      'intensifiers',
    ]);
  });

  test('every measure has its tip in the bundled content', () {
    final json = jsonDecode(
      File('assets/content/chat/tips.v1.json').readAsStringSync(),
    ) as Map<String, Object?>;
    final tips = {
      for (final t in (json['tips']! as List).cast<Map<String, Object?>>())
        t['metric']: t['id'],
    };
    expect(tips, {for (final m in MetricId.values) m.name: m.tipId});
  });

  group('priorities', () {
    test('none when everything is good', () {
      expect(priorities(_good), isEmpty);
    });

    test('none when nothing was said', () {
      expect(priorities(_good.copyWith(words: 0, fillersPer100: 50)), isEmpty);
    });

    test('"work on it" comes before "ok", each in metric order', () {
      final result = priorities(
        _good.copyWith(
          fillersPer100: 3, // ok
          hedgesPer100: 3, // ok
          wpm: 200, // work on it
          intensifiersPer100: 9, // work on it
        ),
      );
      expect(result.map((p) => (p.metric, p.band)), [
        (MetricId.pace, Band.workOnIt),
        (MetricId.intensifiers, Band.workOnIt),
        (MetricId.fillers, Band.ok),
      ]);
      expect(result.first.value, 200);
      expect(result.first.tipId, 'tip-pace');
    });

    test('only the top three, in a fixed order', () {
      final bad = _good.copyWith(
        fillersPer100: 9,
        leadWithPointRate: 0,
        hedgesPer100: 9,
        wpm: 80,
        longPausesPerMin: 9,
        meanAnswerSec: 3,
        repetitionsPer100: 9,
        intensifiersPer100: 9,
      );
      final expected = [
        MetricId.fillers,
        MetricId.leadWithPoint,
        MetricId.hedges,
      ];
      expect(priorities(bad).map((p) => p.metric), expected);
      expect(priorities(bad), priorities(bad));
    });

    test('the later measures are listed when the earlier ones are good', () {
      final result = priorities(
        _good.copyWith(
          longPausesPerMin: 9,
          meanAnswerSec: 3,
          repetitionsPer100: 9,
        ),
      );
      expect(result.map((p) => p.metric), [
        MetricId.longPauses,
        MetricId.answerLength,
        MetricId.repetitions,
      ]);
    });

    test('timed measures are skipped without timed speech', () {
      final untimed = _good.copyWith(
        speakingMs: 0,
        wpm: 0,
        meanAnswerSec: 0,
        longPausesPerMin: 0,
      );
      expect(priorities(untimed), isEmpty);
      expect(metricValue(MetricId.pace, untimed), isNull);
      expect(metricValue(MetricId.answerLength, untimed), isNull);
      expect(metricValue(MetricId.longPauses, untimed), isNull);
      expect(metricValue(MetricId.fillers, untimed), 1);
    });
  });
}
