// Timing test: tagged `perf`, so it runs on its own after the parallel tests.
@Tags(['perf'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/engine/chat/analysis/metrics_calculator.dart';

import 'turns.dart';

/// Budget (docs/chat-plan.md): 200 turns analysed in under 50 ms.
void main() {
  test('200 turns are analysed in under 50 ms', () {
    const sentence =
        'um I think we should basically wait for example the the last release '
        'was very late and you know the team had had a really busy month';
    final inputs = [
      for (var i = 0; i < 200; i++)
        turn(
          [sentence, 'so number $i is maybe a little bit different'],
          speech: [(0, 6000), (6600, 12000)],
        ),
    ];

    // Best of 5: the first warms the JIT.
    var best = const Duration(days: 1);
    for (var run = 0; run < 5; run++) {
      final watch = Stopwatch()..start();
      final analysis = analyseSession(inputs);
      watch.stop();
      expect(analysis.session.turns, 200);
      if (watch.elapsed < best) best = watch.elapsed;
    }
    // ignore: avoid_print
    print('Analysed 200 turns in ${best.inMilliseconds} ms (best of 5)');
    expect(best, lessThan(const Duration(milliseconds: 50)));
  });
}
