/// The thresholds of docs/chat-plan.md. They are rules of thumb, not measurements of
/// good speaking, and the UI says so. Pure Dart.
library;

/// How a measure looks.
enum Band {
  /// Fine.
  good,

  /// Could be better.
  ok,

  /// Worth working on.
  workOnIt,
}

/// The measures that can become a priority, in priority order.
enum MetricId {
  /// Vocal and lexical fillers per 100 words.
  fillers('tip-fillers'),

  /// Share of answers that lead with the point.
  leadWithPoint('tip-lead-with-point'),

  /// Hedges per 100 words.
  hedges('tip-hedges'),

  /// Words per minute.
  pace('tip-pace'),

  /// Long pauses per minute.
  longPauses('tip-long-pauses'),

  /// Mean answer length in seconds.
  answerLength('tip-answer-length'),

  /// Repetitions per 100 words.
  repetitions('tip-repetitions'),

  /// Intensifiers per 100 words.
  intensifiers('tip-intensifiers');

  const MetricId(this.tipId);

  /// Id of the tip in `assets/content/chat/tips.v1.json`.
  final String tipId;
}

/// Version of the analysis rules, saved with each session. 2: Phase 5 added saved
/// speech-pattern flags and acoustic fillers in the filler count.
const int analysisVersion = 2;

/// Shortest silence that counts as a pause.
const int minPauseMs = 400;

/// Shortest silence that counts as a long pause.
const int longPauseMs = 1500;

/// Window of the moving-average type-token ratio.
const int mattrWindow = 50;

/// A recognition region with more words than this is a run-on.
const int runOnWords = 40;

/// Lower is better: up to [good] is good, up to [ok] is ok.
Band _atMost(double value, double good, double ok) => value <= good
    ? Band.good
    : value <= ok
    ? Band.ok
    : Band.workOnIt;

/// A target range inside a wider acceptable one.
Band _within(
  double value, {
  required double goodFrom,
  required double goodTo,
  required double okFrom,
  required double okTo,
}) => value >= goodFrom && value <= goodTo
    ? Band.good
    : value >= okFrom && value <= okTo
    ? Band.ok
    : Band.workOnIt;

/// The band of [value] for [metric].
Band bandFor(MetricId metric, double value) => switch (metric) {
  MetricId.fillers => _atMost(value, 2, 5),
  MetricId.hedges => _atMost(value, 2, 4),
  MetricId.repetitions => _atMost(value, 1, 3),
  MetricId.longPauses => _atMost(value, 2, 4),
  MetricId.intensifiers => _atMost(value, 2, 4),
  MetricId.pace => _within(
    value,
    goodFrom: 130,
    goodTo: 165,
    okFrom: 110,
    okTo: 185,
  ),
  MetricId.answerLength => _within(
    value,
    goodFrom: 20,
    goodTo: 120,
    okFrom: 10,
    okTo: 120,
  ),
  MetricId.leadWithPoint =>
    value >= 0.6
        ? Band.good
        : value >= 0.3
        ? Band.ok
        : Band.workOnIt,
};
