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

  test('spans that only touch do not overlap', () {
    expect(const Span(0, 100).overlaps(const Span(100, 200)), isFalse);
  });

  test('nothing predicted or labelled is no evidence, not a pass', () {
    final none = agree(const [], const []);
    expect((none.precision, none.recall), (0, 0));
    expect(agree(const [], [const Span(0, 1)]).precision, 0);
    expect(agree([const Span(0, 1)], const []).recall, 0);
  });

  Agreement agreement({
    required int predicted,
    required int correct,
    required int labelled,
    required int found,
  }) => Agreement(
    predicted: predicted,
    correct: correct,
    labelled: labelled,
    found: found,
  );

  test('the verdict follows the plan and needs 30 labels of each kind', () {
    final fillers = Agreement.sum([
      agreement(predicted: 25, correct: 20, labelled: 30, found: 18),
      agreement(predicted: 25, correct: 20, labelled: 20, found: 12),
    ]);
    expect((fillers.precision, fillers.recall), (0.8, 0.6));
    final repeats = agreement(
      predicted: 20,
      correct: 18,
      labelled: 30,
      found: 15,
    );
    expect(s4Verdict(fillers: fillers, repetitions: repeats, syllables: 400), (
      fillers: true,
      repetitions: true,
      enough: true,
    ));
    // Two false alarms in 100 syllables is too many.
    expect(
      s4Verdict(
        fillers: fillers,
        repetitions: repeats,
        syllables: 100,
      ).repetitions,
      isFalse,
    );
    // Too little recall, or too little precision.
    expect(
      s4Verdict(
        fillers: agreement(predicted: 50, correct: 30, labelled: 50, found: 50),
        repetitions: agreement(
          predicted: 1,
          correct: 1,
          labelled: 40,
          found: 1,
        ),
        syllables: 100000,
      ),
      (fillers: false, repetitions: false, enough: true),
    );
    expect(
      s4Verdict(
        fillers: fillers,
        repetitions: repeats,
        syllables: 0,
      ).repetitions,
      isFalse,
    );
  });

  test('too few labels fail whatever the scores', () {
    final perfect = agreement(
      predicted: 29,
      correct: 29,
      labelled: 29,
      found: 29,
    );
    final enough = agreement(
      predicted: 30,
      correct: 30,
      labelled: 30,
      found: 30,
    );
    for (final (f, r) in [
      (perfect, enough),
      (enough, perfect),
      (perfect, perfect),
    ]) {
      expect(s4Verdict(fillers: f, repetitions: r, syllables: 1000), (
        fillers: false,
        repetitions: false,
        enough: false,
      ));
    }
  });
}
