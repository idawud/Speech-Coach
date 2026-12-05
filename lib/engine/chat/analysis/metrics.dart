/// What the analysis produces. Pure Dart.
library;

import 'package:freezed_annotation/freezed_annotation.dart';

import 'bands.dart';

part 'metrics.freezed.dart';
part 'metrics.g.dart';

/// Measures of one answer.
@freezed
abstract class TurnMetrics with _$TurnMetrics {
  /// - [speakingMs]: time with speech.
  /// - [spanMs]: from the start of the first speech to the end of the last.
  /// - [openingLatencyMs]: silence before the answer began.
  /// - [pauses]: length of each pause, in order.
  /// - [regionWordCounts]: words in each recognition region.
  /// - [pointFirst]: null for an empty answer.
  const factory TurnMetrics({
    required int words,
    required int speakingMs,
    required int spanMs,
    required int openingLatencyMs,
    required List<int> pauses,
    required int vocalFillers,
    required int lexicalFillers,
    required int hedges,
    required int repetitions,
    required List<int> regionWordCounts,
    bool? pointFirst,
    required bool usedExample,
  }) = _TurnMetrics;

  /// Decodes from JSON.
  factory TurnMetrics.fromJson(Map<String, dynamic> json) =>
      _$TurnMetricsFromJson(json);
}

/// Measures of a whole conversation. Answers without words are left out.
@freezed
abstract class SessionMetrics with _$SessionMetrics {
  /// - [turns]: answers with at least one word.
  /// - [wpm]: words per minute over the answers' spans.
  /// - [meanAnswerSec]: mean span.
  /// - [leadWithPointRate], [exampleRate]: share of answers, 0-1.
  /// - [mattr]: variety of words, 0-1.
  /// - [talkShare]: the user's share of all words in the conversation, 0-1.
  const factory SessionMetrics({
    required int turns,
    required int words,
    required int speakingMs,
    required double wpm,
    required double pausesPerMin,
    required double longPausesPerMin,
    required double fillersPer100,
    required double hedgesPer100,
    required double repetitionsPer100,
    required double meanAnswerSec,
    required int maxRegionWords,
    required double leadWithPointRate,
    required double exampleRate,
    required double mattr,
    required double intensifiersPer100,
    required double talkShare,
  }) = _SessionMetrics;

  /// Decodes from JSON.
  factory SessionMetrics.fromJson(Map<String, dynamic> json) =>
      _$SessionMetricsFromJson(json);
}

/// Speech-pattern findings (filled in from phase 5).
@freezed
abstract class FluencyFlags with _$FluencyFlags {
  /// [shown] says whether the speech-pattern card was shown.
  const factory FluencyFlags({
    required int syllables,
    double? soundRepetitionsPer100Syll,
    int? acousticFillers,
    required bool shown,
  }) = _FluencyFlags;

  /// Decodes from JSON.
  factory FluencyFlags.fromJson(Map<String, dynamic> json) =>
      _$FluencyFlagsFromJson(json);
}

/// Something to work on next.
@freezed
abstract class Priority with _$Priority {
  /// [value] is the measure's value in the session.
  const factory Priority({
    required MetricId metric,
    required Band band,
    required double value,
    required String tipId,
  }) = _Priority;

  /// Decodes from JSON.
  factory Priority.fromJson(Map<String, dynamic> json) =>
      _$PriorityFromJson(json);
}
