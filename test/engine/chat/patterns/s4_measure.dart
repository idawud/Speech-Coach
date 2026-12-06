// Spike S4's measurements (docs/chat-plan.md): how well the filler rule and the
// repeated-sound rule agree with a person's labels. Pure.
import 'package:speech_coach/core/models/segment.dart';

/// A labelled stretch of a recording, in milliseconds.
class Span {
  const Span(this.startMs, this.endMs);

  final int startMs;
  final int endMs;

  bool overlaps(Span other) => startMs < other.endMs && other.startMs < endMs;
}

/// Spans of [regions].
List<Span> spansOf(Iterable<Segment> regions) => [
  for (final r in regions) Span(r.start.inMilliseconds, r.end.inMilliseconds),
];

/// How predictions compare with labels; a prediction is right when it overlaps a
/// label.
class Agreement {
  const Agreement({
    required this.predicted,
    required this.correct,
    required this.labelled,
    required this.found,
  });

  /// Combines per-recording results.
  factory Agreement.sum(Iterable<Agreement> all) => Agreement(
    predicted: all.fold(0, (s, a) => s + a.predicted),
    correct: all.fold(0, (s, a) => s + a.correct),
    labelled: all.fold(0, (s, a) => s + a.labelled),
    found: all.fold(0, (s, a) => s + a.found),
  );

  final int predicted;

  /// Predictions that overlap a label.
  final int correct;
  final int labelled;

  /// Labels that some prediction overlaps.
  final int found;

  /// Predictions that overlap no label.
  int get falseAlarms => predicted - correct;

  /// 0 when nothing was predicted: no evidence is not a pass.
  double get precision => predicted == 0 ? 0 : correct / predicted;

  /// 0 when nothing was labelled.
  double get recall => labelled == 0 ? 0 : found / labelled;
}

/// Compares [predicted] with [labels].
Agreement agree(List<Span> predicted, List<Span> labels) => Agreement(
  predicted: predicted.length,
  correct: predicted.where((p) => labels.any(p.overlaps)).length,
  labelled: labels.length,
  found: labels.where((l) => predicted.any(l.overlaps)).length,
);

/// Fewest labels of each kind for the measurement to mean anything.
const int minS4Labels = 30;

/// Whether the plan's S4 numbers are met: filler precision at least 0.8 and recall
/// at least 0.6; at most 0.5 repeated-sound false alarms per 100 syllables and at
/// least half of the labelled ones caught; and at least [minS4Labels] labels of each
/// kind, otherwise nothing passes ([enough] is false).
({bool fillers, bool repetitions, bool enough}) s4Verdict({
  required Agreement fillers,
  required Agreement repetitions,
  required int syllables,
}) {
  final enough =
      fillers.labelled >= minS4Labels && repetitions.labelled >= minS4Labels;
  return (
    enough: enough,
    fillers: enough && fillers.precision >= 0.8 && fillers.recall >= 0.6,
    repetitions:
        enough &&
        syllables > 0 &&
        repetitions.falseAlarms * 100 / syllables <= 0.5 &&
        repetitions.recall >= 0.5,
  );
}
