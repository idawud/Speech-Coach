import 'package:flutter_test/flutter_test.dart';

import 's4_measure.dart';

void main() {
  test('agreement counts overlaps both ways', () {
    final a = agree(
      [const Span(0, 100), const Span(500, 600), const Span(900, 950)],
      [const Span(50, 150), const Span(520, 530), const Span(2000, 2100)],
    );
    expect((a.predicted, a.correct, a.labelled, a.found), (3, 2, 3, 2));
    expect(a.falseAlarms, 1);
    expect(a.precision, closeTo(2 / 3, 1e-9));
    expect(a.recall, closeTo(2 / 3, 1e-9));
  });

  test('spans that only touch do not overlap; nothing is vacuously right', () {
    expect(const Span(0, 100).overlaps(const Span(100, 200)), isFalse);
    final none = agree(const [], const []);
    expect((none.precision, none.recall), (1, 1));
  });

  test('recordings add up and the verdict follows the plan', () {
    final all = Agreement.sum([
      const Agreement(predicted: 5, correct: 4, labelled: 4, found: 3),
      const Agreement(predicted: 5, correct: 4, labelled: 6, found: 3),
    ]);
    expect(all.precision, 0.8);
    expect(all.recall, 0.6);
    final repeats = const Agreement(
      predicted: 3,
      correct: 2,
      labelled: 4,
      found: 2,
    );
    expect(s4Verdict(fillers: all, repetitions: repeats, syllables: 400), (
      fillers: true,
      repetitions: true,
    ));
    // One false alarm in 100 syllables is too many; so is too little recall.
    expect(
      s4Verdict(fillers: all, repetitions: repeats, syllables: 100).repetitions,
      isFalse,
    );
    expect(
      s4Verdict(
        fillers: const Agreement(
          predicted: 5,
          correct: 3,
          labelled: 5,
          found: 5,
        ),
        repetitions: const Agreement(
          predicted: 1,
          correct: 1,
          labelled: 4,
          found: 1,
        ),
        syllables: 1000,
      ),
      (fillers: false, repetitions: false),
    );
    expect(
      s4Verdict(fillers: all, repetitions: repeats, syllables: 0).repetitions,
      isFalse,
    );
  });
}
