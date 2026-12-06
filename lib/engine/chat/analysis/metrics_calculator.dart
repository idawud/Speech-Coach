/// Turns recognised speech into measures. Pure Dart.
library;

import 'dart:math';

import '../../../core/models/segment.dart';
import '../asr/speech_transcriber.dart';
import 'bands.dart';
import 'lexicons.dart';
import 'metrics.dart';
import 'tokens.dart';

/// One answer to measure.
class TurnInput {
  /// Creates the input.
  const TurnInput({
    required this.transcript,
    required this.speech,
    this.openingLatency = Duration.zero,
    this.extraFillers = 0,
  });

  /// What was recognised.
  final Transcript transcript;

  /// Where speech was, with the voice detector's padding already removed
  /// (`speechRegions` of the recorder's segments).
  final List<Segment> speech;

  /// Silence before the answer began.
  final Duration openingLatency;

  /// Filler sounds heard in the audio that the recogniser wrote nothing for; counted
  /// with the vocal fillers. Zero unless speech-pattern detection is on.
  final int extraFillers;
}

/// The measures of a conversation.
class SessionAnalysis {
  /// Creates the result.
  const SessionAnalysis({required this.turns, required this.session});

  /// One entry per input, in order.
  final List<TurnMetrics> turns;

  /// Over all answers with words.
  final SessionMetrics session;
}

/// Speaking time, span and pauses of the speech regions.
({int speakingMs, int spanMs, List<int> pauses}) _timing(List<Segment> speech) {
  final sorted = [
    for (final s in speech)
      if (s.end > s.start) s,
  ]..sort((a, b) => a.start.compareTo(b.start));
  if (sorted.isEmpty) return (speakingMs: 0, spanMs: 0, pauses: const []);
  final first = sorted.first.start.inMilliseconds;
  var end = first;
  var speaking = 0;
  final pauses = <int>[];
  for (final s in sorted) {
    final from = s.start.inMilliseconds, to = s.end.inMilliseconds;
    if (from - end >= minPauseMs) pauses.add(from - end);
    // Overlapping regions are counted once.
    speaking += max(0, to - max(from, end));
    end = max(end, to);
  }
  return (speakingMs: speaking, spanMs: end - first, pauses: pauses);
}

/// The measures of one answer.
TurnMetrics measureTurn(TurnInput input) => _measure(input).metrics;

({TurnMetrics metrics, List<String> tokens}) _measure(TurnInput input) {
  final tokens = input.transcript.tokens;
  final timing = _timing(input.speech);
  return (
    tokens: tokens,
    metrics: TurnMetrics(
      words: tokens.length,
      speakingMs: timing.speakingMs,
      spanMs: timing.spanMs,
      openingLatencyMs: input.openingLatency.inMilliseconds,
      pauses: timing.pauses,
      vocalFillers:
          tokens.where(vocalFillers.contains).length + input.extraFillers,
      lexicalFillers: lexicalFillers.find(tokens).length,
      hedges: hedges.find(tokens).length,
      repetitions: findRepetitions(tokens).length,
      regionWordCounts: [
        for (final r in input.transcript.regions) tokenize(r.text).length,
      ],
      pointFirst: leadsWithPoint(tokens),
      usedExample: exampleMarkers.occursIn(tokens),
    ),
  );
}

/// Moving-average type-token ratio: the mean share of different words over every
/// window of [window] words. With fewer words, the plain ratio; 0 for none.
double movingTypeTokenRatio(List<String> tokens, {int window = mattrWindow}) {
  if (tokens.isEmpty) return 0;
  if (tokens.length <= window) return tokens.toSet().length / tokens.length;
  final counts = <String, int>{};
  var sum = 0.0;
  for (var i = 0; i < tokens.length; i++) {
    counts.update(tokens[i], (n) => n + 1, ifAbsent: () => 1);
    if (i >= window) {
      final gone = tokens[i - window];
      final left = counts[gone]! - 1;
      if (left == 0) {
        counts.remove(gone);
      } else {
        counts[gone] = left;
      }
    }
    if (i >= window - 1) sum += counts.length / window;
  }
  return sum / (tokens.length - window + 1);
}

/// Measures every answer and the conversation as a whole. [partnerWords] is the
/// number of words the partner said, for the talk share.
SessionAnalysis analyseSession(List<TurnInput> inputs, {int partnerWords = 0}) {
  final measured = [for (final input in inputs) _measure(input)];
  final answered = [
    for (final m in measured)
      if (m.metrics.words > 0) m,
  ];
  final turns = [for (final m in answered) m.metrics];
  final tokens = [for (final m in answered) ...m.tokens];

  int total(int Function(TurnMetrics t) of) =>
      turns.fold(0, (sum, t) => sum + of(t));
  double ratio(num part, num whole) => whole == 0 ? 0 : part / whole;

  final words = tokens.length;
  // Rates over time use only answers whose speech was timed, above and below.
  final timed = [
    for (final t in turns)
      if (t.spanMs > 0) t,
  ];
  int timedTotal(int Function(TurnMetrics t) of) =>
      timed.fold(0, (sum, t) => sum + of(t));
  final spanMs = timedTotal((t) => t.spanMs);
  double per100(int count) => ratio(count * 100, words);
  double perMinute(num count) =>
      ratio(count * Duration.millisecondsPerMinute, spanMs);

  return SessionAnalysis(
    turns: [for (final m in measured) m.metrics],
    session: SessionMetrics(
      turns: turns.length,
      words: words,
      speakingMs: total((t) => t.speakingMs),
      wpm: perMinute(timedTotal((t) => t.words)),
      pausesPerMin: perMinute(timedTotal((t) => t.pauses.length)),
      longPausesPerMin: perMinute(
        timedTotal((t) => t.pauses.where((p) => p >= longPauseMs).length),
      ),
      fillersPer100: per100(total((t) => t.vocalFillers + t.lexicalFillers)),
      hedgesPer100: per100(total((t) => t.hedges)),
      repetitionsPer100: per100(total((t) => t.repetitions)),
      meanAnswerSec: ratio(spanMs / 1000, timed.length),
      maxRegionWords: turns.fold(
        0,
        (most, t) => t.regionWordCounts.fold(most, max),
      ),
      leadWithPointRate: ratio(
        turns.where((t) => t.pointFirst ?? false).length,
        turns.length,
      ),
      exampleRate: ratio(
        turns.where((t) => t.usedExample).length,
        turns.length,
      ),
      mattr: movingTypeTokenRatio(tokens),
      intensifiersPer100: per100(tokens.where(intensifiers.contains).length),
      talkShare: ratio(words, words + partnerWords),
    ),
  );
}
