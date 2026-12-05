/// What to work on first. Pure Dart.
library;

import 'bands.dart';
import 'metrics.dart';

/// How many priorities are shown.
const int maxPriorities = 3;

/// The value of [metric] in [m], or null when it cannot be judged: nothing was said,
/// or (for the timed measures) no speech was timed.
double? metricValue(MetricId metric, SessionMetrics m) {
  if (m.words == 0) return null;
  final timed = m.speakingMs > 0;
  return switch (metric) {
    MetricId.fillers => m.fillersPer100,
    MetricId.leadWithPoint => m.leadWithPointRate,
    MetricId.hedges => m.hedgesPer100,
    MetricId.pace => timed ? m.wpm : null,
    MetricId.longPauses => timed ? m.longPausesPerMin : null,
    MetricId.answerLength => timed ? m.meanAnswerSec : null,
    MetricId.repetitions => m.repetitionsPer100,
    MetricId.intensifiers => m.intensifiersPer100,
  };
}

/// Up to [maxPriorities] measures to work on: every "work on it" first, then "ok",
/// each group in [MetricId] order. Good measures are never listed.
List<Priority> priorities(SessionMetrics m) {
  final all = <Priority>[];
  for (final metric in MetricId.values) {
    final value = metricValue(metric, m);
    if (value == null) continue;
    all.add(
      Priority(
        metric: metric,
        band: bandFor(metric, value),
        value: value,
        tipId: metric.tipId,
      ),
    );
  }
  return [
    ...all.where((p) => p.band == Band.workOnIt),
    ...all.where((p) => p.band == Band.ok),
  ].take(maxPriorities).toList();
}
